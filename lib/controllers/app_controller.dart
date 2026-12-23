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
import '../data/backup_service.dart';
import '../data/vault_entry.dart';
import '../data/vault_repository.dart';

enum VaultLockState { loading, setup, locked, unlocked }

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

  List<VaultEntry> get filteredEntries {
    return entries.where((e) {
      final categoryOk =
          selectedCategory.value == 'all' ||
          e.category == selectedCategory.value;
      return categoryOk && e.matches(searchQuery.value);
    }).toList();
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
    searchQuery.value = '';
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

  // ---- Backup --------------------------------------------------------------

  Future<String> exportBackup(String backupPassword) =>
      _backupService.exportBackup(entries.toList(), backupPassword);

  Future<List<VaultEntry>> decryptBackup(String text, String backupPassword) =>
      _backupService.decryptBackup(text, backupPassword);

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
    _clipboardTimer = Timer(const Duration(seconds: 30), () async {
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
