class SecureNote {
  const SecureNote({
    required this.id,
    required this.title,
    required this.body,
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
  });
  final String id;
  final String title;
  final String body;
  final bool favorite;
  final int createdAt;
  final int updatedAt;
  SecureNote copyWith({
    String? title,
    String? body,
    bool? favorite,
    int? updatedAt,
  }) => SecureNote(
    id: id,
    title: title ?? this.title,
    body: body ?? this.body,
    favorite: favorite ?? this.favorite,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'body': body,
    'favorite': favorite,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };
  factory SecureNote.fromJson(Map<String, dynamic> j) => SecureNote(
    id: j['id'] as String,
    title: (j['title'] as String?) ?? '',
    body: (j['body'] as String?) ?? '',
    favorite: (j['favorite'] as bool?) ?? false,
    createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
    updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
  );
  bool matches(String q) =>
      q.trim().isEmpty ||
      title.toLowerCase().contains(q.toLowerCase()) ||
      body.toLowerCase().contains(q.toLowerCase());
}

class BankCard {
  const BankCard({
    required this.id,
    required this.title,
    required this.cardholder,
    required this.number,
    required this.expiry,
    required this.cvv,
    this.pin = '',
    this.note = '',
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
  });
  final String id;
  final String title;
  final String cardholder;
  final String number;
  final String expiry;
  final String cvv;
  final String pin;
  final String note;
  final bool favorite;
  final int createdAt;
  final int updatedAt;
  String get last4 {
    final d = number.replaceAll(RegExp(r'\D'), '');
    return d.length <= 4 ? d : d.substring(d.length - 4);
  }

  BankCard copyWith({
    String? title,
    String? cardholder,
    String? number,
    String? expiry,
    String? cvv,
    String? pin,
    String? note,
    bool? favorite,
    int? updatedAt,
  }) => BankCard(
    id: id,
    title: title ?? this.title,
    cardholder: cardholder ?? this.cardholder,
    number: number ?? this.number,
    expiry: expiry ?? this.expiry,
    cvv: cvv ?? this.cvv,
    pin: pin ?? this.pin,
    note: note ?? this.note,
    favorite: favorite ?? this.favorite,
    createdAt: createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'cardholder': cardholder,
    'number': number,
    'expiry': expiry,
    'cvv': cvv,
    'pin': pin,
    'note': note,
    'favorite': favorite,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };
  factory BankCard.fromJson(Map<String, dynamic> j) => BankCard(
    id: j['id'] as String,
    title: (j['title'] as String?) ?? '',
    cardholder: (j['cardholder'] as String?) ?? '',
    number: (j['number'] as String?) ?? '',
    expiry: (j['expiry'] as String?) ?? '',
    cvv: (j['cvv'] as String?) ?? '',
    pin: (j['pin'] as String?) ?? '',
    note: (j['note'] as String?) ?? '',
    favorite: (j['favorite'] as bool?) ?? false,
    createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
    updatedAt: (j['updatedAt'] as num?)?.toInt() ?? 0,
  );
  bool matches(String q) =>
      q.trim().isEmpty ||
      title.toLowerCase().contains(q.toLowerCase()) ||
      cardholder.toLowerCase().contains(q.toLowerCase()) ||
      last4.contains(q.trim());
}

class GeneratorHistoryItem {
  const GeneratorHistoryItem({
    required this.id,
    required this.value,
    required this.mode,
    required this.createdAt,
  });
  final String id;
  final String value;
  final String mode;
  final int createdAt;
  Map<String, dynamic> toJson() => {
    'id': id,
    'value': value,
    'mode': mode,
    'createdAt': createdAt,
  };
  factory GeneratorHistoryItem.fromJson(Map<String, dynamic> j) =>
      GeneratorHistoryItem(
        id: j['id'] as String,
        value: (j['value'] as String?) ?? '',
        mode: (j['mode'] as String?) ?? 'password',
        createdAt: (j['createdAt'] as num?)?.toInt() ?? 0,
      );
}
