import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../adapters/controllers/atmosphere_controller.dart';
import '../../adapters/controllers/auth_controller.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/atmosphere_theme_strategy.dart';
import '../widgets/glass_card.dart';
import '../widgets/sky_atmosphere_background.dart';

/// Translucent frosted-glass Login & Register screen harmonized with TerraCast's sky canvas.
class AuthScreen extends StatefulWidget {
  final bool enableAmbientMotion;

  const AuthScreen({
    super.key,
    this.enableAmbientMotion = true,
  });

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegisterMode = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  String? _localError;

  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _domisiliController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _domisiliController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  void _switchMode(bool registerMode, AuthController authCtrl) {
    if (_isRegisterMode == registerMode) return;
    authCtrl.clearFeedback();
    setState(() {
      _isRegisterMode = registerMode;
      _localError = null;
    });
  }

  Future<void> _submit(AuthController authCtrl) async {
    authCtrl.clearFeedback();
    setState(() => _localError = null);

    if (_isRegisterMode) {
      if (_passwordController.text != _confirmPasswordController.text) {
        setState(() {
          _localError = 'Konfirmasi kata sandi tidak cocok.';
        });
        return;
      }
      await authCtrl.register(
        fullName: _nameController.text,
        email: _emailController.text,
        password: _passwordController.text,
        domisili: _domisiliController.text,
      );
      return;
    }

    await authCtrl.login(
      email: _emailController.text,
      password: _passwordController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();
    final atmosphereCtrl = Get.isRegistered<AtmosphereController>()
        ? Get.find<AtmosphereController>()
        : null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Obx(() {
        final slot = atmosphereCtrl?.forecast.value?.current;
        final visualTheme = slot != null
            ? AtmosphereThemeRegistry.resolveByWeatherCode(
                slot.weatherCode,
                fallbackDesc: slot.weatherDesc,
                isNight: slot.isNightTime,
              )
            : AtmosphereThemeRegistry.resolveByWeatherCode(1);

        final activeError = _localError ?? authCtrl.errorMessage.value;
        final isSubmitting = authCtrl.isSubmitting.value;

        return SkyAtmosphereBackground(
          visualTheme: visualTheme,
          enableMotion: widget.enableAmbientMotion,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 28),
                physics: const BouncingScrollPhysics(),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildBrandHeader(),
                      const SizedBox(height: 24),
                      GlassCard(
                        borderRadius: 28,
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _buildModeSwitch(authCtrl),
                            const SizedBox(height: 18),
                            if (_isRegisterMode) ...[
                              _buildGlassField(
                                fieldKey: const Key('auth_name_field'),
                                controller: _nameController,
                                hintText: 'Nama Lengkap',
                                icon: Icons.person_outline_rounded,
                                textInputAction: TextInputAction.next,
                              ),
                              const SizedBox(height: 12),
                            ],
                            _buildGlassField(
                              fieldKey: const Key('auth_email_field'),
                              controller: _emailController,
                              hintText: 'Alamat Email',
                              icon: Icons.mail_outline_rounded,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                            ),
                            if (_isRegisterMode) ...[
                              const SizedBox(height: 12),
                              _buildGlassField(
                                fieldKey: const Key('auth_domisili_field'),
                                controller: _domisiliController,
                                hintText: 'Domisili / Kota (opsional)',
                                icon: Icons.location_on_outlined,
                                textInputAction: TextInputAction.next,
                              ),
                            ],
                            const SizedBox(height: 12),
                            _buildGlassField(
                              fieldKey: const Key('auth_password_field'),
                              controller: _passwordController,
                              hintText: 'Kata Sandi',
                              icon: Icons.lock_outline_rounded,
                              obscureText: _obscurePassword,
                              textInputAction: _isRegisterMode
                                  ? TextInputAction.next
                                  : TextInputAction.done,
                              onSubmitted: _isRegisterMode
                                  ? null
                                  : (_) => _submit(authCtrl),
                              suffix: IconButton(
                                onPressed: () => setState(
                                  () => _obscurePassword = !_obscurePassword,
                                ),
                                icon: Icon(
                                  _obscurePassword
                                      ? Icons.visibility_outlined
                                      : Icons.visibility_off_outlined,
                                  size: 18,
                                  color: AppColors.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if (_isRegisterMode) ...[
                              const SizedBox(height: 12),
                              _buildGlassField(
                                fieldKey:
                                    const Key('auth_confirm_password_field'),
                                controller: _confirmPasswordController,
                                hintText: 'Konfirmasi Kata Sandi',
                                icon: Icons.verified_user_outlined,
                                obscureText: _obscureConfirmPassword,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submit(authCtrl),
                                suffix: IconButton(
                                  onPressed: () => setState(
                                    () => _obscureConfirmPassword =
                                        !_obscureConfirmPassword,
                                  ),
                                  icon: Icon(
                                    _obscureConfirmPassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 18,
                                    color: AppColors.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                            if (activeError != null &&
                                activeError.isNotEmpty) ...[
                              const SizedBox(height: 14),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.accentRose
                                      .withValues(alpha: 0.16),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: AppColors.accentRose
                                        .withValues(alpha: 0.45),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.error_outline_rounded,
                                      size: 17,
                                      color: AppColors.error,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        activeError,
                                        style: AppTypography.labelCompact(
                                          color: AppColors.error,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 18),
                            SizedBox(
                              height: 48,
                              child: ElevatedButton(
                                key: const Key('auth_submit_button'),
                                onPressed: isSubmitting
                                    ? null
                                    : () => _submit(authCtrl),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor:
                                      Colors.white.withValues(alpha: 0.22),
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor:
                                      Colors.white.withValues(alpha: 0.12),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(
                                      color:
                                          Colors.white.withValues(alpha: 0.30),
                                    ),
                                  ),
                                ),
                                child: isSubmitting
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        _isRegisterMode
                                            ? 'Daftar Akun'
                                            : 'Masuk ke TerraCast',
                                        style: AppTypography.bodyLg(
                                          color: Colors.white,
                                        ).copyWith(fontWeight: FontWeight.w600),
                                      ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            Center(
                              child: TextButton(
                                onPressed: () =>
                                    _switchMode(!_isRegisterMode, authCtrl),
                                child: Text(
                                  _isRegisterMode
                                      ? 'Sudah punya akun? Masuk di sini'
                                      : 'Belum punya akun? Daftar sekarang',
                                  style: AppTypography.bodySm(
                                    color: AppColors.primary,
                                  ).copyWith(fontWeight: FontWeight.w500),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton.icon(
                          key: const Key('auth_guest_button'),
                          onPressed: authCtrl.enterAsGuest,
                          icon: const Icon(
                            Icons.arrow_forward_rounded,
                            size: 16,
                            color: AppColors.onSurfaceVariant,
                          ),
                          label: Text(
                            'Lanjutkan sebagai Tamu',
                            style: AppTypography.bodySm(
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildBrandHeader() {
    return Column(
      children: [
        Container(
          width: 66,
          height: 66,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.14),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.28),
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: AppColors.primaryContainer.withValues(alpha: 0.30),
                blurRadius: 24,
              ),
            ],
          ),
          child: const Icon(
            Icons.public_rounded,
            color: Colors.white,
            size: 32,
          ),
        ),
        const SizedBox(height: 14),
        Text(
          'TerraCast Nusantara',
          style: AppTypography.headlineLg(),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Text(
          'Pemantau Cuaca Global, Seismik & Peringatan Bencana',
          style: AppTypography.bodySm(),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  Widget _buildModeSwitch(AuthController authCtrl) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.10)),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildModePill(
              key: const Key('auth_mode_login'),
              label: 'Masuk',
              selected: !_isRegisterMode,
              onTap: () => _switchMode(false, authCtrl),
            ),
          ),
          Expanded(
            child: _buildModePill(
              key: const Key('auth_mode_register'),
              label: 'Daftar',
              selected: _isRegisterMode,
              onTap: () => _switchMode(true, authCtrl),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModePill({
    required Key key,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected
              ? Colors.white.withValues(alpha: 0.20)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: selected
              ? Border.all(color: Colors.white.withValues(alpha: 0.22))
              : null,
        ),
        child: Text(
          label,
          style: AppTypography.bodySm(
            color: selected ? AppColors.onSurface : AppColors.onSurfaceMuted,
          ).copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildGlassField({
    required Key fieldKey,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
    bool obscureText = false,
    TextInputType? keyboardType,
    TextInputAction? textInputAction,
    ValueChanged<String>? onSubmitted,
    Widget? suffix,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 48),
      padding: EdgeInsets.only(left: 14, right: suffix != null ? 4 : 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 19, color: AppColors.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: fieldKey,
              controller: controller,
              obscureText: obscureText,
              keyboardType: keyboardType,
              textInputAction: textInputAction,
              onSubmitted: onSubmitted,
              style: AppTypography.bodyMd(color: AppColors.onSurface),
              cursorColor: AppColors.onSurface,
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: AppTypography.bodyMd(
                  color: AppColors.onSurfaceMuted,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
              ),
            ),
          ),
          ?suffix,
        ],
      ),
    );
  }
}
