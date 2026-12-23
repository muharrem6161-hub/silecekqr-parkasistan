import '../models/qr_alert.dart';

/// Araç sahibinin tek tuşla verebileceği hazır yanıtlar.
class AlertReplies {
  AlertReplies._();

  static const List<String> statuses = [
    QrAlert.status5,
    QrAlert.status15,
    QrAlert.statusResolved,
  ];

  /// Seçilen duruma göre uyarıyı gönderene gösterilecek mesaj.
  static String messageFor(String status, String alertType) {
    switch (status) {
      case QrAlert.status5:
        return 'Haber verdiğiniz için teşekkürler, 5 dakika içinde aracımın yanındayım.';
      case QrAlert.status15:
        return 'Uyarınızı aldım, en geç 15 dakika içinde geliyorum.';
      case QrAlert.statusResolved:
        return alertType == QrAlert.typeLights
            ? 'Farımı/camımı kapattım, teşekkür ederim!'
            : 'Durum çözüldü, teşekkür ederim!';
      default:
        return '';
    }
  }

  static String buttonLabel(String status) {
    switch (status) {
      case QrAlert.status5:
        return '5 Dk';
      case QrAlert.status15:
        return '15 Dk';
      default:
        return 'Çözüldü';
    }
  }
}
