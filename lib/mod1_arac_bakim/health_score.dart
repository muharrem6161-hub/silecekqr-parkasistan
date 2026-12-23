import 'dart:math';

import '../models/maintenance_record.dart';

/// Bir bakım kaydının risk analizi.
class RecordRisk {
  final MaintenanceRecord record;
  final int daysLeft; // Hedef tarihe kalan gün (negatifse gecikmiş)
  final int? kmLeft; // Hedef KM'ye kalan km (negatifse aşılmış), hedef yoksa null
  final double dayRisk; // 0 - 1.5
  final double kmRisk; // 0 - 1.5
  final double risk; // max(dayRisk, kmRisk)

  const RecordRisk({
    required this.record,
    required this.daysLeft,
    required this.kmLeft,
    required this.dayRisk,
    required this.kmRisk,
    required this.risk,
  });

  bool get isOverdue => daysLeft < 0 || (kmLeft != null && kmLeft! < 0);

  /// Bildirim gönderilecek kadar yakın mı? (7 gün veya 500 km)
  bool get needsReminder =>
      isOverdue || daysLeft <= HealthScore.reminderDays ||
      (kmLeft != null && kmLeft! <= HealthScore.reminderKm);

  /// Kullanıcıya gösterilecek kısa açıklama.
  String get reason {
    final parts = <String>[];
    if (daysLeft < 0) {
      parts.add('${-daysLeft} gün gecikti');
    } else if (daysLeft == 0) {
      parts.add('bugün son gün');
    } else {
      parts.add('$daysLeft gün kaldı');
    }
    if (kmLeft != null) {
      parts.add(kmLeft! < 0 ? '${-kmLeft!} km aşıldı' : '$kmLeft km kaldı');
    }
    return parts.join(' • ');
  }
}

/// Sağlık skoru hesaplamasının sonucu.
class HealthScoreResult {
  final int score; // 0 - 100
  final List<RecordRisk> risks; // Tamamlanmamış kayıtların riskleri, en riskli başta

  const HealthScoreResult(this.score, this.risks);

  String get label {
    if (score >= 80) return 'Sağlıklı';
    if (score >= 50) return 'Dikkat';
    return 'Kritik';
  }

  List<RecordRisk> get reminders => risks.where((r) => r.needsReminder).toList();
}

/// Araç Bakım Sağlık Skoru (0-100) — KM ve tarih çift kriterli, tamamen
/// matematiksel algoritma (hiçbir yapay zeka API'si kullanılmaz).
///
/// Formül:
///  1) Her tamamlanmamış bakım kaydı için iki risk hesaplanır:
///     - Tarih riski:  kalanGün >= 30  -> 0
///                     0 < kalanGün < 30 -> (30 - kalanGün) / 30         (0..1)
///                     kalanGün <= 0  -> 1 + min(gecikmeGün, 30) / 60    (1..1.5)
///     - KM riski:     kalanKm >= 3000 -> 0
///                     0 < kalanKm < 3000 -> (3000 - kalanKm) / 3000     (0..1)
///                     kalanKm <= 0  -> 1 + min(aşımKm, 3000) / 6000     (1..1.5)
///       (hedef KM girilmemişse KM riski 0 kabul edilir)
///  2) Kaydın riski = max(tarihRiski, kmRiski)  -> hangi kriter daha acilse o.
///  3) Skor = 100 - 30 × Σ(kayıt riskleri), sonuç 0-100 aralığına sınırlanır.
///
/// Örnek: 6 gün kalan muayene (risk 0.8) + 500 km kalan yağ bakımı (risk 0.83)
///        -> 100 - 30 × 1.63 = 51  ("Dikkat")
class HealthScore {
  HealthScore._();

  static const int dayWindow = 30; // Riskin artmaya başladığı gün sayısı
  static const int kmWindow = 3000; // Riskin artmaya başladığı km farkı
  static const double penaltyPerRisk = 30; // 1 birim risk = 30 puan kayıp
  static const int reminderDays = 7;
  static const int reminderKm = 500;

  static double dayRisk(int daysLeft) {
    if (daysLeft >= dayWindow) return 0;
    if (daysLeft > 0) return (dayWindow - daysLeft) / dayWindow;
    return 1 + min(-daysLeft, dayWindow) / (dayWindow * 2);
  }

  static double kmRisk(int? kmLeft) {
    if (kmLeft == null || kmLeft >= kmWindow) return 0;
    if (kmLeft > 0) return (kmWindow - kmLeft) / kmWindow;
    return 1 + min(-kmLeft, kmWindow) / (kmWindow * 2);
  }

  /// İki tarih arasındaki gün farkı (saat bilgisi yok sayılır).
  static int daysBetween(DateTime from, DateTime to) {
    final a = DateTime(from.year, from.month, from.day);
    final b = DateTime(to.year, to.month, to.day);
    return (b.difference(a).inHours / 24).round();
  }

  static RecordRisk analyze(MaintenanceRecord r, int currentKm, DateTime now) {
    final daysLeft = daysBetween(now, r.dueDate);
    final kmLeft = r.targetKm == null ? null : r.targetKm! - currentKm;
    final dr = dayRisk(daysLeft);
    final kr = kmRisk(kmLeft);
    return RecordRisk(
      record: r,
      daysLeft: daysLeft,
      kmLeft: kmLeft,
      dayRisk: dr,
      kmRisk: kr,
      risk: max(dr, kr),
    );
  }

  static HealthScoreResult calculate(
    List<MaintenanceRecord> records,
    int currentKm, {
    DateTime? now,
  }) {
    final t = now ?? DateTime.now();
    final risks = records
        .where((r) => !r.isCompleted)
        .map((r) => analyze(r, currentKm, t))
        .toList()
      ..sort((a, b) => b.risk.compareTo(a.risk));
    final totalRisk = risks.fold<double>(0, (sum, r) => sum + r.risk);
    final score = (100 - penaltyPerRisk * totalRisk).round().clamp(0, 100);
    return HealthScoreResult(score, risks);
  }
}
