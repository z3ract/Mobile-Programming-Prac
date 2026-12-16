import '../entities/user_profile_entity.dart';

/// Outcome of an authentication or profile mutation operation.
class AuthResult {
  final bool isSuccess;
  final UserProfileEntity? user;
  final String? errorMessage;

  const AuthResult._({
    required this.isSuccess,
    this.user,
    this.errorMessage,
  });

  const AuthResult.success(UserProfileEntity user)
      : this._(isSuccess: true, user: user);

  const AuthResult.failure(String message)
      : this._(isSuccess: false, errorMessage: message);
}

/// Repository contract for local account registration, login, session, and profile edits.
abstract interface class IAuthRepository {
  Future<UserProfileEntity?> loadCurrentSession();

  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String password,
    String domisili = '',
  });

  Future<AuthResult> login({
    required String email,
    required String password,
  });

  Future<AuthResult> updateProfile({
    required String fullName,
    required String domisili,
    required String bio,
  });

  Future<void> logout();
}
