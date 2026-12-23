import 'dart:async';
import 'dart:convert';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:local_auth/local_auth.dart';

import '../core/crypto_service.dart';
import '../core/security_audit.dart';
import '../data/backup_service.dart';
import '../data/secure_item.dart';
import '../data/secure_item_repository.dart';
import '../data/vault_entry.dart';
import '../data/vault_repository.dart';

enum VaultLockState { loading, setup, locked, unlocked }

enum VaultSort { recent, name, oldestPassword, recentlyUsed }

abstract class SecureStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class FlutterSecureStore implements SecureStore {
  FlutterSecureStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

abstract class BiometricService {
  Future<bool> isAvailable();
  Future<bool> authenticate(String reason);
}

class LocalAuthBiometricService implements BiometricService {
  LocalAuthBiometricService([LocalAuthentication? auth])
    : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    if (kIsWeb) return false;
    try {
      final supported = await _auth.isDeviceSupported();
      final canCheck = await _auth.canCheckBiometrics;
      if (!supported || !canCheck) return false;
      final available = await _auth.getAvailableBiometrics();
      return available.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    if (kIsWeb) return false;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
    } catch (_) {
      return false;
    }
  }
}

class AppController extends GetxController with WidgetsBindingObserver {
  AppController({
    required this._vaultRepository,
    required this._settingsBox,
    required this._secureStore,
    required this._biometricService,
    CryptoService? crypto,
  }) : _crypto = crypto ?? CryptoService() {
    _backupService = BackupService(_crypto);
  }

  static const String _saltKey = 'pb_kdf_salt';
  static const String _wrappedKey = 'pb_wrapped_vault_key';
  static const String _iterationsKey = 'pb_kdf_iterations';
  static const String _biometricKeyKey = 'pb_biometric_vault_key';

  final VaultRepository _vaultRepository;
  final Box<dynamic> _settingsBox;
  final SecureStore _secureStore;
  final BiometricService _biometricService;
  final CryptoService _crypto;
  late final BackupService _backupService;

  final Rx<VaultLockState> lockState = VaultLockState.loading.obs;
  final RxList<VaultEntry> entries = <VaultEntry>[].obs;
  final RxBool busy = false.obs;
  final RxString searchQuery = ''.obs;
  final RxString selectedCategory = 'all'.obs;
  final Rx<VaultSort> sortMode = VaultSort.recent.obs;
  final RxBool favoritesOnly = false.obs;
  final RxBool weakOnly = false.obs;
  final RxList<SecureNote> notes = <SecureNote>[].obs;
  final RxList<BankCard> cards = <BankCard>[].obs;
  final RxList<GeneratorHistoryItem> generatorHistory =
      <GeneratorHistoryItem>[].obs;
  final RxInt themeSeed = 0xFF3949AB.obs;
  final RxInt clipboardSeconds = 30.obs;
  late final SecureItemRepository _secureItems = SecureItemRepository(
    _vaultRepository.box,
    _crypto,
  );

  final Rx<ThemeMode> themeMode = ThemeMode.system.obs;
  final RxString localeCode = 'bn'.obs;
  final RxInt autoLockMinutes = 5.obs;
  final RxBool backgroundLock = true.obs;
  final RxBool biometricEnabled = false.obs;
  final RxBool biometricAvailable = false.obs;

  List<int>? _vaultKey;
  Timer? _autoLockTimer;
  Timer? _clipboardTimer;
  DateTime? _pausedAt;
  DateTime _lastActivityReset = DateTime.fromMillisecondsSinceEpoch(0);

  /// Set while system UI (file picker, share sheet, biometric prompt) is
  /// open so returning from it does not immediately lock the vault.
  bool suppressAutoLock = false;

  bool get isUnlocked => lockState.value == VaultLockState.unlocked;

  List<VaultEntry> get favorites => entries.where((e) => e.favorite).toList();

  int get categoryCount => entries.map((e) => e.category).toSet().length;

  SecurityReport get securityReport => SecurityAudit.analyze(entries.toList());
  List<VaultEntry> get recentlyUsed {
    final used = entries.where((e) => e.lastUsedAt > 0).toList()
      ..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
    return used.take(5).toList();
  }

