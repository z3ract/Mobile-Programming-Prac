import 'package:get/get.dart';
import '../../domain/entities/user_profile_entity.dart';
import '../../domain/repositories/i_auth_repository.dart';

/// Reactive GetX controller orchestrating local Login, Register, Guest access, and Profile edits.
class AuthController extends GetxController {
  final IAuthRepository _authRepository;

  AuthController({required this._authRepository});

  final Rxn<UserProfileEntity> currentUser = Rxn<UserProfileEntity>();
  final RxBool isGuestMode = false.obs;
  final RxBool isReady = false.obs;
  final RxBool isSubmitting = false.obs;
  final RxnString errorMessage = RxnString();
  final RxnString statusMessage = RxnString();

  bool get isAuthenticated => currentUser.value != null;
  bool get canEnterApp => isAuthenticated || isGuestMode.value;

  @override
  void onInit() {
    super.onInit();
    bootstrap();
  }

  Future<void> bootstrap() async {
    final saved = await _authRepository.loadCurrentSession();
    currentUser.value = saved;
    isReady.value = true;
  }

  Future<bool> login({
    required String email,
    required String password,
  }) async {
    isSubmitting.value = true;
    errorMessage.value = null;
    statusMessage.value = null;

    try {
      final result = await _authRepository.login(
        email: email,
        password: password,
      );
      if (result.isSuccess && result.user != null) {
        currentUser.value = result.user;
        isGuestMode.value = false;
        return true;
      }
      errorMessage.value = result.errorMessage ?? 'Gagal masuk ke akun.';
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> register({
    required String fullName,
    required String email,
    required String password,
    String domisili = '',
  }) async {
    isSubmitting.value = true;
    errorMessage.value = null;
    statusMessage.value = null;

    try {
      final result = await _authRepository.register(
        fullName: fullName,
        email: email,
        password: password,
        domisili: domisili,
      );
      if (result.isSuccess && result.user != null) {
        currentUser.value = result.user;
        isGuestMode.value = false;
        return true;
      }
      errorMessage.value = result.errorMessage ?? 'Gagal mendaftarkan akun.';
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  Future<bool> updateProfile({
    required String fullName,
    required String domisili,
    required String bio,
  }) async {
    isSubmitting.value = true;
    errorMessage.value = null;
    statusMessage.value = null;

    try {
      final result = await _authRepository.updateProfile(
        fullName: fullName,
        domisili: domisili,
        bio: bio,
      );
      if (result.isSuccess && result.user != null) {
        currentUser.value = result.user;
        statusMessage.value = 'Profil berhasil diperbarui.';
        return true;
      }
      errorMessage.value = result.errorMessage ?? 'Gagal memperbarui profil.';
      return false;
    } finally {
      isSubmitting.value = false;
    }
  }

  void enterAsGuest() {
    errorMessage.value = null;
    statusMessage.value = null;
    isGuestMode.value = true;
  }

  Future<void> logout() async {
    await _authRepository.logout();
    currentUser.value = null;
    isGuestMode.value = false;
    errorMessage.value = null;
    statusMessage.value = null;
  }

  void clearFeedback() {
    errorMessage.value = null;
    statusMessage.value = null;
  }
}
