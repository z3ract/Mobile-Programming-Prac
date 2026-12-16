/// Immutable domain entity representing a registered TerraCast user profile.
class UserProfileEntity {
  final String id;
  final String fullName;
  final String email;
  final String domisili;
  final String bio;
  final DateTime createdAt;
  final bool isGuest;

  const UserProfileEntity({
    required this.id,
    required this.fullName,
    required this.email,
    this.domisili = '',
    this.bio = '',
    required this.createdAt,
    this.isGuest = false,
  });

  String get initials {
    final parts = fullName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }

  UserProfileEntity copyWith({
    String? id,
    String? fullName,
    String? email,
    String? domisili,
    String? bio,
    DateTime? createdAt,
    bool? isGuest,
  }) {
    return UserProfileEntity(
      id: id ?? this.id,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      domisili: domisili ?? this.domisili,
      bio: bio ?? this.bio,
      createdAt: createdAt ?? this.createdAt,
      isGuest: isGuest ?? this.isGuest,
    );
  }
}
