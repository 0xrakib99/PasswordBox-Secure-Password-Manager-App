import 'dart:io';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:hive/hive.dart';
import 'package:password_box/controllers/app_controller.dart';
import 'package:password_box/core/crypto_service.dart';
import 'package:password_box/core/password_generator.dart';
import 'package:password_box/core/security_audit.dart';
import 'package:password_box/data/secure_item.dart';
import 'package:password_box/data/secure_item_repository.dart';
import 'package:password_box/core/translations.dart';
import 'package:password_box/data/backup_service.dart';
import 'package:password_box/data/vault_entry.dart';
import 'package:password_box/data/vault_repository.dart';
import 'package:password_box/ui/auth_screen.dart';
import 'package:password_box/ui/generator_screen.dart';

class MemorySecureStore implements SecureStore {
  final Map<String, String> values = <String, String>{};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

class FakeBiometricService implements BiometricService {
  @override
  Future<bool> isAvailable() async => false;

  @override
  Future<bool> authenticate(String reason) async => false;
}

VaultEntry sampleEntry({
  String id = 'e1',
  String password = 'S3cret!Pass',
  int updatedAt = 1000,
}) {
  return VaultEntry(
    id: id,
    title: 'Facebook',
    username: 'rakib',
    email: 'rakib@example.com',
    password: password,
    category: 'social',
    favorite: true,
    createdAt: 500,
    updatedAt: updatedAt,
  );
}

void main() {
  group('CryptoService', () {
    final crypto = CryptoService();

    test('encrypt/decrypt roundtrip', () async {
      final key = crypto.randomBytes(32);
      final envelope = await crypto.encryptString(key, 'hello vault');
      expect(envelope.contains('hello vault'), isFalse);
      expect(await crypto.decryptString(key, envelope), 'hello vault');
    });

    test('wrong key fails authentication', () async {
      final key = crypto.randomBytes(32);
      final wrongKey = crypto.randomBytes(32);
      final envelope = await crypto.encryptString(key, 'secret');
      expect(
        () => crypto.decryptString(wrongKey, envelope),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
    });

    test('PBKDF2 derivation is deterministic per salt', () async {
      final salt = crypto.randomBytes(16);
      final a = await crypto.deriveKey('master-pass', salt, iterations: 1000);
      final b = await crypto.deriveKey('master-pass', salt, iterations: 1000);
      final c = await crypto.deriveKey('other-pass', salt, iterations: 1000);
      expect(a, b);
      expect(a, isNot(c));
      expect(a.length, 32);
    });
  });

  group('PasswordGenerator', () {
    final generator = PasswordGenerator();

    test('respects length and character classes', () {
      final password = generator.generate(const GeneratorOptions(length: 24));
      expect(password.length, 24);
      expect(password.contains(RegExp('[A-Z]')), isTrue);
      expect(password.contains(RegExp('[a-z]')), isTrue);
      expect(password.contains(RegExp('[0-9]')), isTrue);
      expect(password.contains(RegExp(r'[^A-Za-z0-9]')), isTrue);
    });

    test('digits only and ambiguous exclusion', () {
      final digits = generator.generate(
        const GeneratorOptions(
          length: 12,
          uppercase: false,
          lowercase: false,
          symbols: false,
        ),
      );
      expect(RegExp(r'^[0-9]{12}$').hasMatch(digits), isTrue);
      final clean = generator.generate(
        const GeneratorOptions(length: 40, excludeAmbiguous: true),
      );
      expect(clean.contains(RegExp('[Il1O0o]')), isFalse);
    });

    test('strength score', () {
      expect(PasswordGenerator.strengthScore(''), 0);
      expect(PasswordGenerator.strengthScore('abc'), 0);
      expect(PasswordGenerator.strengthScore('Abcdef1!Abcdef1!'), 4);
    });
  });

  group('VaultRepository encrypted storage', () {
    late Directory tempDir;
    late Box<dynamic> box;
    late VaultRepository repository;
    final crypto = CryptoService();

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('password_box_test');
      Hive.init(tempDir.path);
      box = await Hive.openBox<dynamic>('vault_test');
      repository = VaultRepository(box, crypto);
    });

    tearDown(() async {
      await box.close();
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('stores ciphertext only, CRUD works', () async {
      final key = crypto.randomBytes(32);
      final entry = sampleEntry();
      await repository.save(entry, key);

      final raw = box.get(entry.id) as String;
      expect(raw.contains('S3cret!Pass'), isFalse);
      expect(raw.contains('Facebook'), isFalse);
      expect(raw.contains('rakib@example.com'), isFalse);

      final loaded = await repository.loadAll(key);
      expect(loaded.length, 1);
      expect(loaded.first.password, 'S3cret!Pass');
      expect(loaded.first.title, 'Facebook');

      await repository.save(
        entry.copyWith(password: 'NewPass!2', updatedAt: 2000),
        key,
      );
      final updated = await repository.loadAll(key);
      expect(updated.first.password, 'NewPass!2');

      await repository.delete(entry.id);
      expect(await repository.loadAll(key), isEmpty);
    });
  });

  group('BackupService', () {
    final crypto = CryptoService();
    late BackupService backup;

    setUp(() => backup = BackupService(crypto));

    test('export/import roundtrip, no plaintext in backup', () async {
      final entries = <VaultEntry>[sampleEntry()];
      final text = await backup.exportBackup(entries, 'backup-pass-1');
      expect(text.contains('S3cret!Pass'), isFalse);
      expect(text.contains('Facebook'), isFalse);
      final restored = await backup.decryptBackup(text, 'backup-pass-1');
      expect(restored.length, 1);
      expect(restored.first.password, 'S3cret!Pass');
    });

    test('wrong backup password fails', () async {
      final text = await backup.exportBackup(<VaultEntry>[
        sampleEntry(),
      ], 'right-password');
      expect(
        () => backup.decryptBackup(text, 'wrong-password'),
        throwsA(isA<SecretBoxAuthenticationError>()),
      );
    });

    test('merge is last-write-wins and idempotent', () {
      final existing = <VaultEntry>[sampleEntry(updatedAt: 1000)];
      final incoming = <VaultEntry>[
        sampleEntry(password: 'Updated!1', updatedAt: 2000),
        sampleEntry(id: 'e2', updatedAt: 1500),
      ];
      final first = BackupService.merge(existing, incoming);
      expect(first.added, 1);
      expect(first.updated, 1);
      expect(first.merged.length, 2);
      final second = BackupService.merge(first.merged, incoming);
      expect(second.added, 0);
      expect(second.updated, 0);
      expect(second.skipped, 2);
      expect(second.changedEntries, isEmpty);
    });
  });

  group('AppController master password flow', () {
    late Directory tempDir;
    late Box<dynamic> vaultBox;
    late Box<dynamic> settingsBox;
    late MemorySecureStore secureStore;
    late AppController controller;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('password_box_ctrl');
      Hive.init(tempDir.path);
      vaultBox = await Hive.openBox<dynamic>('vault_ctrl');
      settingsBox = await Hive.openBox<dynamic>('settings_ctrl');
      secureStore = MemorySecureStore();
      controller = AppController(
        vaultRepository: VaultRepository(vaultBox, CryptoService()),
        settingsBox: settingsBox,
        secureStore: secureStore,
        biometricService: FakeBiometricService(),
      );
      controller.onInit();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    tearDown(() async {
      controller.onClose();
      await vaultBox.close();
      await settingsBox.close();
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('setup, add, lock, wrong password, unlock', () async {
      expect(controller.lockState.value, VaultLockState.setup);
      await controller.setupMasterPassword('master-pass-1');
      expect(controller.lockState.value, VaultLockState.unlocked);
      await controller.saveEntry(sampleEntry());
      expect(controller.entries.length, 1);

      controller.lock();
      expect(controller.lockState.value, VaultLockState.locked);
      expect(controller.entries, isEmpty);

      expect(await controller.unlock('wrong-password'), isFalse);
      expect(controller.lockState.value, VaultLockState.locked);

      expect(await controller.unlock('master-pass-1'), isTrue);
      expect(controller.entries.length, 1);
      expect(controller.entries.first.password, 'S3cret!Pass');
    });
  });

  group('Widgets', () {
    late Directory tempDir;
    late Box<dynamic> vaultBox;
    late Box<dynamic> settingsBox;
    late AppController controller;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('password_box_widget');
      Hive.init(tempDir.path);
      vaultBox = await Hive.openBox<dynamic>('vault_widget');
      settingsBox = await Hive.openBox<dynamic>('settings_widget');
      controller = AppController(
        vaultRepository: VaultRepository(vaultBox, CryptoService()),
        settingsBox: settingsBox,
        secureStore: MemorySecureStore(),
        biometricService: FakeBiometricService(),
      );
      Get.put<AppController>(controller, permanent: true);
      controller.onInit();
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    tearDown(() async {
      controller.onClose();
      Get.reset();
      await vaultBox.close();
      await settingsBox.close();
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    testWidgets('setup screen renders in Bangla', (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          translations: AppTranslations(),
          locale: const Locale('bn'),
          fallbackLocale: const Locale('en'),
          home: const AuthScreen(),
        ),
      );
      await tester.pump();
      expect(find.text('PasswordBox'), findsOneWidget);
      expect(find.text('Master Password তৈরি করুন'), findsWidgets);
    });

    testWidgets('generator screen renders options', (tester) async {
      await tester.pumpWidget(
        GetMaterialApp(
          translations: AppTranslations(),
          locale: const Locale('en'),
          fallbackLocale: const Locale('en'),
          home: const GeneratorScreen(),
        ),
      );
      await tester.pump();
      expect(find.text('Generate password'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.byType(SwitchListTile), findsNWidgets(5));
    });
  });
  group('Premium v2', () {
    test('generator modes: PIN, passphrase, pronounceable', () {
      final g = PasswordGenerator();
      expect(
        RegExp(r'^\d{6}$').hasMatch(
          g.generate(
            const GeneratorOptions(mode: GeneratorMode.pin, length: 6),
          ),
        ),
        isTrue,
      );
      final phrase = g.generate(
        const GeneratorOptions(mode: GeneratorMode.passphrase, wordCount: 4),
      );
      expect(phrase.split('-').length, 5);
      final pron = g.generate(
        const GeneratorOptions(mode: GeneratorMode.pronounceable, length: 10),
      );
      expect(pron.length, 12);
      expect(RegExp(r'\d{2}$').hasMatch(pron), isTrue);
    });

    test('security score flags weak, duplicate and old', () {
      final now = DateTime.now().millisecondsSinceEpoch;
      final old = now - const Duration(days: 200).inMilliseconds;
      VaultEntry e(String id, String pw, int pwAt) => VaultEntry(
        id: id,
        title: id,
        password: pw,
        createdAt: old,
        updatedAt: now,
        passwordUpdatedAt: pwAt,
      );
      final report = SecurityAudit.analyze([
        e('a', 'abc', now),
        e('b', 'Str0ng!Passw0rd#1', now),
        e('c', 'Str0ng!Passw0rd#1', old),
      ]);
      expect(report.weak.map((x) => x.id), contains('a'));
      expect(report.duplicates.length, 2);
      expect(report.old.map((x) => x.id), contains('c'));
      expect(report.score, lessThan(100));
      expect(SecurityAudit.analyze(const []).score, 100);
    });

    test('secure notes, cards and history are ciphertext only', () async {
      final dir = await Directory.systemTemp.createTemp('pb_v2_test');
      Hive.init(dir.path);
      final box = await Hive.openBox<dynamic>('vault_v2_test');
      try {
        final crypto = CryptoService();
        final key = crypto.randomBytes(32);
        final repo = SecureItemRepository(box, crypto);
        await repo.saveNote(
          const SecureNote(
            id: 'n1',
            title: 'SecretTitle',
            body: 'hidden body text',
            createdAt: 1,
            updatedAt: 2,
          ),
          key,
        );
        await repo.saveCard(
          const BankCard(
            id: 'c1',
            title: 'MyBank',
            cardholder: 'Rakib',
            number: '4111111111111111',
            expiry: '12/30',
            cvv: '123',
            createdAt: 1,
            updatedAt: 2,
          ),
          key,
        );
        await repo.saveHistory(
          const GeneratorHistoryItem(
            id: 'h1',
            value: 'Gen3rated!Value',
            mode: 'password',
            createdAt: 3,
          ),
          key,
        );
        final raw = box.values.join();
        expect(raw.contains('SecretTitle'), isFalse);
        expect(raw.contains('hidden body'), isFalse);
        expect(raw.contains('4111111111111111'), isFalse);
        expect(raw.contains('Gen3rated'), isFalse);
        expect((await repo.loadNotes(key)).first.body, 'hidden body text');
        expect((await repo.loadCards(key)).first.last4, '1111');
        expect((await repo.loadHistory(key)).first.value, 'Gen3rated!Value');
        // Vault loadAll must skip prefixed secure items (v1 compatibility).
        expect(await VaultRepository(box, crypto).loadAll(key), isEmpty);
      } finally {
        await box.close();
        await Hive.close();
        if (await dir.exists()) await dir.delete(recursive: true);
      }
    });

    test('v1 entry JSON without new fields still parses', () {
      final entry = VaultEntry.fromJson(<String, dynamic>{
        'id': 'old1',
        'title': 'Old',
        'password': 'x',
        'createdAt': 10,
        'updatedAt': 20,
      });
      expect(entry.lastUsedAt, 0);
      expect(entry.passwordUpdatedAt, 20);
    });
  });
}
