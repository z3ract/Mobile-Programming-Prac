import 'dart:math' as math;
import '../domain/entities/earthquake_entity.dart';
import '../domain/entities/notification_preference_entity.dart';
import '../domain/entities/nowcast_alert_entity.dart';
import '../domain/entities/region_entity.dart';
import '../domain/entities/weather_entity.dart';
import '../domain/repositories/i_storage_repository.dart';
import '../domain/services/i_notification_dispatcher.dart';
import '../domain/strategies/weather_advisory_strategy.dart';
import '../domain/utils/meteorology_calculator.dart';

/// Evaluates BMKG weather, nowcast warnings, and earthquakes to trigger deduplicated OS alerts.
class EvaluateWeatherAlertsUseCase {
  final IStorageRepository _storageRepository;
  final INotificationDispatcher _notificationDispatcher;

  const EvaluateWeatherAlertsUseCase({
    required this._storageRepository,
    required this._notificationDispatcher,
  });

  Future<List<AlertEvaluationEntity>> execute({
    required RegionEntity region,
    required WeatherForecastEntity? forecast,
    required List<NowcastRssItemEntity> nowcasts,
    required EarthquakeEntity? latestQuake,
    List<EarthquakeEntity> recentQuakes = const [],
    List<EarthquakeEntity> globalQuakes = const [],
    required NotificationPreferenceEntity preferences,
    bool dispatchOsNotifications = true,
  }) async {
    final List<AlertEvaluationEntity> alerts = [];
    final DateTime now = DateTime.now();

    _evaluateTsunamiHazards(
      alerts: alerts,
      region: region,
      latestQuake: latestQuake,
      recentQuakes: recentQuakes,
      globalQuakes: globalQuakes,
      now: now,
    );

    _evaluateNowcasts(
      alerts: alerts,
      region: region,
      nowcasts: nowcasts,
      now: now,
    );

    if (forecast != null) {
      _evaluateWeatherSlot(
        alerts: alerts,
        region: region,
        forecast: forecast,
        preferences: preferences,
        now: now,
      );
    }

    _evaluateEarthquakes(
      alerts: alerts,
      region: region,
      latestQuake: latestQuake,
      recentQuakes: recentQuakes,
      globalQuakes: globalQuakes,
      preferences: preferences,
      now: now,
    );

    if (dispatchOsNotifications) {
      await _dispatchEnabledNotifications(
        alerts: alerts,
        preferences: preferences,
      );
    }

    return alerts;
  }

  void _evaluateNowcasts({
    required List<AlertEvaluationEntity> alerts,
    required RegionEntity region,
    required List<NowcastRssItemEntity> nowcasts,
    required DateTime now,
  }) {
    final normalizedProvince = _normalizeProvince(region.provinsi);
    if (normalizedProvince.isEmpty) return;

    for (final item in nowcasts) {
      final itemProv = _normalizeProvince(item.provinceName);
      final itemTitle = _normalizeProvince(item.title);
      final matches = itemProv.contains(normalizedProvince) ||
          normalizedProvince.contains(itemProv) ||
          itemTitle.contains(normalizedProvince);
      if (!matches) continue;

      alerts.add(
        AlertEvaluationEntity(
          id: 'nowcast_${item.id}',
          category: AlertCategory.nowcast,
          severity: AlertSeverity.danger,
          title: item.title,
          message: item.description,
          advice:
              'Peringatan dini cuaca resmi BMKG aktif di provinsi ${region.provinsi}. Pantau detail area terdampak.',
          timestamp: now,
          isOfficialBmkg: true,
          detailUrl: item.detailUrl,
        ),
      );
    }
  }

