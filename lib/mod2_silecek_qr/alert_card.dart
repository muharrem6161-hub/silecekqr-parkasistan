import 'package:material_ui/material_ui.dart';

import '../core/app_theme.dart';
import '../core/ui_helpers.dart';
import '../models/qr_alert.dart';

/// Uyarı türüne göre ikon.
IconData alertIcon(String type) {
  switch (type) {
    case QrAlert.typeBlocking:
      return Icons.no_crash;
    case QrAlert.typeLights:
      return Icons.highlight;
    case QrAlert.typeTowing:
      return Icons.car_crash;
    default:
      return Icons.emergency;
  }
}

/// Uyarı durumuna göre renk: bekliyor = turuncu, yanıtlandı = yeşil.
Color alertStatusColor(String status) =>
    status == QrAlert.statusWaiting ? AppTheme.warn : AppTheme.ok;

/// Uyarıyı gönderen kişinin gördüğü durum kartı. Sürücü yanıt verince anında
/// yeşile döner (veritabanı değişikliğini dinleyen ekranlarda kullanılır).
class SenderStatusCard extends StatelessWidget {
  final QrAlert alert;
  final VoidCallback? onDelete;
  const SenderStatusCard({super.key, required this.alert, this.onDelete});

  @override
  Widget build(BuildContext context) {
    final answered = alert.isAnswered;
    final color = alertStatusColor(alert.status);
    return Card(
      color: answered ? AppTheme.ok.withValues(alpha: 0.12) : AppTheme.warn.withValues(alpha: 0.10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(alertIcon(alert.alertType), color: color),
            const SizedBox(width: 8),
            Expanded(
              child: Text('${alert.plateCode} • ${alert.alertType}',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
            if (onDelete != null)
              IconButton(
                tooltip: 'Sil',
                visualDensity: VisualDensity.compact,
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline),
              ),
          ]),
          const SizedBox(height: 6),
          Row(children: [
            Icon(answered ? Icons.check_circle : Icons.hourglass_top, color: color, size: 20),
            const SizedBox(width: 6),
            Expanded(
              child: Text(alert.status,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 16)),
            ),
            Text(Ui.time.format(alert.createdAt), style: const TextStyle(color: Colors.grey)),
          ]),
          if (answered && alert.ownerReply.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Sürücü: "${alert.ownerReply}"', style: const TextStyle(fontStyle: FontStyle.italic)),
          ],
          if (!answered)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text('Sürücüye bildirim gitti, yanıt bekleniyor...',
                  style: TextStyle(color: Colors.grey)),
            ),
        ]),
      ),
    );
  }
}
