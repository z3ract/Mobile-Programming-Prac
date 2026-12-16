import 'package:get/get.dart';
import '../../domain/entities/notification_preference_entity.dart';
import '../../domain/entities/nowcast_alert_entity.dart';
import '../../domain/repositories/i_nowcast_repository.dart';
import '../../domain/repositories/i_storage_repository.dart';
import '../../domain/services/i_notification_dispatcher.dart';
import '../../usecases/evaluate_weather_alerts_usecase.dart';
import 'atmosphere_controller.dart';
import 'seismic_controller.dart';

/// Reactive GetX controller for BMKG CAP Nowcast alerts, alert rules, and local OS notifications.
class AlertController extends GetxController {
  final INowcastRepository _nowcastRepository;
  final IStorageRepository _storageRepository;
  final INotificationDispatcher _notificationDispatcher;
  final EvaluateWeatherAlertsUseCase _evaluateAlertsUseCase;
  final AtmosphereController _atmosphereController;
  final SeismicController _seismicController;

  AlertController({
    required this._nowcastRepository,
    required this._storageRepository,
    required this._notificationDispatcher,
    required this._evaluateAlertsUseCase,
    required this._atmosphereController,
    required this._seismicController,
  });

  final RxList<NowcastRssItemEntity> nowcastItems =
      <NowcastRssItemEntity>[].obs;
  final Rxn<NowcastCapDetailEntity> selectedCapDetail =
      Rxn<NowcastCapDetailEntity>();
  final RxBool isLoadingCapDetail = false.obs;
  final RxnString capDetailError = RxnString();

  final RxList<AlertEvaluationEntity> evaluatedAlerts =
      <AlertEvaluationEntity>[].obs;
  final Rx<NotificationPreferenceEntity> preferences =
      const NotificationPreferenceEntity().obs;

  final RxBool isLoading = false.obs;
  final RxnString nowcastError = RxnString();
  final RxnString lastTestStatus = RxnString();

  final List<Worker> _workers = [];

  @override
  void onInit() {
    super.onInit();
    _workers.addAll([
      ever(_atmosphereController.forecast, (_) => reEvaluateAlerts()),
      ever(_seismicController.autoGempa, (_) => reEvaluateAlerts()),
      ever(_seismicController.gempaTerkini, (_) => reEvaluateAlerts()),
      ever(_seismicController.gempaGlobal, (_) => reEvaluateAlerts()),
    ]);
    bootstrap();
  }

  Future<void> bootstrap() async {
    final savedPrefs = await _storageRepository.loadNotificationPreferences();
    preferences.value = savedPrefs;
    await refreshNowcast();
  }

  Future<void> refreshNowcast({bool force = false}) async {
    isLoading.value = true;
    nowcastError.value = null;

    try {
      final items = await _nowcastRepository.fetchActiveNowcasts(
        forceRefresh: force,
      );
      nowcastItems.assignAll(items);
    } catch (_) {
      nowcastError.value =
          'Gagal memuat feed Peringatan Dini Cuaca BMKG (Nowcast).';
    } finally {
      isLoading.value = false;
      await reEvaluateAlerts();
    }
  }

  Future<void> openCapDetail(NowcastRssItemEntity item) async {
    isLoadingCapDetail.value = true;
    capDetailError.value = null;
    selectedCapDetail.value = null;

    try {
      final detail = await _nowcastRepository.fetchCapDetail(item.detailUrl);
      selectedCapDetail.value = detail;
    } catch (_) {
      capDetailError.value =
          'Detail CAP XML tidak dapat diunduh. Coba muat ulang.';
    } finally {
      isLoadingCapDetail.value = false;
    }
  }

  Future<void> reEvaluateAlerts({bool dispatchOsNotifications = true}) async {
    final evaluated = await _evaluateAlertsUseCase.execute(
      region: _atmosphereController.activeRegion.value,
      forecast: _atmosphereController.forecast.value,
      nowcasts: nowcastItems.toList(),
      latestQuake: _seismicController.autoGempa.value,
      recentQuakes: _seismicController.gempaTerkini.toList(),
      globalQuakes: _seismicController.gempaGlobal.toList(),
      preferences: preferences.value,
      dispatchOsNotifications: dispatchOsNotifications,
    );
    evaluatedAlerts.assignAll(evaluated);
  }

