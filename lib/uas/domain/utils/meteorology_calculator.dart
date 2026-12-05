import 'dart:math' as math;

/// WHO-standard UV Index classification with Indonesian category label and guidance.
class UvIndexGuidance {
  final String category;
  final String advice;
  final int level;

  const UvIndexGuidance({
    required this.category,
    required this.advice,
    required this.level,
  });
}

/// Pure Dart meteorological and geospatial calculations with O(1) compass lookup.
class MeteorologyCalculator {
  static const double _earthRadiusKm = 6371.0;

  static const List<String> _compass16 = [
    'N',
    'NNE',
    'NE',
    'ENE',
    'E',
    'ESE',
    'SE',
    'SSE',
    'S',
    'SSW',
    'SW',
    'WSW',
    'W',
    'WNW',
    'NW',
    'NNW',
  ];

  static const Map<String, String> _windDirectionMap = {
    'N': 'Utara',
    'NNE': 'Utara Timur Laut',
    'NE': 'Timur Laut',
    'ENE': 'Timur Timur Laut',
    'E': 'Timur',
    'ESE': 'Timur Tenggara',
    'SE': 'Tenggara',
    'SSE': 'Selatan Tenggara',
    'S': 'Selatan',
    'SSW': 'Selatan Barat Daya',
    'SW': 'Barat Daya',
    'WSW': 'Barat Barat Daya',
    'W': 'Barat',
    'WNW': 'Barat Barat Laut',
    'NW': 'Barat Laut',
    'NNW': 'Utara Barat Laut',
    'VARIABLE': 'Berubah-ubah',
  };

  /// Magnus-Tetens approximation for dew point temperature in Celsius.
  static double calculateDewPointC(double tempC, int humidityPct) {
    final double rh = humidityPct.clamp(1, 100).toDouble();
    const double a = 17.27;
    const double b = 237.7;
    final double gamma = ((a * tempC) / (b + tempC)) + math.log(rh / 100.0);
    return (b * gamma) / (a - gamma);
  }

  /// Steadman / Rothfusz heat index approximation for warm tropical humidity.
  static double calculateFeelsLikeC(double tempC, int humidityPct) {
    final double rh = humidityPct.clamp(0, 100).toDouble();
    if (tempC < 27.0 || rh < 40.0) {
      return tempC;
    }
    final double tempF = (tempC * 9.0 / 5.0) + 32.0;
    final double hiF = -42.379 +
        (2.04901523 * tempF) +
        (10.14333127 * rh) -
        (0.22475541 * tempF * rh) -
        (0.00683783 * tempF * tempF) -
        (0.05481717 * rh * rh) +
        (0.00122874 * tempF * tempF * rh) +
        (0.00085282 * tempF * rh * rh) -
        (0.00000199 * tempF * tempF * rh * rh);
    return (hiF - 32.0) * 5.0 / 9.0;
  }

  /// Great-circle Haversine distance in kilometers.
  static double calculateDistanceKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    final double dLat = _toRadians(lat2 - lat1);
    final double dLon = _toRadians(lon2 - lon1);
    final double radLat1 = _toRadians(lat1);
    final double radLat2 = _toRadians(lat2);

    final double sinHalfLat = math.sin(dLat / 2.0);
    final double sinHalfLon = math.sin(dLon / 2.0);
    final double a = (sinHalfLat * sinHalfLat) +
        (math.cos(radLat1) * math.cos(radLat2) * sinHalfLon * sinHalfLon);
    final double c = 2.0 * math.atan2(math.sqrt(a), math.sqrt(1.0 - a));
    return _earthRadiusKm * c;
  }

  static String formatDistance(double km) {
    if (km < 1.0) {
      return '${(km * 1000.0).round()} m';
    }
    return '${km.toStringAsFixed(1)} km';
  }

  /// Validates whether coordinates lie within Indonesia's geographic bounding box.
  static bool isWithinIndonesiaBounds(double lat, double lon) {
    return lat >= -11.5 && lat <= 6.5 && lon >= 94.5 && lon <= 141.5;
  }

  /// Translates BMKG wind direction codes in O(1) time.
  static String windDirectionLabel(String code) {
    final normalized = code.trim().toUpperCase();
    return _windDirectionMap[normalized] ??
        (normalized.isEmpty ? 'Tidak diketahui' : normalized);
  }

  /// Maps wind azimuth degrees (0..360) to 16-point compass code in O(1) time.
  static String degreeToWindCode(int degrees) =>
      _compass16[((((degrees % 360) + 360) % 360) / 22.5).round() % 16];

  /// Computes the opposite outflow compass code from incoming azimuth degrees.
  static String oppositeWindCode(int degrees) => degreeToWindCode(degrees + 180);

  /// Classifies UV Index value according to WHO 5-tier scale.
  static UvIndexGuidance classifyUvIndex(double uvIndex) {
    if (uvIndex < 3.0) {
      return const UvIndexGuidance(
        category: 'Rendah',
        advice: 'Aman beraktivitas di luar ruangan.',
        level: 0,
      );
    }
    if (uvIndex < 6.0) {
      return const UvIndexGuidance(
        category: 'Sedang',
        advice: 'Gunakan kacamata hitam dan tabir surya SPF 30+.',
        level: 1,
      );
    }
    if (uvIndex < 8.0) {
      return const UvIndexGuidance(
        category: 'Tinggi',
        advice: 'Kurangi paparan langsung pukul 10.00–16.00, pakai SPF 30+.',
        level: 2,
      );
    }
    if (uvIndex < 11.0) {
      return const UvIndexGuidance(
        category: 'Sangat Tinggi',
        advice: 'Hindari sinar matahari langsung, pakai topi & SPF 50+.',
        level: 3,
      );
    }
    return const UvIndexGuidance(
      category: 'Ekstrem',
      advice: 'Hindari aktivitas luar ruangan, perlindungan penuh wajib dipakai.',
      level: 4,
    );
  }

  static double _toRadians(double degrees) => degrees * (math.pi / 180.0);
}
