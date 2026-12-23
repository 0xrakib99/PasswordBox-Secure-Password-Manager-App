import 'dart:convert';

import 'package:hive/hive.dart';

import '../core/crypto_service.dart';
import 'vault_entry.dart';

/// Stores vault entries in Hive as AES-256-GCM ciphertext only.
///
/// The Hive box maps entry id -> encrypted envelope string. No title,
/// username, password, category or any other field is ever written in
/// plain text; decryption happens in memory after unlock.
class VaultRepository {
  VaultRepository(this._box, this._crypto);

  final Box<dynamic> _box;
  final CryptoService _crypto;

  int get rawCount => _box.length;
  Box<dynamic> get box => _box;

  Future<List<VaultEntry>> loadAll(List<int> vaultKey) async {
    final entries = <VaultEntry>[];
    for (final key in _box.keys) {
      if (key is String && key.contains(':')) continue;
      final raw = _box.get(key);
      if (raw is! String) continue;
      final plain = await _crypto.decryptString(vaultKey, raw);
      entries.add(
        VaultEntry.fromJson(jsonDecode(plain) as Map<String, dynamic>),
      );
    }
    entries.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return entries;
  }

  Future<void> save(VaultEntry entry, List<int> vaultKey) async {
    final envelope = await _crypto.encryptString(
      vaultKey,
      jsonEncode(entry.toJson()),
    );
    await _box.put(entry.id, envelope);
  }

  Future<void> delete(String id) => _box.delete(id);
}