  void _evaluateWeatherSlot({
    required List<AlertEvaluationEntity> alerts,
    required RegionEntity region,
    required WeatherForecastEntity forecast,
    required NotificationPreferenceEntity preferences,
    required DateTime now,
  }) {
    final slot = forecast.current;
    final policy = WeatherCodeRegistry.resolvePolicy(
      slot.weatherCode,
      fallbackDesc: slot.weatherDesc,
    );

    if (policy.isRainHazard) {
      alerts.add(
        AlertEvaluationEntity(
          id: 'rain_${region.adm4}_${slot.timeLabel}_${slot.weatherCode}',
          category: AlertCategory.rain,
          severity: policy.severity,
          title: '${policy.shortLabel} di ${region.displayTitle}',
          message:
              '${slot.weatherDesc} (${slot.tempC.round()}°C, kelembapan ${slot.humidity}%, curah hujan ${slot.precipitationMm.toStringAsFixed(1)} mm).',
          advice: policy.activityRecommendation,
          timestamp: now,
        ),
      );
    }

    if (slot.tempC >= preferences.heatThresholdC) {
      alerts.add(
        AlertEvaluationEntity(
          id: 'heat_${region.adm4}_${slot.timeLabel}_${slot.tempC.round()}',
          category: AlertCategory.heat,
          severity: AlertSeverity.warning,
          title: 'Suhu Panas ${slot.tempC.round()}°C di ${region.displayTitle}',
          message:
              'Suhu udara melampaui ambang batas ${preferences.heatThresholdC.toStringAsFixed(0)}°C (terasa seperti ${forecast.feelsLikeC.round()}°C).',
          advice:
              'Perbanyak minum air putih, hindari paparan matahari langsung terlalu lama, dan gunakan tabir surya.',
          timestamp: now,
        ),
      );
    }

    if (slot.visibilityMeters > 0 && slot.visibilityMeters < 3000) {
      alerts.add(
        AlertEvaluationEntity(
          id: 'vis_${region.adm4}_${slot.timeLabel}_${slot.visibilityMeters}',
          category: AlertCategory.visibility,
          severity: AlertSeverity.advisory,
          title: 'Jarak Pandang Terbatas (${slot.visibilityText})',
          message:
              'Visibilitas di ${region.displayTitle} menurun akibat ${slot.weatherDesc.toLowerCase()}.',
          advice:
              'Berhati-hati saat berkendara dan pastikan pencahayaan kendaraan berfungsi optimal.',
          timestamp: now,
        ),
      );
    }
  }

  void _evaluateTsunamiHazards({
    required List<AlertEvaluationEntity> alerts,
    required RegionEntity region,
    required EarthquakeEntity? latestQuake,
    required List<EarthquakeEntity> recentQuakes,
    required List<EarthquakeEntity> globalQuakes,
    required DateTime now,
  }) {
    final Set<String> seenKeys = {};
    final List<EarthquakeEntity> candidates = [
      ?latestQuake,
      ...recentQuakes,
      ...globalQuakes,
    ];

    for (final quake in candidates) {
      if (!quake.hasTsunamiPotential) continue;
      if (!seenKeys.add(quake.uniqueKey)) continue;

      final distanceText = _formatQuakeDistanceSuffix(region, quake);
      final sourceLabel = quake.isGlobalSource ? 'USGS' : 'BMKG';

      alerts.add(
        AlertEvaluationEntity(
          id: 'tsunami_${quake.uniqueKey}',
          category: AlertCategory.tsunami,
          severity: AlertSeverity.danger,
          title: 'PERINGATAN POTENSI TSUNAMI · $sourceLabel M ${quake.magnitude}',
          message:
              '${quake.wilayah}$distanceText • Kedalaman ${quake.kedalaman} • ${quake.jam}.',
          advice:
              '${quake.potensi}. Segera jauhi garis pantai dan evakuasi ke dataran yang lebih tinggi.',
          timestamp: now,
          isOfficialBmkg: !quake.isGlobalSource,
          detailUrl: quake.detailUrl,
        ),
      );
    }
  }

