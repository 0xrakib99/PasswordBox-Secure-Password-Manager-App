import 'dart:convert';

import '../core/crypto_service.dart';
import 'vault_entry.dart';

class MergeResult {
  const MergeResult({
    required this.merged,
    required this.added,
    required this.updated,
    required this.skipped,
    required this.changedEntries,
  });

  final List<VaultEntry> merged;
  final int added;
  final int updated;
  final int skipped;

  /// Entries that must be written back to storage.
  final List<VaultEntry> changedEntries;
}

/// Encrypted backup export/import.
///
/// Format (JSON): header with KDF parameters + one AES-256-GCM envelope
/// holding every entry. The backup password is independent of the master
/// password, so a backup can be restored on a fresh install.
class BackupService {
  BackupService(this._crypto);

  final CryptoService _crypto;

  static const String formatName = 'passwordbox-backup';
  static const int formatVersion = 1;

  Future<String> exportBackup(
    List<VaultEntry> entries,
    String backupPassword,
  ) async {
    final salt = _crypto.randomBytes(CryptoService.saltLength);
    final key = await _crypto.deriveKey(backupPassword, salt);
    final payload = jsonEncode(<String, dynamic>{
      'entries': entries.map((e) => e.toJson()).toList(),
    });
    final cipher = await _crypto.encryptString(key, payload);
    return const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
      'format': formatName,
      'version': formatVersion,
      'createdAt': DateTime.now().toIso8601String(),
      'kdf': <String, dynamic>{
        'alg': 'PBKDF2-HMAC-SHA256',
        'iterations': CryptoService.kdfIterations,
        'salt': base64Encode(salt),
      },
      'cipher': cipher,
    });
  }

  /// Decrypts a backup. Throws [FormatException] for a wrong/corrupt file
  /// and an authentication error for a wrong backup password. Nothing is
  /// mutated here; the caller previews and confirms before merging.
  Future<List<VaultEntry>> decryptBackup(
    String text,
    String backupPassword,
  ) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map<String, dynamic> || decoded['format'] != formatName) {
      throw const FormatException('Not a PasswordBox backup file');
    }
    final version = (decoded['version'] as num?)?.toInt() ?? 0;
    if (version > formatVersion) {
      throw const FormatException('Backup version is newer than this app');
    }
    final kdf = decoded['kdf'] as Map<String, dynamic>?;
    final cipher = decoded['cipher'] as String?;
    if (kdf == null || cipher == null) {
      throw const FormatException('Backup file is incomplete');
    }
    final salt = base64Decode(kdf['salt'] as String);
    final iterations =
        (kdf['iterations'] as num?)?.toInt() ?? CryptoService.kdfIterations;
    final key = await _crypto.deriveKey(
      backupPassword,
      salt,
      iterations: iterations,
    );
    final plain = await _crypto.decryptString(key, cipher);
    final payload = jsonDecode(plain) as Map<String, dynamic>;
    final list = payload['entries'] as List<dynamic>? ?? <dynamic>[];
    return list
        .map((e) => VaultEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// Last-write-wins merge by entry id. Importing the same backup twice
  /// changes nothing the second time.
  static MergeResult merge(
    List<VaultEntry> existing,
    List<VaultEntry> incoming,
  ) {
    final byId = <String, VaultEntry>{for (final e in existing) e.id: e};
    var added = 0;
    var updated = 0;
    var skipped = 0;
    final changed = <VaultEntry>[];
    for (final entry in incoming) {
      final current = byId[entry.id];
      if (current == null) {
        byId[entry.id] = entry;
        added++;
        changed.add(entry);
      } else if (entry.updatedAt > current.updatedAt) {
        byId[entry.id] = entry;
        updated++;
        changed.add(entry);
      } else {
        skipped++;
      }
    }
    final merged = byId.values.toList()
      ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return MergeResult(
      merged: merged,
      added: added,
      updated: updated,
      skipped: skipped,
      changedEntries: changed,
    );
  }
}
