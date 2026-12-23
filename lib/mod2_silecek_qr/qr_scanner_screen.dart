import 'package:material_ui/material_ui.dart';

import '../core/database_service.dart';
import '../core/db_listener.dart';
import '../core/ui_helpers.dart';
import '../models/qr_alert.dart';
import '../models/vehicle.dart';
import 'alert_card.dart';
import 'alert_send_screen.dart';
import 'camera_scan_page.dart';

/// EKRAN 3 — Kamera QR Tarayıcı & Bildirim Gönderme (2. Öğrenci).
/// Kamerayla cam etiketi okutulur (veya demo için listeden seçilir), ardından
/// uyarı gönderme ekranı açılır. Altta gönderilen uyarıların canlı durumu görünür.
class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> with DbListener {
  List<QrAlert> _sent = [];

  @override
  Future<void> reload() async {
    final list = await DatabaseService.instance.getAlerts();
    if (mounted) setState(() => _sent = list);
  }

  /// Okunan QR metnini doğrular ve araca ait uyarı ekranını açar.
  Future<void> _handleToken(String raw) async {
    final token = raw.trim().toUpperCase();
    if (!token.startsWith('SQR-')) {
      Ui.error(context, 'Bu bir SilecekQR cam etiketi değil.');
      return;
    }
    final v = await DatabaseService.instance.getVehicleByToken(token);
    if (!mounted) return;
    if (v == null) {
      Ui.error(context, '$token etiketi kayıtlı bir araca ait değil.');
      return;
    }
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AlertSendScreen(vehicle: v)),
    );
  }

  Future<void> _scanWithCamera() async {
    final value = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => const CameraScanPage()),
    );
    if (value != null && mounted) await _handleToken(value);
  }

  /// Sınıf demosu için: kamera kullanmadan listeden araç seçerek QR okutmayı simüle eder.
  Future<void> _simulate() async {
    final vehicles = await DatabaseService.instance.getVehicles();
    if (!mounted) return;
    if (vehicles.isEmpty) {
      Ui.error(context, 'Önce Ana Pano\'dan bir araç ekleyin.');
      return;
    }
    final picked = await showModalBottomSheet<Vehicle>(
      context: context,
      builder: (ctx) => SafeArea(
        child: ListView(shrinkWrap: true, children: [
          const ListTile(title: Text('Demo: Okutulacak etiketi seçin', style: TextStyle(fontWeight: FontWeight.bold))),
          for (final v in vehicles)
            ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: Text(v.plateCode),
              subtitle: Text(v.qrToken),
              onTap: () => Navigator.pop(ctx, v),
            ),
        ]),
      ),
    );
    if (picked != null && mounted) await _handleToken(picked.qrToken);
  }

  /// Etiket okunamazsa (yırtık, kirli) altındaki kodu elle girme.
  Future<void> _manualEntry() async {
    final ctrl = TextEditingController(text: 'SQR-');
    final formKey = GlobalKey<FormState>();
    final token = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Etiket kodunu girin'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(hintText: 'SQR-25ATU2026'),
            validator: (s) =>
                (s == null || s.trim().length < 6) ? 'Etiketin altındaki kodu girin' : null,
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) Navigator.pop(ctx, ctrl.text);
            },
            child: const Text('Devam'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (token != null && mounted) await _handleToken(token);
  }

  Future<void> _delete(QrAlert a) async {
    if (!await Ui.confirmDelete(context, 'Gönderilen uyarı')) return;
    await DatabaseService.instance.deleteAlert(a.id!);
    if (mounted) Ui.ok(context, 'Uyarı silindi.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('QR Tarayıcı')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Yolunuzu kapatan, farı açık kalan veya çekici riski olan bir aracın '
            'camındaki SilecekQR etiketini okutun; sürücüye numarasını bilmeden haber verin.',
            style: TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 64,
            child: FilledButton.icon(
              onPressed: _scanWithCamera,
              icon: const Icon(Icons.qr_code_scanner, size: 32),
              label: const Text('Kamerayla QR Okut', style: TextStyle(fontSize: 18)),
            ),
          ),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _simulate,
                icon: const Icon(Icons.slideshow),
                label: const Text('Demo: Listeden Seç'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _manualEntry,
                icon: const Icon(Icons.keyboard),
                label: const Text('Kodu Elle Gir'),
              ),
            ),
          ]),
          const Divider(height: 32),
          Text('Gönderilen Uyarılar (${_sent.length})',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('Sürücü yanıt verdiğinde kart anında yeşile döner.',
              style: TextStyle(color: Colors.grey)),
          const SizedBox(height: 8),
          if (_sent.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Henüz uyarı göndermediniz.',
                  textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
            ),
          for (final a in _sent) SenderStatusCard(alert: a, onDelete: () => _delete(a)),
        ],
      ),
    );
  }
}
