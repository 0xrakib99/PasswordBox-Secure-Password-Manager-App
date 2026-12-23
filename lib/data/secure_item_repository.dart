import 'dart:convert';
import 'package:hive/hive.dart';
import '../core/crypto_service.dart';
import 'secure_item.dart';

/// Notes, bank cards and generator history share the encrypted vault box
/// under prefixed keys. Every value is an AES-256-GCM envelope; no plain
/// text note/card/history is ever written to Hive.
class SecureItemRepository {
  SecureItemRepository(this._box, this._crypto);
  final Box<dynamic> _box;
  final CryptoService _crypto;

  Future<List<T>> _load<T>(
    String prefix,
    T Function(Map<String, dynamic>) fromJson,
  ) async {
    final out = <T>[];
    for (final key in _box.keys) {
      if (key is! String || !key.startsWith(prefix)) continue;
      final raw = _box.get(key);
      if (raw is! String) continue;
      final plain = await _crypto.decryptString(_key!, raw);
      out.add(fromJson(jsonDecode(plain) as Map<String, dynamic>));
    }
    return out;
  }

  List<int>? _key;
  Future<List<SecureNote>> loadNotes(List<int> key) async {
    _key = key;
    final l = await _load('note:', SecureNote.fromJson);
    l.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return l;
  }

  Future<List<BankCard>> loadCards(List<int> key) async {
    _key = key;
    final l = await _load('card:', BankCard.fromJson);
    l.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return l;
  }

  Future<List<GeneratorHistoryItem>> loadHistory(List<int> key) async {
    _key = key;
    final l = await _load('history:', GeneratorHistoryItem.fromJson);
    l.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return l;
  }

  Future<void> saveNote(SecureNote n, List<int> key) =>
      _save('note:${n.id}', n.toJson(), key);
  Future<void> saveCard(BankCard c, List<int> key) =>
      _save('card:${c.id}', c.toJson(), key);
  Future<void> saveHistory(GeneratorHistoryItem h, List<int> key) =>
      _save('history:${h.id}', h.toJson(), key);
  Future<void> _save(String k, Map<String, dynamic> json, List<int> key) async {
    await _box.put(k, await _crypto.encryptString(key, jsonEncode(json)));
  }

  Future<void> deleteNote(String id) => _box.delete('note:$id');
  Future<void> deleteCard(String id) => _box.delete('card:$id');
  Future<void> clearHistory() async {
    final keys = _box.keys
        .where((k) => k is String && k.startsWith('history:'))
        .toList();
    await _box.deleteAll(keys);
  }
}
