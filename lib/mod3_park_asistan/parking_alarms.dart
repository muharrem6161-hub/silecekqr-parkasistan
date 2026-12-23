import '../core/notification_service.dart';
import '../models/parking_session.dart';
import 'tariff_calculator.dart';

/// Otopark tarife uyarı bildirimlerini planlar / iptal eder.
class ParkingAlarms {
  ParkingAlarms._();

  static int _id(int sessionId) => NotificationService.parkingIdBase + sessionId;

  static String _title(String plate) => '⏰ $plate: otopark süreniz dolmak üzere';

  static String _body(ParkingSession s) =>
      '${s.floorOrPillarNote} • Tarife bitimine 15 dk kaldı. '
      'Aşım olursa her başlayan saat için ek ücret alınır.';

  /// Süre bitimine 15 dk kala bildirim planlar (uygulama kapalı olsa da gelir).
  static Future<void> schedule(ParkingSession s, String plate) async {
    final id = s.id;
    if (id == null) return;
    await NotificationService.instance.cancel(_id(id));
    if (!s.isActive) return;
    await NotificationService.instance.schedule(
      id: _id(id),
      when: TariffCalculator.warningTime(s.parkedAt, s.tariffDurationMinutes),
      title: _title(plate),
      body: _body(s),
      parking: true,
    );
  }

  /// Uyarıyı hemen gösterir (uygulama açıkken sayaç 15 dk eşiğini geçince veya
  /// demo butonuyla). Planlanmış bildirimle aynı kimliği kullandığı için
  /// iki kez görünmez.
  static Future<void> showNow(ParkingSession s, String plate) =>
      NotificationService.instance.showParkingWarning(
        sessionId: s.id!,
        title: _title(plate),
        body: _body(s),
      );

  static Future<void> cancel(int sessionId) =>
      NotificationService.instance.cancel(_id(sessionId));
}
