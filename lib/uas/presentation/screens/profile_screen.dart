import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../adapters/controllers/alert_controller.dart';
import '../../adapters/controllers/atmosphere_controller.dart';
import '../../adapters/controllers/auth_controller.dart';
import '../../domain/entities/user_profile_entity.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../theme/atmosphere_theme_strategy.dart';
import '../widgets/glass_card.dart';
import '../widgets/sky_atmosphere_background.dart';

/// User profile & session management screen matching TerraCast's frosted-glass aesthetic.
class ProfileScreen extends StatefulWidget {
  final VoidCallback? onOpenAlerts;

  const ProfileScreen({
    super.key,
    this.onOpenAlerts,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _domisiliController = TextEditingController();
  final TextEditingController _bioController = TextEditingController();
  String? _loadedUserId;

  @override
  void initState() {
    super.initState();
    if (Get.isRegistered<AuthController>()) {
      final authCtrl = Get.find<AuthController>();
      authCtrl.clearFeedback();
      _syncControllers(authCtrl.currentUser.value);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _domisiliController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _syncControllers(UserProfileEntity? user) {
    if (user == null || _loadedUserId == user.id) return;
    _loadedUserId = user.id;
    _nameController.text = user.fullName;
    _domisiliController.text = user.domisili;
    _bioController.text = user.bio;
  }

  @override
  Widget build(BuildContext context) {
    final authCtrl = Get.find<AuthController>();
    final atmosphereCtrl = Get.find<AtmosphereController>();
    final alertCtrl = Get.find<AlertController>();

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Obx(() {
        final slot = atmosphereCtrl.forecast.value?.current;
        final visualTheme = slot != null
            ? AtmosphereThemeRegistry.resolveByWeatherCode(
                slot.weatherCode,
                fallbackDesc: slot.weatherDesc,
                isNight: slot.isNightTime,
              )
            : AtmosphereThemeRegistry.resolveByWeatherCode(1);

        final user = authCtrl.currentUser.value;
        _syncControllers(user);

        return SkyAtmosphereBackground(
          visualTheme: visualTheme,
          enableMotion: false,
          child: SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 10),
                  child: Row(
                    children: [
                      InkWell(
                        onTap: () => Navigator.pop(context),
                        borderRadius: BorderRadius.circular(22),
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.16),
                            ),
                          ),
                          child: const Icon(
                            Icons.arrow_back_ios_new_rounded,
                            size: 16,
                            color: AppColors.onSurface,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Profil Pengguna',
                              style: AppTypography.headlineMd(),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              user != null
                                  ? 'Akun TerraCast Terverifikasi Lokal'
                                  : 'Mode Tamu · Masuk untuk menyimpan profil',
                              style: AppTypography.labelCompact(
                                color: AppColors.onSurfaceVariant,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 6, 18, 32),
                    physics: const BouncingScrollPhysics(),
                    children: [
                      if (user == null)
                        _buildGuestCard(context, authCtrl)
                      else ...[
                        _buildHeroProfileCard(
                          user: user,
                          atmosphereCtrl: atmosphereCtrl,
                          alertCtrl: alertCtrl,
                        ),
                        const SizedBox(height: 16),
                        _buildEditProfileCard(authCtrl),
                        const SizedBox(height: 16),
                        _buildPreparednessCard(context, alertCtrl),
                        const SizedBox(height: 16),
                        _buildLogoutButton(context, authCtrl),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildGuestCard(BuildContext context, AuthController authCtrl) {
    return GlassCard(
      borderRadius: 26,
      padding: const EdgeInsets.all(22),
      child: Column(
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.24)),
            ),
            child: const Icon(
              Icons.person_outline_rounded,
              color: AppColors.onSurface,
              size: 32,
            ),
          ),
          const SizedBox(height: 14),
          Text('Anda Sedang dalam Mode Tamu', style: AppTypography.headlineSm()),
          const SizedBox(height: 6),
          Text(
            'Masuk atau daftar akun lokal untuk menyimpan identitas profil, domisili pantauan, serta preferensi kesiapsiagaan bencana Anda.',
            textAlign: TextAlign.center,
            style: AppTypography.bodySm().copyWith(height: 1.45),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              key: const Key('profile_go_auth_button'),
              onPressed: () async {
                await authCtrl.logout();
                if (context.mounted) {
                  Navigator.of(context).popUntil((route) => route.isFirst);
                }
              },
              icon: const Icon(Icons.login_rounded, size: 18),
              label: const Text('Masuk atau Daftar Akun'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.22),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.30)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroProfileCard({
    required UserProfileEntity user,
    required AtmosphereController atmosphereCtrl,
    required AlertController alertCtrl,
  }) {
    final activeRegion = atmosphereCtrl.activeRegion.value;
    final favCount = atmosphereCtrl.favoriteRegions.length;
    final alertCount = alertCtrl.evaluatedAlerts.length;

    return GlassCard(
      borderRadius: 26,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      AppColors.primaryContainer.withValues(alpha: 0.85),
                      AppColors.tertiary.withValues(alpha: 0.65),
                    ],
                  ),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.38),
                    width: 1.5,
                  ),
                ),
                child: Text(
                  user.initials,
                  style: AppTypography.headlineMd(color: Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.fullName,
                      style: AppTypography.headlineSm(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email,
                      style: AppTypography.bodySm(
                        color: AppColors.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (user.domisili.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: AppColors.tertiary,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              user.domisili,
                              style: AppTypography.labelCompact(
                                color: AppColors.tertiary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Divider(color: Colors.white.withValues(alpha: 0.10), height: 1),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStatCell(
                  label: 'Lokasi Aktif',
                  value: activeRegion.displayTitle,
                  color: AppColors.onSurface,
                ),
              ),
              _buildVerticalRule(),
              Expanded(
                child: _buildStatCell(
                  label: 'Favorit',
                  value: '$favCount lokasi',
                  color: AppColors.tertiary,
                ),
              ),
              _buildVerticalRule(),
              Expanded(
                child: _buildStatCell(
                  label: 'Peringatan',
                  value: '$alertCount aktif',
                  color: alertCount > 0
                      ? AppColors.accentRose
                      : AppColors.accentEmerald,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEditProfileCard(AuthController authCtrl) {
    final isSubmitting = authCtrl.isSubmitting.value;
    final errorMsg = authCtrl.errorMessage.value;
    final statusMsg = authCtrl.statusMessage.value;

    return GlassCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'INFORMASI PROFIL',
            style: AppTypography.labelUppercase(color: AppColors.primary),
          ),
          const SizedBox(height: 12),
          _buildGlassField(
            fieldKey: const Key('profile_name_field'),
            controller: _nameController,
            hintText: 'Nama Lengkap',
            icon: Icons.person_outline_rounded,
          ),
          const SizedBox(height: 10),
          _buildGlassField(
            fieldKey: const Key('profile_domisili_field'),
            controller: _domisiliController,
            hintText: 'Domisili / Kota',
            icon: Icons.location_city_rounded,
          ),
          const SizedBox(height: 10),
          _buildGlassField(
            fieldKey: const Key('profile_bio_field'),
            controller: _bioController,
            hintText: 'Bio Singkat',
            icon: Icons.badge_outlined,
          ),
          if (errorMsg != null && errorMsg.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              errorMsg,
              style: AppTypography.labelCompact(color: AppColors.error),
            ),
          ],
          if (statusMsg != null && statusMsg.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              statusMsg,
              style: AppTypography.labelCompact(color: AppColors.accentEmerald),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: ElevatedButton.icon(
              key: const Key('profile_save_button'),
              onPressed: isSubmitting
                  ? null
                  : () => authCtrl.updateProfile(
                        fullName: _nameController.text,
                        domisili: _domisiliController.text,
                        bio: _bioController.text,
                      ),
              icon: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.check_rounded, size: 18),
              label: const Text('Simpan Perubahan'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white.withValues(alpha: 0.22),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.28)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPreparednessCard(
    BuildContext context,
    AlertController alertCtrl,
  ) {
    final prefs = alertCtrl.preferences.value;
    return GlassCard(
      borderRadius: 24,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'KESIAPSIAGAAN & NOTIFIKASI BENCANA',
            style: AppTypography.labelUppercase(),
          ),
          const SizedBox(height: 10),
          _buildPrefRow(
            icon: Icons.tsunami_rounded,
            label: 'Peringatan Potensi Tsunami',
            active: prefs.enableTsunamiAlert,
          ),
          _buildPrefRow(
            icon: Icons.waves_rounded,
            label:
                'Peringatan Gempa (M >= ${prefs.earthquakeMinMagnitude.toStringAsFixed(1)} SR)',
            active: prefs.enableEarthquakeAlert,
          ),
          _buildPrefRow(
            icon: Icons.campaign_rounded,
            label: 'Nowcast Cuaca Resmi BMKG',
            active: prefs.enableNowcastAlert,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 42,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                widget.onOpenAlerts?.call();
              },
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: const Text('Atur Preferensi Notifikasi'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.onSurface,
                side: BorderSide(color: Colors.white.withValues(alpha: 0.22)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLogoutButton(BuildContext context, AuthController authCtrl) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        key: const Key('profile_logout_button'),
        onPressed: () async {
          await authCtrl.logout();
          if (context.mounted) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          }
        },
        icon: const Icon(Icons.logout_rounded, size: 18),
        label: const Text('Keluar dari Akun'),
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.accentRose,
          backgroundColor: AppColors.accentRose.withValues(alpha: 0.14),
          side: BorderSide(color: AppColors.accentRose.withValues(alpha: 0.45)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
      ),
    );
  }

  Widget _buildPrefRow({
    required IconData icon,
    required String label,
    required bool active,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: active ? AppColors.tertiary : AppColors.onSurfaceMuted,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              style: AppTypography.bodySm(color: AppColors.onSurfaceSoft),
            ),
          ),
          Text(
            active ? 'Aktif' : 'Nonaktif',
            style: AppTypography.labelCompact(
              color: active ? AppColors.accentEmerald : AppColors.onSurfaceMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatCell({
    required String label,
    required String value,
    required Color color,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: AppTypography.labelCompact(color: AppColors.onSurfaceMuted)
              .copyWith(fontSize: 10.5),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: AppTypography.tabularSm(color: color).copyWith(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }

  Widget _buildVerticalRule() {
    return Container(
      width: 1,
      height: 24,
      margin: const EdgeInsets.symmetric(horizontal: 10),
      color: Colors.white.withValues(alpha: 0.10),
    );
  }

  Widget _buildGlassField({
    required Key fieldKey,
    required TextEditingController controller,
    required String hintText,
    required IconData icon,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 46),
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: fieldKey,
              controller: controller,
              style: AppTypography.bodyMd(color: AppColors.onSurface),
              cursorColor: AppColors.onSurface,
              decoration: InputDecoration(
                hintText: hintText,
                hintStyle: AppTypography.bodyMd(
                  color: AppColors.onSurfaceMuted,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
