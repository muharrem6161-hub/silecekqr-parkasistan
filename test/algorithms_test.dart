import 'package:flutter_test/flutter_test.dart';
import 'package:silecekqr_parkasistan/mod1_arac_bakim/health_score.dart';
import 'package:silecekqr_parkasistan/mod3_park_asistan/haversine.dart';
import 'package:silecekqr_parkasistan/mod3_park_asistan/tariff_calculator.dart';
import 'package:silecekqr_parkasistan/models/maintenance_record.dart';
import 'package:silecekqr_parkasistan/models/vehicle.dart';

void main() {
  group('Haversine mesafe', () {
    test('ekvatorda 1 derece boylam ≈ 111.195 km', () {
      final d = Haversine.distanceMeters(0, 0, 0, 1);
      expect(d, closeTo(111195, 5));
    });

    test('aynı nokta 0 m', () {
      expect(Haversine.distanceMeters(39.9, 41.24, 39.9, 41.24), 0);
    });

    test('Erzurum - Ankara kuş uçuşu ≈ 716 km', () {
      // Erzurum (39.9043, 41.2679) — Ankara (39.9334, 32.8597)
      final d = Haversine.distanceMeters(39.9043, 41.2679, 39.9334, 32.8597);
      expect(d / 1000, closeTo(716, 2));
    });

    test('kampüs içi kısa mesafe metre hassasiyetinde', () {
      // 0.001 derece enlem ≈ 111 m
      final d = Haversine.distanceMeters(39.9000, 41.2400, 39.9010, 41.2400);
      expect(d, closeTo(111.2, 0.5));
      expect(Haversine.format(d), '111 m');
      expect(Haversine.format(1240), '1,24 km');
      expect(Haversine.walkingMinutes(d), 2);
    });
  });

  group('Araç Bakım Sağlık Skoru', () {
    final now = DateTime(2026, 12, 1, 10);
    MaintenanceRecord rec({int days = 60, int? km, bool done = false}) => MaintenanceRecord(
          vehicleId: 1,
          title: 'x',
          category: 'Diğer',
          dueDate: DateTime(2026, 12, 1).add(Duration(days: days)),
          targetKm: km,
          cost: 0,
          isCompleted: done,
        );

    test('bakım yoksa veya hepsi uzaksa 100', () {
      expect(HealthScore.calculate([], 50000, now: now).score, 100);
      expect(HealthScore.calculate([rec(days: 90, km: 60000)], 50000, now: now).score, 100);
    });

    test('tamamlanan kayıtlar skoru etkilemez', () {
      expect(HealthScore.calculate([rec(days: -20, done: true)], 50000, now: now).score, 100);
    });

    test('örnek veri: 6 gün kalan muayene + 500 km kalan yağ bakımı = 51 (Dikkat)', () {
      final r = HealthScore.calculate([
        rec(days: 6), // tarih riski 24/30 = 0.8
        rec(days: 20, km: 85000), // km riski 2500/3000 = 0.833 > tarih riski 0.333
      ], 84500, now: now);
      expect(r.score, 51);
      expect(r.label, 'Dikkat');
      expect(r.reminders.length, 2); // 6 gün <= 7 ve 500 km <= 500
    });

    test('geciken bakım kritik, skor 0 altına düşmez', () {
      final r = HealthScore.calculate(
          [rec(days: -40), rec(days: -10, km: 40000), rec(days: 1)], 50000, now: now);
      expect(r.score, 0);
      expect(r.label, 'Kritik');
      expect(r.risks.first.isOverdue, isTrue);
    });

    test('risk fonksiyonlarının sınırları', () {
      expect(HealthScore.dayRisk(30), 0);
      expect(HealthScore.dayRisk(15), 0.5);
      expect(HealthScore.dayRisk(0), 1);
      expect(HealthScore.dayRisk(-30), 1.5);
      expect(HealthScore.dayRisk(-300), 1.5);
      expect(HealthScore.kmRisk(null), 0);
      expect(HealthScore.kmRisk(1500), 0.5);
      expect(HealthScore.kmRisk(-3000), 1.5);
    });
  });

  group('Otopark tarife sayacı', () {
    final parked = DateTime(2026, 12, 1, 10, 0);

    test('başlayan her saat ücretlenir', () {
      expect(TariffCalculator.feeFor(1, 40), 40);
      expect(TariffCalculator.feeFor(60, 40), 40);
      expect(TariffCalculator.feeFor(61, 40), 80);
      expect(TariffCalculator.feeFor(0, 40), 40); // en az 1 saat
    });

    test('tarife içinde, uyarı yok', () {
      final s = TariffCalculator.status(
          parkedAt: parked, tariffMinutes: 60, hourlyFee: 40, now: parked.add(const Duration(minutes: 20)));
      expect(s.remaining, const Duration(minutes: 40));
      expect(s.isWarning, isFalse);
      expect(s.isOver, isFalse);
      expect(s.currentFee, 40);
    });

    test('son 15 dakikada uyarı', () {
      final s = TariffCalculator.status(
          parkedAt: parked, tariffMinutes: 60, hourlyFee: 40, now: parked.add(const Duration(minutes: 46)));
      expect(s.isWarning, isTrue);
      expect(TariffCalculator.warningTime(parked, 60), DateTime(2026, 12, 1, 10, 45));
    });

    test('aşımda ek ücret ve süre', () {
      final s = TariffCalculator.status(
          parkedAt: parked,
          tariffMinutes: 60,
          hourlyFee: 40,
          now: parked.add(const Duration(minutes: 75, seconds: 30)));
      expect(s.isOver, isTrue);
      expect(s.overtime, const Duration(minutes: 15, seconds: 30));
      expect(s.currentFee, 80);
      expect(s.extraFee, 40);
      expect(TariffCalculator.formatDuration(s.remaining), '+00:15:30');
    });
  });

  group('Plaka ve QR token', () {
    test('plaka doğrulama ve biçimlendirme', () {
      expect(Vehicle.isValidPlate('25 ATU 2026'), isTrue);
      expect(Vehicle.isValidPlate('25atu2026'), isTrue);
      expect(Vehicle.isValidPlate('99 AB 123'), isFalse); // il kodu 81'den büyük
      expect(Vehicle.isValidPlate('ABC'), isFalse);
      expect(Vehicle.normalizePlate(' 25atu2026 '), '25 ATU 2026');
      expect(Vehicle.tokenFromPlate('25 ATU 2026'), 'SQR-25ATU2026');
    });
  });
}
