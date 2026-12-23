import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/database_service.dart';
import '../core/db_listener.dart';
import '../core/notification_service.dart';
import '../core/ui_helpers.dart';
import '../mod1_arac_bakim/vehicle_selector.dart';
import '../models/qr_alert.dart';
import '../models/vehicle.dart';
import 'alert_card.dart';
import 'alert_replies.dart';

/// EKRAN 2 — SilecekQR Etiket & Uyarı Merkezi (2. Öğrenci).
/// Üstte seçili aracın yazdırılabilir cam etiketi, altta o araca gelen uyarılar.
/// Araç sahibi tek tuşla yanıt verir (Update) ve eski uyarıları siler (Delete).
class QrLabelAlertCenterScreen extends StatefulWidget {
  const QrLabelAlertCenterScreen({super.key});

  @override
  State<QrLabelAlertCenterScreen> createState() => _QrLabelAlertCenterScreenState();
}

class _QrLabelAlertCenterScreenState extends State<QrLabelAlertCenterScreen> with DbListener {
  Vehicle? _vehicle;
  List<QrAlert> _alerts = [];
  bool _loading = true;

  @override
  Future<void> reload() async {
    final db = DatabaseService.instance;
    final id = AppState.instance.selectedVehicleId.value;
    final v = id == null ? null : await db.getVehicle(id);
    final alerts = v == null ? <QrAlert>[] : await db.getAlerts(vehicleId: v.id);
    if (!mounted) return;
    setState(() {
      _vehicle = v;
      _alerts = alerts;
      _loading = false;
    });
  }

  Future<void> _reply(QrAlert a, String status) async {
    final updated = a.copyWith(
      status: status,
      ownerReply: AlertReplies.messageFor(status, a.alertType),
    );
    await DatabaseService.instance.updateAlert(updated);
    if (mounted) Ui.ok(context, 'Yanıt gönderildi: $status');
    // Uyarıyı gönderen tarafa yanıt bildirimi (tek cihaz demosunda aynı telefona düşer).
    unawaited(NotificationService.instance.showOwnerReply(
      alertId: a.id!,
      plate: a.plateCode,
      reply: '${updated.status}: ${updated.ownerReply}',
    ));
  }

  Future<void> _delete(QrAlert a) async {
    if (!await Ui.confirmDelete(context, '"${a.alertType}" uyarısı')) return;
    await DatabaseService.instance.deleteAlert(a.id!);
    if (mounted) Ui.ok(context, 'Uyarı silindi.');
  }

  Future<void> _clearResolved() async {
    if (!await Ui.confirmDelete(context, 'Çözülmüş tüm uyarılar')) return;
    final n = await DatabaseService.instance.deleteResolvedAlerts();
    if (mounted) Ui.ok(context, '$n çözülmüş uyarı temizlendi.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('SilecekQR Etiket & Uyarılar'),
        actions: [
          IconButton(
            tooltip: 'Çözülenleri temizle',
            onPressed: _alerts.any((a) => a.status == QrAlert.statusResolved) ? _clearResolved : null,
            icon: const Icon(Icons.cleaning_services),
          ),
        ],
      ),
      body: Column(children: [
        const VehicleSelector(),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _vehicle == null
                  ? Ui.emptyState(Icons.qr_code_2, 'Araç seçilmedi',
                      'Cam etiketi üretmek için Ana Pano\'dan bir araç ekleyin.')
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 24),
                      children: [
                        _label(_vehicle!),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                          child: Text('Gelen Uyarılar (${_alerts.length})',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        if (_alerts.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(24),
                            child: Text(
                              'Henüz uyarı yok. Biri cam etiketinizi okuttuğunda burada görünür '
                              've telefonunuz titreyerek bildirim alırsınız.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        for (final a in _alerts) _ownerAlertCard(a),
                      ],
                    ),
        ),
      ]),
    );
  }

  /// Cama yapıştırılacak, yazdırılabilir QR etiketi.
  Widget _label(Vehicle v) => Card(
        elevation: 3,
        child: Container(
          decoration: BoxDecoration(
            border: Border.all(color: AppTheme.brand, width: 3),
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            const Text('🚗 ARACIMLA İLGİLİ BİR SORUN MU VAR?',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16, color: AppTheme.brand)),
            const SizedBox(height: 4),
            const Text('Kamerayla okutun, numaramı görmeden bana anında haber verin.',
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            Container(
              color: Colors.white,
              padding: const EdgeInsets.all(8),
              child: QrImageView(
                data: v.qrToken,
                version: QrVersions.auto,
                size: 200,
                backgroundColor: Colors.white,
                errorCorrectionLevel: QrErrorCorrectLevel.H,
              ),
            ),
            const SizedBox(height: 8),
            Text(v.plateCode, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 2)),
            Text(v.qrToken, style: const TextStyle(color: Colors.grey, fontFamily: 'monospace')),
            const SizedBox(height: 8),
            const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(Icons.lock, size: 16, color: AppTheme.ok),
              SizedBox(width: 4),
              Flexible(
                child: Text('Telefon numarası paylaşılmaz',
                    textAlign: TextAlign.center, style: TextStyle(color: AppTheme.ok)),
              ),
            ]),
          ]),
        ),
      );

  /// Araç sahibinin gördüğü uyarı kartı: tek tuşla yanıt ve silme.
  Widget _ownerAlertCard(QrAlert a) {
    final color = alertStatusColor(a.status);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            CircleAvatar(
              backgroundColor: color.withValues(alpha: 0.15),
              child: Icon(alertIcon(a.alertType), color: color),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(a.alertType, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                Text(Ui.dateTime.format(a.createdAt), style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.08),
                    border: Border.all(color: color),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(a.status, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ]),
          if (a.senderNote.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('Gönderenin notu: "${a.senderNote}"'),
          ],
          if (a.isAnswered && a.ownerReply.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text('Yanıtınız: "${a.ownerReply}"', style: const TextStyle(fontStyle: FontStyle.italic)),
          ],
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: Wrap(spacing: 6, runSpacing: 6, children: [
                if (a.status != QrAlert.statusResolved)
                  for (final s in AlertReplies.statuses)
                    if (s != a.status)
                      s == QrAlert.statusResolved
                          ? OutlinedButton(
                              onPressed: () => _reply(a, s), child: const Text('Çözüldü'))
                          : FilledButton(
                              style: FilledButton.styleFrom(backgroundColor: AppTheme.ok),
                              onPressed: () => _reply(a, s),
                              child: Text(AlertReplies.buttonLabel(s)),
                            ),
              ]),
            ),
            IconButton(
              tooltip: 'Sil',
              onPressed: () => _delete(a),
              icon: const Icon(Icons.delete_outline),
            ),
          ]),
        ]),
      ),
    );
  }
}
