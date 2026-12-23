import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/database_service.dart';
import '../core/db_listener.dart';
import '../core/ui_helpers.dart';
import '../models/parking_session.dart';
import '../models/vehicle.dart';
import 'health_score.dart';
import 'vehicle_form_screen.dart';

/// EKRAN 1 — Ana Pano & Araç Seçici (1. Öğrenci).
/// Araçlarım listesi (Read), ekle (Create), KM/not güncelle (Update), sil (Delete).
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _VehicleSummary {
  final Vehicle vehicle;
  final HealthScoreResult health;
  final ParkingSession? activePark;
  const _VehicleSummary(this.vehicle, this.health, this.activePark);
}

class _DashboardScreenState extends State<DashboardScreen> with DbListener {
  List<_VehicleSummary> _items = [];
  int _waitingAlerts = 0;
  bool _loading = true;

  @override
  Future<void> reload() async {
    final db = DatabaseService.instance;
    final vehicles = await db.getVehicles();
    final items = <_VehicleSummary>[];
    for (final v in vehicles) {
      final records = await db.getMaintenance(vehicleId: v.id);
      items.add(_VehicleSummary(
        v,
        HealthScore.calculate(records, v.currentKm),
        await db.getActiveParking(v.id!),
      ));
    }
    final waiting = await db.countWaitingAlerts();
    if (!mounted) return;
    setState(() {
      _items = items;
      _waitingAlerts = waiting;
      _loading = false;
    });
  }

  Future<void> _openForm([Vehicle? v]) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => VehicleFormScreen(vehicle: v)),
    );
  }

  Future<void> _delete(Vehicle v) async {
    final ok = await Ui.confirmDelete(
      context,
      '${v.plateCode} aracı ve ona bağlı tüm bakım, uyarı ve park kayıtları',
    );
    if (!ok) return;
    await DatabaseService.instance.deleteVehicle(v.id!);
    if (mounted) Ui.ok(context, '${v.plateCode} silindi.');
  }

  /// Hızlı KM güncelleme diyaloğu (Update).
  Future<void> _updateKm(Vehicle v) async {
    final ctrl = TextEditingController(text: v.currentKm.toString());
    final formKey = GlobalKey<FormState>();
    final newKm = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('${v.plateCode} — KM Güncelle'),
        content: Form(
          key: formKey,
          child: TextFormField(
            controller: ctrl,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(labelText: 'Güncel KM', suffixText: 'km'),
            validator: (s) {
              final n = int.tryParse(s ?? '');
              if (n == null) return 'Kilometre girin';
              if (n < v.currentKm) return 'Önceki değerden (${Ui.km(v.currentKm)}) küçük olamaz';
              if (n > 2000000) return 'Kilometre gerçekçi değil';
              return null;
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(ctx, int.parse(ctrl.text));
              }
            },
            child: const Text('Güncelle'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (newKm == null) return;
    await DatabaseService.instance.updateVehicle(v.copyWith(currentKm: newKm));
    if (mounted) Ui.ok(context, 'KM ${Ui.km(newKm)} olarak güncellendi.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('SilecekQR & ParkAsistan')),
      floatingActionButton: FloatingActionButton.extended(
        // Sekmeler IndexedStack'te birlikte yaşadığı için her FAB'ın etiketi ayrı olmalı.
        heroTag: 'fab_dashboard',
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Araç Ekle'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? Ui.emptyState(
                  Icons.directions_car_outlined,
                  'Henüz aracınız yok',
                  'Cam etiketi üretmek, bakım takibi ve park kaydı için önce bir araç ekleyin.',
                  action: FilledButton.icon(
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add),
                    label: const Text('Araç Ekle'),
                  ),
                )
              : ValueListenableBuilder<int?>(
                  valueListenable: AppState.instance.selectedVehicleId,
                  builder: (context, selected, _) => ListView(
                    padding: const EdgeInsets.only(bottom: 96, top: 8),
                    children: [
                      if (_waitingAlerts > 0) _alertBanner(),
                      const Padding(
                        padding: EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Text('Araçlarım',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                      ),
                      for (final item in _items) _vehicleCard(item, item.vehicle.id == selected),
                    ],
                  ),
                ),
    );
  }

  Widget _alertBanner() => Card(
        color: AppTheme.danger.withValues(alpha: 0.1),
        child: ListTile(
          leading: const Icon(Icons.notifications_active, color: AppTheme.danger),
          title: Text('$_waitingAlerts yanıt bekleyen cam uyarısı var'),
          subtitle: const Text('Uyarı merkezini açıp tek tuşla yanıt verin'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => AppState.instance.tabIndex.value = 2,
        ),
      );

  Widget _vehicleCard(_VehicleSummary s, bool isSelected) {
    final v = s.vehicle;
    final color = AppTheme.scoreColor(s.health.score);
    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
          width: 2,
        ),
      ),
      child: InkWell(
        onTap: () => AppState.instance.selectedVehicleId.value = v.id,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              _scoreCircle(s.health.score, color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(v.plateCode,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  Text(v.brandModel),
                  Text('${Ui.km(v.currentKm)} km • Sağlık: ${s.health.label}',
                      style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                ]),
              ),
              if (isSelected) const Icon(Icons.check_circle, color: AppTheme.ok),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.chat_bubble_outline, size: 16, color: Colors.grey),
              const SizedBox(width: 6),
              Expanded(
                child: Text('Cam notu: "${v.ownerStatusNote}"',
                    style: const TextStyle(color: Colors.grey)),
              ),
            ]),
            if (s.health.risks.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.build, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'En acil: ${s.health.risks.first.record.title} (${s.health.risks.first.reason})',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ),
              ]),
            ],
            if (s.activePark != null) ...[
              const SizedBox(height: 4),
              Row(children: [
                const Icon(Icons.local_parking, size: 16, color: AppTheme.brand),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Park halinde: ${s.activePark!.floorOrPillarNote} '
                    '(${Ui.time.format(s.activePark!.parkedAt)})',
                    style: const TextStyle(color: AppTheme.brand),
                  ),
                ),
              ]),
            ],
            const Divider(),
            Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton.icon(
                onPressed: () => _updateKm(v),
                icon: const Icon(Icons.speed),
                label: const Text('KM'),
              ),
              TextButton.icon(
                onPressed: () => _openForm(v),
                icon: const Icon(Icons.edit),
                label: const Text('Düzenle'),
              ),
              TextButton.icon(
                onPressed: () => _delete(v),
                style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
                icon: const Icon(Icons.delete),
                label: const Text('Sil'),
              ),
            ]),
          ]),
        ),
      ),
    );
  }

  Widget _scoreCircle(int score, Color color) => SizedBox(
        width: 64,
        height: 64,
        child: Stack(alignment: Alignment.center, children: [
          SizedBox(
            width: 64,
            height: 64,
            child: CircularProgressIndicator(
              value: score / 100,
              strokeWidth: 6,
              color: color,
              backgroundColor: color.withValues(alpha: 0.15),
            ),
          ),
          Text('$score',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color)),
        ]),
      );
}
