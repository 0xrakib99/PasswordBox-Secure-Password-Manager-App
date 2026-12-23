import '../data/vault_entry.dart';
import 'password_generator.dart';

class SecurityReport {
  const SecurityReport({
    required this.score,
    required this.weak,
    required this.duplicates,
    required this.old,
  });
  final int score;
  final List<VaultEntry> weak;
  final List<VaultEntry> duplicates;
  final List<VaultEntry> old;
  int get warningCount => weak.length + duplicates.length + old.length;
}

class SecurityAudit {
  static const int oldAfterDays = 180;
  static bool isWeak(String password) =>
      password.length < 8 || PasswordGenerator.strengthScore(password) <= 1;
  static SecurityReport analyze(List<VaultEntry> entries) {
    if (entries.isEmpty) {
      return const SecurityReport(
        score: 100,
        weak: [],
        duplicates: [],
        old: [],
      );
    }
    final weak = entries.where((e) => isWeak(e.password)).toList();
    final byPassword = <String, List<VaultEntry>>{};
    for (final e in entries) {
      byPassword.putIfAbsent(e.password, () => []).add(e);
    }
    final duplicates = byPassword.values
        .where((g) => g.length > 1)
        .expand((g) => g)
        .toList();
    final old = entries.where((e) => e.passwordAgeDays > oldAfterDays).toList();
    var score = 100;
    score -= (weak.length * 40 / entries.length).round();
    score -= (duplicates.length * 35 / entries.length).round();
    score -= (old.length * 25 / entries.length).round();
    return SecurityReport(
      score: score.clamp(0, 100),
      weak: weak,
      duplicates: duplicates,
      old: old,
    );
  }
}
