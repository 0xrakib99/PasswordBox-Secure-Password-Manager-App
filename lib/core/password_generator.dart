import 'dart:math';

class GeneratorOptions {
  const GeneratorOptions({
    this.length = 16,
    this.uppercase = true,
    this.lowercase = true,
    this.digits = true,
    this.symbols = true,
    this.excludeAmbiguous = false,
  });

  final int length;
  final bool uppercase;
  final bool lowercase;
  final bool digits;
  final bool symbols;
  final bool excludeAmbiguous;

  GeneratorOptions copyWith({
    int? length,
    bool? uppercase,
    bool? lowercase,
    bool? digits,
    bool? symbols,
    bool? excludeAmbiguous,
  }) {
    return GeneratorOptions(
      length: length ?? this.length,
      uppercase: uppercase ?? this.uppercase,
      lowercase: lowercase ?? this.lowercase,
      digits: digits ?? this.digits,
      symbols: symbols ?? this.symbols,
      excludeAmbiguous: excludeAmbiguous ?? this.excludeAmbiguous,
    );
  }
}

class PasswordGenerator {
  PasswordGenerator([Random? random]) : _random = random ?? Random.secure();

  final Random _random;

  static const String _upper = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ';
  static const String _lower = 'abcdefghijklmnopqrstuvwxyz';
  static const String _digits = '0123456789';
  static const String _symbols = r'!@#$%^&*()-_=+[]{};:,.<>?';
  static const String _ambiguous = 'Il1O0o';

  List<String> _classes(GeneratorOptions options) {
    final classes = <String>[];
    void add(bool enabled, String chars) {
      if (!enabled) return;
      var result = chars;
      if (options.excludeAmbiguous) {
        result = result.split('').where((c) => !_ambiguous.contains(c)).join();
      }
      if (result.isNotEmpty) classes.add(result);
    }

    add(options.uppercase, _upper);
    add(options.lowercase, _lower);
    add(options.digits, _digits);
    add(options.symbols, _symbols);
    if (classes.isEmpty) classes.add(_lower);
    return classes;
  }

  String generate(GeneratorOptions options) {
    final length = options.length.clamp(4, 128);
    final classes = _classes(options);
    final all = classes.join();
    final chars = <String>[];
    // Guarantee at least one character from every selected class.
    for (final cls in classes) {
      if (chars.length >= length) break;
      chars.add(cls[_random.nextInt(cls.length)]);
    }
    while (chars.length < length) {
      chars.add(all[_random.nextInt(all.length)]);
    }
    chars.shuffle(_random);
    return chars.join();
  }

  /// 0 = very weak, 4 = very strong. Used for the strength meter.
  static int strengthScore(String password) {
    if (password.isEmpty) return 0;
    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    final hasLower = password.contains(RegExp('[a-z]'));
    final hasUpper = password.contains(RegExp('[A-Z]'));
    final hasDigit = password.contains(RegExp('[0-9]'));
    final hasSymbol = password.contains(RegExp(r'[^A-Za-z0-9]'));
    final variety = [
      hasLower,
      hasUpper,
      hasDigit,
      hasSymbol,
    ].where((v) => v).length;
    if (variety >= 3) score++;
    if (password.length >= 16 && variety >= 3) score++;
    return score.clamp(0, 4);
  }
}