  Future<void> updatePreferences(NotificationPreferenceEntity updated) async {
    preferences.value = updated;
    await _storageRepository.saveNotificationPreferences(updated);
    await reEvaluateAlerts(dispatchOsNotifications: false);
  }

  Future<void> sendTestNotification() =>
      sendTestDisasterNotification(AlertCategory.nowcast);

  Future<void> sendTestDisasterNotification(AlertCategory category) async {
    await _notificationDispatcher.requestPermissionIfNeeded();
    final region = _atmosphereController.activeRegion.value;
    final now = DateTime.now();
    final hhmm =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    late final AlertEvaluationEntity sampleAlert;
    late final String statusLabel;

    if (category == AlertCategory.earthquake) {
      final latest = _seismicController.autoGempa.value;
      final magText = latest?.magnitude ?? '6.1';
      final wilayahText =
          latest?.wilayah ?? '45 km BaratDaya ${region.kotkab}';
      final depthText = latest?.kedalaman ?? '14 km';

      sampleAlert = AlertEvaluationEntity(
        id: 'demo_quake_${now.millisecondsSinceEpoch}',
        category: AlertCategory.earthquake,
        severity: AlertSeverity.danger,
        title: 'Peringatan Gempa M $magText SR',
        message: '$wilayahText (Kedalaman $depthText).',
        advice:
            'Lindungi kepala, jauhi kaca & bangunan retak, pantau pembaruan resmi BMKG.',
        timestamp: now,
        isOfficialBmkg: true,
      );
      statusLabel = 'Notifikasi uji Gempa Bumi dikirim ($hhmm).';
    } else if (category == AlertCategory.tsunami) {
      sampleAlert = AlertEvaluationEntity(
        id: 'demo_tsunami_${now.millisecondsSinceEpoch}',
        category: AlertCategory.tsunami,
        severity: AlertSeverity.danger,
        title: 'PERINGATAN POTENSI TSUNAMI • M 7.2 SR',
        message:
            'Simulasi gempa dangkal 10 km di lepas pantai dekat ${region.provinsi}.',
        advice:
            'Berpotensi tsunami. Segera jauhi pantai dan evakuasi menuju tempat lebih tinggi.',
        timestamp: now,
        isOfficialBmkg: true,
      );
      statusLabel = 'Notifikasi uji Potensi Tsunami dikirim ($hhmm).';
    } else {
      final current = _atmosphereController.forecast.value?.current;
      final conditionText = current != null
          ? '${current.weatherDesc} (${current.tempC.round()}°C)'
          : 'Pemantauan aktif TerraCast';

      sampleAlert = AlertEvaluationEntity(
        id: 'demo_notif_${now.millisecondsSinceEpoch}',
        category: AlertCategory.nowcast,
        severity: AlertSeverity.warning,
        title: 'TerraCast Alert • ${region.displayTitle}',
        message: '$conditionText di ${region.kotkab}.',
        advice:
            'Sistem notifikasi dini cuaca, gempa & tsunami aktif dan terhubung.',
        timestamp: now,
        isOfficialBmkg: true,
      );
      statusLabel =
          'Notifikasi uji Cuaca dikirim untuk ${region.displayTitle} ($hhmm).';
    }

    await _notificationDispatcher.dispatchAlert(sampleAlert);
    lastTestStatus.value = statusLabel;
  }

  List<NowcastRssItemEntity> get matchingProvinceNowcasts {
    final activeProv = _normalize(_atmosphereController.activeRegion.value.provinsi);
    if (activeProv.isEmpty) return const [];
    return nowcastItems.where((item) {
      final itemProv = _normalize(item.provinceName);
      final itemTitle = _normalize(item.title);
      return itemProv.contains(activeProv) ||
          activeProv.contains(itemProv) ||
          itemTitle.contains(activeProv);
    }).toList();
  }

  List<List<GeoPointEntity>> get activePolygonRings =>
      selectedCapDetail.value?.allPolygons ?? const [];

  String _normalize(String raw) {
    return raw
        .toLowerCase()
        .replaceAll('daerah khusus ibukota', 'dki')
        .replaceAll('daerah istimewa', 'di')
        .replaceAll('provinsi', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  @override
  void onClose() {
    for (final worker in _workers) {
      worker.dispose();
    }
    super.onClose();
  }
}