  void _evaluateEarthquakes({
    required List<AlertEvaluationEntity> alerts,
    required RegionEntity region,
    required EarthquakeEntity? latestQuake,
    required List<EarthquakeEntity> recentQuakes,
    required List<EarthquakeEntity> globalQuakes,
    required NotificationPreferenceEntity preferences,
    required DateTime now,
  }) {
    final Set<String> seenKeys = {};

    if (latestQuake != null) {
      seenKeys.add(latestQuake.uniqueKey);
      _evaluateSingleEarthquake(
        alerts: alerts,
        region: region,
        quake: latestQuake,
        minMagnitude: preferences.earthquakeMinMagnitude,
        now: now,
      );
    }

    int extraRecentCount = 0;
    for (final quake in recentQuakes) {
      if (extraRecentCount >= 2) break;
      if (!seenKeys.add(quake.uniqueKey)) continue;
      if (quake.magnitudeValue < preferences.earthquakeMinMagnitude) continue;

      final km = _distanceKm(region, quake);
      final isSignificant =
          quake.magnitudeValue >= 6.0 || (km != null && km <= 500.0);
      if (!isSignificant) continue;

      _evaluateSingleEarthquake(
        alerts: alerts,
        region: region,
        quake: quake,
        minMagnitude: preferences.earthquakeMinMagnitude,
        now: now,
      );
      extraRecentCount++;
    }

    if (!preferences.enableGlobalEarthquakeAlert) return;

    int extraGlobalCount = 0;
    final double globalThreshold =
        math.max(preferences.earthquakeMinMagnitude, 6.0);
    for (final quake in globalQuakes) {
      if (extraGlobalCount >= 2) break;
      if (!seenKeys.add(quake.uniqueKey)) continue;

      final km = _distanceKm(region, quake);
      final meetsStrongGlobal = quake.magnitudeValue >= globalThreshold;
      final meetsNearbyGlobal =
          quake.magnitudeValue >= preferences.earthquakeMinMagnitude &&
              km != null &&
              km <= 500.0;
      if (!meetsStrongGlobal && !meetsNearbyGlobal) continue;

      _evaluateSingleEarthquake(
        alerts: alerts,
        region: region,
        quake: quake,
        minMagnitude: preferences.earthquakeMinMagnitude,
        now: now,
      );
      extraGlobalCount++;
    }
  }

  void _evaluateSingleEarthquake({
    required List<AlertEvaluationEntity> alerts,
    required RegionEntity region,
    required EarthquakeEntity quake,
    required double minMagnitude,
    required DateTime now,
  }) {
    if (quake.magnitudeValue < minMagnitude) return;

    final distanceText = _formatQuakeDistanceSuffix(region, quake);
    final title = quake.isGlobalSource
        ? 'Gempa Global USGS M ${quake.magnitude}'
        : 'Gempa BMKG M ${quake.magnitude} SR';

    alerts.add(
      AlertEvaluationEntity(
        id: 'quake_${quake.uniqueKey}',
        category: AlertCategory.earthquake,
        severity: quake.magnitudeValue >= 6.0 || quake.hasTsunamiPotential
            ? AlertSeverity.danger
            : AlertSeverity.warning,
        title: title,
        message: '${quake.wilayah}$distanceText • ${quake.jam}.',
        advice: quake.potensi,
        timestamp: now,
        isOfficialBmkg: !quake.isGlobalSource,
        detailUrl: quake.detailUrl,
      ),
    );
  }

  double? _distanceKm(RegionEntity region, EarthquakeEntity quake) {
    final lat = quake.latitude;
    final lon = quake.longitude;
    if (lat == null || lon == null) return null;
    return MeteorologyCalculator.calculateDistanceKm(
      region.latitude,
      region.longitude,
      lat,
      lon,
    );
  }

  String _formatQuakeDistanceSuffix(
    RegionEntity region,
    EarthquakeEntity quake,
  ) {
    final km = _distanceKm(region, quake);
    if (km == null) return '';
    return ' (~${MeteorologyCalculator.formatDistance(km)} dari ${region.displayTitle})';
  }

  Future<void> _dispatchEnabledNotifications({
    required List<AlertEvaluationEntity> alerts,
    required NotificationPreferenceEntity preferences,
  }) async {
    final Map<AlertCategory, bool> categoryEnabledMap = {
      AlertCategory.nowcast: preferences.enableNowcastAlert,
      AlertCategory.rain: preferences.enableRainAlert,
      AlertCategory.heat: preferences.enableHeatAlert,
      AlertCategory.earthquake: preferences.enableEarthquakeAlert,
      AlertCategory.tsunami: preferences.enableTsunamiAlert,
      AlertCategory.visibility:
          preferences.enableRainAlert || preferences.enableNowcastAlert,
    };

    for (final alert in alerts) {
      final isEnabled = categoryEnabledMap[alert.category] ?? false;
      if (!isEnabled) continue;

      final alreadyNotified =
          await _storageRepository.hasNotifiedAlert(alert.id);
      if (alreadyNotified) continue;

      await _notificationDispatcher.dispatchAlert(alert);
      await _storageRepository.markAlertNotified(alert.id);
    }
  }

  String _normalizeProvince(String raw) {
    return raw
        .toLowerCase()
        .replaceAll('daerah khusus ibukota', 'dki')
        .replaceAll('daerah istimewa', 'di')
        .replaceAll('provinsi', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
