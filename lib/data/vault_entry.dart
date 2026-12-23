class VaultEntry {
  const VaultEntry({
    required this.id,
    required this.title,
    this.username = '',
    this.email = '',
    required this.password,
    this.url = '',
    this.category = 'other',
    this.note = '',
    this.favorite = false,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String username;
  final String email;
  final String password;
  final String url;
  final String category;
  final String note;
  final bool favorite;
  final int createdAt;
  final int updatedAt;

  static const List<String> categories = <String>[
    'social',
    'email',
    'banking',
    'shopping',
    'work',
    'entertainment',
    'other',
  ];

  VaultEntry copyWith({
    String? title,
    String? username,
    String? email,
    String? password,
    String? url,
    String? category,
    String? note,
    bool? favorite,
    int? updatedAt,
  }) {
    return VaultEntry(
      id: id,
      title: title ?? this.title,
      username: username ?? this.username,
      email: email ?? this.email,
      password: password ?? this.password,
      url: url ?? this.url,
      category: category ?? this.category,
      note: note ?? this.note,
      favorite: favorite ?? this.favorite,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'username': username,
    'email': email,
    'password': password,
    'url': url,
    'category': category,
    'note': note,
    'favorite': favorite,
    'createdAt': createdAt,
    'updatedAt': updatedAt,
  };

  factory VaultEntry.fromJson(Map<String, dynamic> json) {
    return VaultEntry(
      id: json['id'] as String,
      title: (json['title'] as String?) ?? '',
      username: (json['username'] as String?) ?? '',
      email: (json['email'] as String?) ?? '',
      password: (json['password'] as String?) ?? '',
      url: (json['url'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'other',
      note: (json['note'] as String?) ?? '',
      favorite: (json['favorite'] as bool?) ?? false,
      createdAt: (json['createdAt'] as num?)?.toInt() ?? 0,
      updatedAt: (json['updatedAt'] as num?)?.toInt() ?? 0,
    );
  }

  bool matches(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return true;
    return title.toLowerCase().contains(q) ||
        username.toLowerCase().contains(q) ||
        email.toLowerCase().contains(q) ||
        url.toLowerCase().contains(q) ||
        category.toLowerCase().contains(q) ||
        note.toLowerCase().contains(q);
  }
}
