import 'dart:math';

enum GeneratorMode { password, pin, passphrase, pronounceable }

class GeneratorOptions {
  const GeneratorOptions({
    this.length = 16,
    this.uppercase = true,
    this.lowercase = true,
    this.digits = true,
    this.symbols = true,
    this.excludeAmbiguous = false,
    this.mode = GeneratorMode.password,
    this.wordCount = 4,
  });

  final int length;
  final bool uppercase;
  final bool lowercase;
  final bool digits;
  final bool symbols;
  final bool excludeAmbiguous;
  final GeneratorMode mode;
  final int wordCount;

  GeneratorOptions copyWith({
    int? length,
    bool? uppercase,
    bool? lowercase,
    bool? digits,
    bool? symbols,
    bool? excludeAmbiguous,
    GeneratorMode? mode,
    int? wordCount,
  }) {
    return GeneratorOptions(
      length: length ?? this.length,
      uppercase: uppercase ?? this.uppercase,
      lowercase: lowercase ?? this.lowercase,
      digits: digits ?? this.digits,
      symbols: symbols ?? this.symbols,
      excludeAmbiguous: excludeAmbiguous ?? this.excludeAmbiguous,
      mode: mode ?? this.mode,
      wordCount: wordCount ?? this.wordCount,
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
    switch (options.mode) {
      case GeneratorMode.pin:
        return generatePin(options.length);
      case GeneratorMode.passphrase:
        return generatePassphrase(options.wordCount);
      case GeneratorMode.pronounceable:
        return generatePronounceable(options.length);
      case GeneratorMode.password:
        break;
    }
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

  static const List<String> _words = <String>[
    'river',
    'tiger',
    'mango',
    'cloud',
    'stone',
    'light',
    'garden',
    'silver',
    'ocean',
    'forest',
    'window',
    'bridge',
    'planet',
    'coffee',
    'winter',
    'summer',
    'market',
    'village',
    'harbor',
    'meadow',
    'candle',
    'mirror',
    'rocket',
    'velvet',
    'bamboo',
    'desert',
    'island',
    'jungle',
    'kitten',
    'lemon',
    'mountain',
    'nectar',
    'orange',
    'pencil',
    'quartz',
    'rainbow',
    'saffron',
    'thunder',
    'umbrella',
    'valley',
    'walnut',
    'yellow',
    'zephyr',
    'anchor',
    'basket',
    'castle',
    'dolphin',
    'emerald',
    'falcon',
    'glacier',
    'horizon',
    'ivory',
    'jasmine',
    'kettle',
    'lagoon',
    'magnet',
    'notebook',
    'orchid',
    'penguin',
    'quiver',
    'ribbon',
    'sunset',
    'tulip',
    'violet',
    'willow',
    'xenon',
    'yonder',
    'zebra',
  ];

  String generatePin(int length) {
    final n = length.clamp(4, 12);
    return List<String>.generate(n, (_) => '${_random.nextInt(10)}').join();
  }

  String generatePassphrase(int wordCount) {
    final n = wordCount.clamp(3, 8);
    final words = List<String>.generate(n, (_) {
      final w = _words[_random.nextInt(_words.length)];
      return '${w[0].toUpperCase()}${w.substring(1)}';
    });
    return '${words.join('-')}-${_random.nextInt(90) + 10}';
  }

  String generatePronounceable(int length) {
    const consonants = 'bcdfghjklmnprstvz';
    const vowels = 'aeiou';
    final n = length.clamp(6, 32);
    final buffer = StringBuffer();
    var consonantTurn = true;
    while (buffer.length < n) {
      final pool = consonantTurn ? consonants : vowels;
      buffer.write(pool[_random.nextInt(pool.length)]);
      consonantTurn = !consonantTurn;
    }
    var result = buffer.toString().substring(0, n);
    result = '${result[0].toUpperCase()}${result.substring(1)}';
    return '$result${_random.nextInt(90) + 10}';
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
