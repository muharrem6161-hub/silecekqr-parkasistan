import 'dart:math';

/// İki GPS koordinatı arasındaki kuş uçuşu mesafeyi Haversine formülüyle
/// hesaplar (3. Öğrenci). Hazır kütüphane fonksiyonu kullanılmaz.
///
/// Formül:
///   a = sin²(Δφ/2) + cos(φ1) · cos(φ2) · sin²(Δλ/2)
///   c = 2 · atan2(√a, √(1−a))
///   d = R · c        (R = 6 371 000 m, Dünya'nın ortalama yarıçapı)
/// φ: enlem, λ: boylam (radyan cinsinden)
class Haversine {
  Haversine._();

  static const double earthRadiusMeters = 6371000;

  /// Ortalama yürüme hızı: 4.8 km/sa = 80 m/dk.
  static const double walkingMetersPerMinute = 80;

  static double _toRad(double deg) => deg * pi / 180;

  static double distanceMeters(double lat1, double lon1, double lat2, double lon2) {
    final dLat = _toRad(lat2 - lat1);
    final dLon = _toRad(lon2 - lon1);
    final a = pow(sin(dLat / 2), 2) +
        cos(_toRad(lat1)) * cos(_toRad(lat2)) * pow(sin(dLon / 2), 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  /// 85 -> "85 m", 1240 -> "1,24 km"
  static String format(double meters) {
    if (meters < 1000) return '${meters.round()} m';
    return '${(meters / 1000).toStringAsFixed(2).replaceAll('.', ',')} km';
  }

  /// Tahmini yürüme süresi (dakika, en az 1).
  static int walkingMinutes(double meters) =>
      max(1, (meters / walkingMetersPerMinute).ceil());
}
