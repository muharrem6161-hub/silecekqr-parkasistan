import 'dart:math';

/// Ücretli otopark tarife durumu (belirli bir andaki anlık görüntü).
class TariffStatus {
  final Duration elapsed; // Park edildiğinden beri geçen süre
  final Duration remaining; // Tarifenin bitmesine kalan süre (aşımda negatif)
  final double paidFee; // Seçilen tarife için ödenen ücret
  final double currentFee; // Şu ana kadar oluşan toplam ücret
  final double progress; // 0..1 tarifenin ne kadarı kullanıldı

  const TariffStatus({
    required this.elapsed,
    required this.remaining,
    required this.paidFee,
    required this.currentFee,
    required this.progress,
  });

  bool get isOver => remaining.isNegative;
  Duration get overtime => isOver ? -remaining : Duration.zero;
  double get extraFee => max(0, currentFee - paidFee);

  /// Süre bitimine 15 dk veya daha az kaldıysa uyarı zamanı gelmiştir.
  bool get isWarning => !isOver && remaining <= TariffCalculator.warningBefore;
}

/// Otopark tarife sayacının hesaplamaları (3. Öğrenci).
///
/// Kural: Otoparklar başlayan her saat için ücret alır.
///   ücret = ⌈ geçen dakika / 60 ⌉ × saatlik ücret   (en az 1 saat)
class TariffCalculator {
  TariffCalculator._();

  /// Tarife bitiminden ne kadar önce uyarı verileceği.
  static const Duration warningBefore = Duration(minutes: 15);

  static int billedHours(int minutes) => max(1, (minutes / 60).ceil());

  static double feeFor(int minutes, double hourlyFee) =>
      billedHours(minutes) * hourlyFee;

  static TariffStatus status({
    required DateTime parkedAt,
    required int tariffMinutes,
    required double hourlyFee,
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    var elapsed = t.difference(parkedAt);
    if (elapsed.isNegative) elapsed = Duration.zero;
    final tariff = Duration(minutes: tariffMinutes);
    final remaining = tariff - elapsed;
    // Başlayan dakika da sayılır (0:30 geçtiyse 1. dakika başlamıştır).
    final elapsedMinutes = (elapsed.inSeconds / 60).ceil();
    return TariffStatus(
      elapsed: elapsed,
      remaining: remaining,
      paidFee: feeFor(tariffMinutes, hourlyFee),
      currentFee: feeFor(elapsedMinutes, hourlyFee),
      progress: tariffMinutes == 0
          ? 1
          : (elapsed.inSeconds / tariff.inSeconds).clamp(0.0, 1.0),
    );
  }

  /// Uyarı bildiriminin planlanacağı zaman.
  static DateTime warningTime(DateTime parkedAt, int tariffMinutes) =>
      parkedAt.add(Duration(minutes: tariffMinutes)).subtract(warningBefore);

  /// 3725 sn -> "01:02:05", negatifse başına "+" konur (aşım süresi).
  static String formatDuration(Duration d) {
    final neg = d.isNegative;
    final a = d.abs();
    final h = a.inHours.toString().padLeft(2, '0');
    final m = (a.inMinutes % 60).toString().padLeft(2, '0');
    final s = (a.inSeconds % 60).toString().padLeft(2, '0');
    return '${neg ? '+' : ''}$h:$m:$s';
  }
}
