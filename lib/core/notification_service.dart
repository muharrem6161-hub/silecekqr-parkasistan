import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Yerel bildirim ve titreşim (haptik) işlemlerini tek yerde toplar.
///
/// Bildirim kimlik aralıkları:
///  - 1000000+ : QR cam uyarıları
///  - 2000000+ : bakım hatırlatmaları
///  - 3000000+ : otopark tarife uyarıları
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _ready = false;

  static const int alertIdBase = 1000000;
  static const int maintenanceIdBase = 2000000;
  static const int parkingIdBase = 3000000;

  /// Uzun-kısa-uzun titreşim deseni (milisaniye): bekle, titre, bekle, titre...
  static final Int64List _alertVibration =
      Int64List.fromList([0, 600, 250, 600, 250, 900]);

  AndroidNotificationDetails _channel(
    String id,
    String name,
    String description, {
    Importance importance = Importance.high,
    Int64List? vibration,
  }) =>
      AndroidNotificationDetails(
        id,
        name,
        channelDescription: description,
        importance: importance,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        vibrationPattern: vibration,
        icon: '@mipmap/ic_launcher',
      );

  NotificationDetails get _alertDetails => NotificationDetails(
        android: _channel(
          'qr_alerts',
          'SilecekQR Uyarıları',
          'Aracınızın cam etiketi okutulduğunda gelen uyarılar',
          importance: Importance.max,
          vibration: _alertVibration,
        ),
      );

  NotificationDetails get _maintenanceDetails => NotificationDetails(
        android: _channel(
          'maintenance',
          'Bakım Hatırlatmaları',
          'Yaklaşan veya geciken muayene, sigorta ve bakım kayıtları',
        ),
      );

  NotificationDetails get _parkingDetails => NotificationDetails(
        android: _channel(
          'parking',
          'Otopark Tarife Uyarıları',
          'Ücretli otopark süresi dolmak üzereyken gelen uyarılar',
          importance: Importance.max,
          vibration: _alertVibration,
        ),
      );

  /// Uygulama açılışında bir kez çağrılır. Android 13+ için bildirim izni ister.
  Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: settings);
      await _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
      _ready = true;
    } catch (e) {
      // Test ortamında veya desteklenmeyen platformda bildirim eklentisi
      // bulunmayabilir; uygulama çalışmaya devam etmeli.
      debugPrint('Bildirim servisi başlatılamadı: $e');
    }
  }

  Future<void> _show(int id, String title, String body, NotificationDetails d) async {
    if (!_ready) return;
    try {
      await _plugin.show(id: id, title: title, body: body, notificationDetails: d);
    } catch (e) {
      debugPrint('Bildirim gösterilemedi: $e');
    }
  }

  /// Araç sahibine "camınızdaki QR okutuldu" bildirimi + güçlü titreşim.
  Future<void> showQrAlert({
    required int alertId,
    required String plate,
    required String alertType,
    String senderNote = '',
  }) async {
    await vibrateStrong();
    await _show(
      alertIdBase + alertId,
      '🚗 $plate: $alertType',
      senderNote.isEmpty
          ? 'Cam etiketiniz okutuldu. Uygulamadan tek tuşla yanıt verin.'
          : 'Not: $senderNote',
      _alertDetails,
    );
  }

  /// Uyarıyı gönderen kişiye sürücünün yanıtı geldiğinde bildirim.
  Future<void> showOwnerReply({
    required int alertId,
    required String plate,
    required String reply,
  }) async {
    await vibrateLight();
    await _show(alertIdBase + 500000 + alertId, '✅ $plate sürücüsü yanıt verdi',
        reply, _alertDetails);
  }

  Future<void> showMaintenanceReminder({
    required int recordId,
    required String title,
    required String body,
  }) =>
      _show(maintenanceIdBase + recordId, title, body, _maintenanceDetails);

  Future<void> showParkingWarning({
    required int sessionId,
    required String title,
    required String body,
  }) async {
    await vibrateStrong();
    await _show(parkingIdBase + sessionId, title, body, _parkingDetails);
  }

  /// İleri tarihli bildirim planlar (uygulama kapalıyken de çalışır).
  /// Geçmiş bir zaman verilirse hiçbir şey yapmaz.
  Future<void> schedule({
    required int id,
    required DateTime when,
    required String title,
    required String body,
    bool parking = false,
  }) async {
    if (!_ready || !when.isAfter(DateTime.now())) return;
    try {
      await _plugin.zonedSchedule(
        id: id,
        scheduledDate: tz.TZDateTime.from(when.toUtc(), tz.UTC),
        notificationDetails: parking ? _parkingDetails : _maintenanceDetails,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: title,
        body: body,
      );
    } catch (e) {
      debugPrint('Bildirim planlanamadı: $e');
    }
  }

  Future<void> cancel(int id) async {
    if (!_ready) return;
    try {
      await _plugin.cancel(id: id);
    } catch (e) {
      debugPrint('Bildirim iptal edilemedi: $e');
    }
  }

  /// Güçlü haptik geri bildirim (uyarı geldiğinde).
  Future<void> vibrateStrong() async {
    try {
      await HapticFeedback.vibrate();
      await Future<void>.delayed(const Duration(milliseconds: 180));
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 180));
      await HapticFeedback.heavyImpact();
    } catch (_) {
      // Titreşim donanımı yoksa sessizce geç.
    }
  }

  /// Hafif haptik geri bildirim (buton onayı, yanıt).
  Future<void> vibrateLight() async {
    try {
      await HapticFeedback.mediumImpact();
    } catch (_) {
      // Titreşim donanımı yoksa sessizce geç.
    }
  }
}
