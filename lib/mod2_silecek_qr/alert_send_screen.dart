import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/database_service.dart';
import '../core/notification_service.dart';
import '../core/ui_helpers.dart';
import '../models/qr_alert.dart';
import '../models/vehicle.dart';
import 'alert_card.dart';

/// QR okutulduktan sonra açılan uyarı gönderme ekranı (2. Öğrenci).
///
/// Gizlilik: Sürücünün telefon numarası hiçbir zaman gösterilmez; yalnızca
/// plaka ve sürücünün kendi yazdığı durum notu görünür.
class AlertSendScreen extends StatefulWidget {
  final Vehicle vehicle;
  const AlertSendScreen({super.key, required this.vehicle});

  @override
  State<AlertSendScreen> createState() => _AlertSendScreenState();
}

class _AlertSendScreenState extends State<AlertSendScreen> {
  final _note = TextEditingController();
  QrAlert? _sent; // Gönderilen uyarının güncel hali (canlı takip)
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.changes.addListener(_refreshSent);
  }

  @override
  void dispose() {
    DatabaseService.instance.changes.removeListener(_refreshSent);
    _note.dispose();
    super.dispose();
  }

  /// Sürücü yanıt verdiğinde gönderilen uyarıyı yeniden okur; kart yeşile döner.
  Future<void> _refreshSent() async {
    final id = _sent?.id;
    if (id == null) return;
    final fresh = await DatabaseService.instance.getAlert(id);
    if (!mounted) return;
    if (fresh == null) {
      setState(() => _sent = null);
      return;
    }
    final becameAnswered = !(_sent!.isAnswered) && fresh.isAnswered;
    setState(() => _sent = fresh);
    if (becameAnswered) {
      Ui.ok(context, 'Sürücü yanıt verdi: ${fresh.status}');
      unawaited(NotificationService.instance.vibrateLight());
    }
  }

  Future<void> _send(String type) async {
    if (_sending) return;
    if (_note.text.trim().length > 100) {
      Ui.error(context, 'Not en fazla 100 karakter olabilir.');
      return;
    }
    setState(() => _sending = true);
    final v = widget.vehicle;
    final alert = QrAlert(
      vehicleId: v.id!,
      plateCode: v.plateCode,
      alertType: type,
      senderNote: _note.text.trim(),
      createdAt: DateTime.now(),
    );
    final id = await DatabaseService.instance.insertAlert(alert);
    // Araç sahibine sesli bildirim + titreşim. Arayüzü bekletmemek için
    // sonucu beklenmez (unawaited); kart hemen "Bekliyor" olarak görünür.
    unawaited(NotificationService.instance.showQrAlert(
      alertId: id,
      plate: v.plateCode,
      alertType: type,
      senderNote: alert.senderNote,
    ));
    if (!mounted) return;
    setState(() {
      _sent = QrAlert(
        id: id,
        vehicleId: alert.vehicleId,
        plateCode: alert.plateCode,
        alertType: alert.alertType,
        senderNote: alert.senderNote,
        createdAt: alert.createdAt,
      );
      _sending = false;
    });
    Ui.ok(context, 'Uyarı gönderildi. Sürücüye numaranız paylaşılmadan bildirim gitti.');
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.vehicle;
    return Scaffold(
      appBar: AppBar(title: Text('${v.plateCode} sürücüsüne haber ver')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(v.plateCode,
                    style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, letterSpacing: 2)),
                const SizedBox(height: 8),
                Row(children: [
                  const Icon(Icons.chat_bubble, color: AppTheme.brand),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text('Sürücünün notu: "${v.ownerStatusNote}"',
                        style: const TextStyle(fontSize: 16)),
                  ),
                ]),
                const SizedBox(height: 8),
                const Row(children: [
                  Icon(Icons.phone_locked, color: AppTheme.ok),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text('Telefon numarası gizli — iletişim yalnızca uygulama üzerinden.',
                        style: TextStyle(color: AppTheme.ok)),
                  ),
                ]),
              ]),
            ),
          ),
          const SizedBox(height: 16),
          if (_sent != null) ...[
            const Text('Gönderdiğiniz uyarı', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            SenderStatusCard(alert: _sent!),
            if (!_sent!.isAnswered) ...[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  // Tek cihazlı sınıf demosu: araç sahibi rolüne geçip yanıt ver.
                  AppState.instance.selectedVehicleId.value = v.id;
                  AppState.instance.tabIndex.value = 2;
                  Navigator.pop(context);
                },
                icon: const Icon(Icons.swap_horiz),
                label: const Text('Demo: Araç sahibi olarak yanıtla'),
              ),
            ],
            const Divider(height: 32),
          ],
          TextField(
            controller: _note,
            maxLength: 100,
            decoration: const InputDecoration(
              labelText: 'Not ekle (isteğe bağlı)',
              hintText: 'Örn: Beyaz Fiat\'ın önündeyim, çıkmam gerekiyor',
              prefixIcon: Icon(Icons.edit_note),
            ),
          ),
          const SizedBox(height: 8),
          const Text('Ne oldu?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          for (final type in QrAlert.alertTypes)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                height: 56,
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor:
                        type == QrAlert.typeEmergency ? AppTheme.danger : Theme.of(context).colorScheme.primary,
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: _sending ? null : () => _send(type),
                  icon: Icon(alertIcon(type)),
                  label: Text(type, style: const TextStyle(fontSize: 16)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