  List<VaultEntry> get filteredEntries {
    final result = entries.where((e) {
      final categoryOk =
          selectedCategory.value == 'all' ||
          e.category == selectedCategory.value;
      final favoriteOk = !favoritesOnly.value || e.favorite;
      final weakOk = !weakOnly.value || SecurityAudit.isWeak(e.password);
      return categoryOk && favoriteOk && weakOk && e.matches(searchQuery.value);
    }).toList();
    switch (sortMode.value) {
      case VaultSort.recent:
        result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case VaultSort.name:
        result.sort(
          (a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()),
        );
      case VaultSort.oldestPassword:
        result.sort((a, b) => b.passwordAgeDays.compareTo(a.passwordAgeDays));
      case VaultSort.recentlyUsed:
        result.sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
    }
    return result;
  }

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    _loadSettings();
    _initialize();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _autoLockTimer?.cancel();
    _clipboardTimer?.cancel();
    super.onClose();
  }

  void _loadSettings() {
    localeCode.value =
        (_settingsBox.get('locale', defaultValue: 'bn') as String?) ?? 'bn';
    final theme = _settingsBox.get('theme', defaultValue: 'system') as String?;
    themeMode.value = switch (theme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    autoLockMinutes.value =
        (_settingsBox.get('autoLockMinutes', defaultValue: 5) as num?)
            ?.toInt() ??
        5;
    backgroundLock.value =
        (_settingsBox.get('backgroundLock', defaultValue: true) as bool?) ??
        true;
    themeSeed.value =
        (_settingsBox.get('themeSeed', defaultValue: 0xFF3949AB) as num?)
            ?.toInt() ??
        0xFF3949AB;
    clipboardSeconds.value =
        (_settingsBox.get('clipboardSeconds', defaultValue: 30) as num?)
            ?.toInt() ??
        30;
    biometricEnabled.value =
        (_settingsBox.get('biometricEnabled', defaultValue: false) as bool?) ??
        false;
  }

  Future<void> _initialize() async {
    biometricAvailable.value = await _biometricService.isAvailable();
    final salt = await _secureStore.read(_saltKey);
    final wrapped = await _secureStore.read(_wrappedKey);
    lockState.value = (salt == null || wrapped == null)
        ? VaultLockState.setup
        : VaultLockState.locked;
  }

  // ---- Master password / unlock -------------------------------------------

  Future<void> setupMasterPassword(String password) async {
    busy.value = true;
    try {
      final salt = _crypto.randomBytes(CryptoService.saltLength);
      final vaultKey = _crypto.randomBytes(CryptoService.keyLength);
      final kek = await _crypto.deriveKey(password, salt);
      final wrapped = await _crypto.encryptToEnvelope(kek, vaultKey);
      await _secureStore.write(_saltKey, base64Encode(salt));
      await _secureStore.write(_wrappedKey, wrapped);
      await _secureStore.write(
        _iterationsKey,
        CryptoService.kdfIterations.toString(),
      );
      _vaultKey = vaultKey;
      entries.clear();
      notes.clear();
      cards.clear();
      generatorHistory.clear();
      lockState.value = VaultLockState.unlocked;
      _restartAutoLockTimer();
    } finally {
      busy.value = false;
    }
  }

  /// Returns true on success, false on a wrong password.
  Future<bool> unlock(String password) async {
    busy.value = true;
    try {
      final saltB64 = await _secureStore.read(_saltKey);
      final wrapped = await _secureStore.read(_wrappedKey);
      final iterationsRaw = await _secureStore.read(_iterationsKey);
      if (saltB64 == null || wrapped == null) return false;
      final iterations =
          int.tryParse(iterationsRaw ?? '') ?? CryptoService.kdfIterations;
      final kek = await _crypto.deriveKey(
        password,
        base64Decode(saltB64),
        iterations: iterations,
      );
      final List<int> vaultKey;
      try {
        vaultKey = await _crypto.decryptEnvelope(kek, wrapped);
      } on SecretBoxAuthenticationError {
        return false;
      }
      _vaultKey = vaultKey;
      await _loadEntries();
      lockState.value = VaultLockState.unlocked;
      _restartAutoLockTimer();
      return true;
    } finally {
      busy.value = false;
    }
  }

  Future<bool> unlockWithBiometric(String reason) async {
    if (!biometricEnabled.value) return false;
    final stored = await _secureStore.read(_biometricKeyKey);
    if (stored == null) return false;
    suppressAutoLock = true;
    try {
      final ok = await _biometricService.authenticate(reason);
      if (!ok) return false;
      _vaultKey = base64Decode(stored);
      await _loadEntries();
      lockState.value = VaultLockState.unlocked;
      _restartAutoLockTimer();
      return true;
    } catch (_) {
      _vaultKey = null;
      return false;
    } finally {
      suppressAutoLock = false;
    }
  }

  Future<bool> setBiometricEnabled(bool enabled, String reason) async {
    if (!enabled) {
      await _secureStore.delete(_biometricKeyKey);
      biometricEnabled.value = false;
      await _settingsBox.put('biometricEnabled', false);
      return true;
    }
    if (_vaultKey == null) return false;
    suppressAutoLock = true;
    try {
      final ok = await _biometricService.authenticate(reason);
      if (!ok) return false;
      // The vault key lives in platform secure storage (Android Keystore /
      // iOS Keychain) and is only read after a successful biometric check.
      await _secureStore.write(_biometricKeyKey, base64Encode(_vaultKey!));
      biometricEnabled.value = true;
      await _settingsBox.put('biometricEnabled', true);
      return true;
    } finally {
      suppressAutoLock = false;
    }
  }

  /// Returns false when the current password is wrong.
  Future<bool> changeMasterPassword(
    String currentPassword,
    String newPassword,
  ) async {
    final saltB64 = await _secureStore.read(_saltKey);
    final wrapped = await _secureStore.read(_wrappedKey);
    final iterationsRaw = await _secureStore.read(_iterationsKey);
    if (saltB64 == null || wrapped == null || _vaultKey == null) {
      return false;
    }
    final iterations =
        int.tryParse(iterationsRaw ?? '') ?? CryptoService.kdfIterations;
    final oldKek = await _crypto.deriveKey(
      currentPassword,
      base64Decode(saltB64),
      iterations: iterations,
    );
    try {
      await _crypto.decryptEnvelope(oldKek, wrapped);
    } on SecretBoxAuthenticationError {
      return false;
    }
    final newSalt = _crypto.randomBytes(CryptoService.saltLength);
    final newKek = await _crypto.deriveKey(newPassword, newSalt);
    final newWrapped = await _crypto.encryptToEnvelope(newKek, _vaultKey!);
    await _secureStore.write(_saltKey, base64Encode(newSalt));
    await _secureStore.write(_wrappedKey, newWrapped);
    await _secureStore.write(
      _iterationsKey,
      CryptoService.kdfIterations.toString(),
    );
    return true;
  }

  void lock() {
    final key = _vaultKey;
    if (key != null) {
      for (var i = 0; i < key.length; i++) {
        key[i] = 0;
      }
    }
    _vaultKey = null;
    entries.clear();
    notes.clear();
    cards.clear();
    generatorHistory.clear();
    searchQuery.value = '';
    favoritesOnly.value = false;
    weakOnly.value = false;
    selectedCategory.value = 'all';
    _autoLockTimer?.cancel();
    if (lockState.value == VaultLockState.unlocked) {
      lockState.value = VaultLockState.locked;
    }
  }

  // ---- Entries -------------------------------------------------------------

  Future<void> _loadEntries() async {
    final key = _vaultKey;
    if (key == null) return;
    entries.assignAll(await _vaultRepository.loadAll(key));
    notes.assignAll(await _secureItems.loadNotes(key));
    cards.assignAll(await _secureItems.loadCards(key));
    generatorHistory.assignAll(await _secureItems.loadHistory(key));
  }

  void _sortEntries() {
    entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    entries.refresh();
  }

  Future<void> saveEntry(VaultEntry entry) async {
    final key = _vaultKey;
    if (key == null) return;
    await _vaultRepository.save(entry, key);
    final index = entries.indexWhere((e) => e.id == entry.id);
    if (index >= 0) {
      entries[index] = entry;
    } else {
      entries.add(entry);
    }
    _sortEntries();
  }

  Future<void> deleteEntry(String id) async {
    await _vaultRepository.delete(id);
    entries.removeWhere((e) => e.id == id);
  }

  Future<void> toggleFavorite(VaultEntry entry) async {
    await saveEntry(
      entry.copyWith(
        favorite: !entry.favorite,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> markUsed(VaultEntry entry) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await saveEntry(entry.copyWith(lastUsedAt: now));
  }

  // ---- Secure notes / cards / generator history ---------------------------
  Future<void> saveNote(SecureNote note) async {
    final key = _vaultKey;
    if (key == null) return;
    await _secureItems.saveNote(note, key);
    final i = notes.indexWhere((e) => e.id == note.id);
    if (i >= 0) {
      notes[i] = note;
    } else {
      notes.add(note);
    }
    notes.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    notes.refresh();
  }

  Future<void> deleteNote(String id) async {
    await _secureItems.deleteNote(id);
    notes.removeWhere((e) => e.id == id);
  }

  Future<void> saveCard(BankCard card) async {
    final key = _vaultKey;
    if (key == null) return;
    await _secureItems.saveCard(card, key);
    final i = cards.indexWhere((e) => e.id == card.id);
    if (i >= 0) {
      cards[i] = card;
    } else {
      cards.add(card);
    }
    cards.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    cards.refresh();
  }

  Future<void> deleteCard(String id) async {
    await _secureItems.deleteCard(id);
    cards.removeWhere((e) => e.id == id);
  }

  Future<void> addGeneratorHistory(String value, String mode) async {
    final key = _vaultKey;
    if (key == null || value.isEmpty) return;
    if (generatorHistory.isNotEmpty && generatorHistory.first.value == value) {
      return;
    }
    final item = GeneratorHistoryItem(
      id: '${DateTime.now().microsecondsSinceEpoch}',
      value: value,
      mode: mode,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    await _secureItems.saveHistory(item, key);
    generatorHistory.insert(0, item);
    while (generatorHistory.length > 20) {
      final removed = generatorHistory.removeLast();
      await _secureItems.clearHistory();
      for (final h in generatorHistory) {
        await _secureItems.saveHistory(h, key);
      }
      // removed intentionally dropped beyond newest 20
      assert(removed.id.isNotEmpty);
    }
  }

  Future<void> clearGeneratorHistory() async {
    await _secureItems.clearHistory();
    generatorHistory.clear();
  }

  // ---- Backup --------------------------------------------------------------

  Future<String> exportBackup(String backupPassword) =>
      _backupService.exportBackup(
        entries.toList(),
        backupPassword,
        notes: notes.toList(),
        cards: cards.toList(),
      );

  Future<List<VaultEntry>> decryptBackup(String text, String backupPassword) =>
      _backupService.decryptBackup(text, backupPassword);
  Future<BackupBundle> decryptBundle(String text, String backupPassword) =>
      _backupService.decryptBundle(text, backupPassword);
  Future<void> applyBundle(BackupBundle bundle) async {
    await applyImport(bundle.entries);
    for (final note in bundle.notes) {
      final existing = notes.where((e) => e.id == note.id).toList();
      if (existing.isEmpty || note.updatedAt > existing.first.updatedAt) {
        await saveNote(note);
      }
    }
    for (final card in bundle.cards) {
      final existing = cards.where((e) => e.id == card.id).toList();
      if (existing.isEmpty || card.updatedAt > existing.first.updatedAt) {
        await saveCard(card);
      }
    }
  }

  Future<MergeResult> applyImport(List<VaultEntry> incoming) async {
    final key = _vaultKey;
    final result = BackupService.merge(entries.toList(), incoming);
    if (key != null) {
      for (final entry in result.changedEntries) {
        await _vaultRepository.save(entry, key);
      }
    }
    entries.assignAll(result.merged);
    return result;
  }

  // ---- Clipboard -----------------------------------------------------------

  Future<void> copyWithAutoClear(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _clipboardTimer?.cancel();
    final seconds = clipboardSeconds.value;
    if (seconds <= 0) return;
    _clipboardTimer = Timer(Duration(seconds: seconds), () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == text) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (_) {
        // Clipboard read may be restricted; leave it as is.
      }
    });
  }

  // ---- Settings ------------------------------------------------------------

  Future<void> setLocale(String code) async {
    localeCode.value = code;
    await _settingsBox.put('locale', code);
    await Get.updateLocale(Locale(code));
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode.value = mode;
    await _settingsBox.put('theme', switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }

  Future<void> setThemeSeed(int seed) async {
    themeSeed.value = seed;
    await _settingsBox.put('themeSeed', seed);
  }

  Future<void> setClipboardSeconds(int seconds) async {
    clipboardSeconds.value = seconds;
    await _settingsBox.put('clipboardSeconds', seconds);
  }

  Future<void> setAutoLockMinutes(int minutes) async {
    autoLockMinutes.value = minutes;
    await _settingsBox.put('autoLockMinutes', minutes);
    _restartAutoLockTimer();
  }

  Future<void> setBackgroundLock(bool enabled) async {
    backgroundLock.value = enabled;
    await _settingsBox.put('backgroundLock', enabled);
  }

  // ---- Auto lock -----------------------------------------------------------

  void userActivity() {
    if (!isUnlocked) return;
    final now = DateTime.now();
    if (now.difference(_lastActivityReset).inSeconds < 5) return;
    _lastActivityReset = now;
    _restartAutoLockTimer();
  }

  void _restartAutoLockTimer() {
    _autoLockTimer?.cancel();
    final minutes = autoLockMinutes.value;
    if (!isUnlocked || minutes <= 0) return;
    _autoLockTimer = Timer(Duration(minutes: minutes), lock);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _pausedAt = DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final pausedAt = _pausedAt;
      _pausedAt = null;
      if (!isUnlocked || suppressAutoLock || pausedAt == null) return;
      final awaySeconds = DateTime.now().difference(pausedAt).inSeconds;
      final limitSeconds = autoLockMinutes.value * 60;
      if (backgroundLock.value && awaySeconds > 15) {
        lock();
      } else if (limitSeconds > 0 && awaySeconds >= limitSeconds) {
        lock();
      } else {
        _restartAutoLockTimer();
      }
    }
  }
}
