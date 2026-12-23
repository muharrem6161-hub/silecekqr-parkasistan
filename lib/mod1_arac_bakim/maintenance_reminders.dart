import '../core/notification_service.dart';
import '../core/ui_helpers.dart';
import '../models/maintenance_record.dart';
import '../models/vehicle.dart';
import 'health_score.dart';

/// Yaklaşan veya geciken bakımlar için yerel bildirim üretir ve planlar.
class MaintenanceReminders {
  MaintenanceReminders._();

  /// Aracın tüm kayıtlarını tarar; 7 gün / 500 km içinde olan veya geciken
  /// her bakım için hemen bildirim gösterir. Gönderilen bildirim sayısını döner.
  static Future<int> notifyDue(Vehicle v, List<MaintenanceRecord> records) async {
    final result = HealthScore.calculate(records, v.currentKm);
    var sent = 0;
    for (final r in result.reminders) {
      final id = r.record.id;
      if (id == null) continue;
      await NotificationService.instance.showMaintenanceReminder(
        recordId: id,
        title: r.isOverdue
            ? '⚠️ Geciken bakım: ${r.record.title}'
            : '🔧 Yaklaşan bakım: ${r.record.title}',
        body: '${v.plateCode} • ${r.reason} • Sağlık skoru: ${result.score}/100',
      );
      sent++;
    }
    return sent;
  }

  /// Hedef tarihten 1 gün önce saat 09:00 için bildirim planlar. Kayıt
  /// tamamlandıysa veya silindiyse plan iptal edilir.
  static Future<void> schedule(Vehicle v, MaintenanceRecord r) async {
    final id = r.id;
    if (id == null) return;
    final notifId = NotificationService.maintenanceIdBase + 500000 + id;
    await NotificationService.instance.cancel(notifId);
    if (r.isCompleted) return;
    final d = r.dueDate.subtract(const Duration(days: 1));
    await NotificationService.instance.schedule(
      id: notifId,
      when: DateTime(d.year, d.month, d.day, 9),
      title: '🔧 Yarın: ${r.title}',
      body: '${v.plateCode} • Hedef tarih ${Ui.date.format(r.dueDate)}',
    );
  }

  static Future<void> cancel(int recordId) => NotificationService.instance
      .cancel(NotificationService.maintenanceIdBase + 500000 + recordId);
}
