import '../../domain/entities/user_profile_entity.dart';

/// Adapter DTO converting UserProfileEntity to/from JSON maps for persistence.
class UserProfileDto {
  static Map<String, dynamic> toMap(UserProfileEntity user) {
    return {
      'id': user.id,
      'fullName': user.fullName,
      'email': user.email,
      'domisili': user.domisili,
      'bio': user.bio,
      'createdAt': user.createdAt.toIso8601String(),
    };
  }

  static UserProfileEntity fromMap(Map<String, dynamic> map) {
    return UserProfileEntity(
      id: map['id']?.toString() ?? '',
      fullName: map['fullName']?.toString() ?? '',
      email: map['email']?.toString() ?? '',
      domisili: map['domisili']?.toString() ?? '',
      bio: map['bio']?.toString() ?? '',
      createdAt: DateTime.tryParse(map['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}
