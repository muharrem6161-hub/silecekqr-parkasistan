import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/database_service.dart';
import '../core/db_listener.dart';
import '../core/ui_helpers.dart';
import '../models/maintenance_record.dart';
import '../models/vehicle.dart';
import 'health_score.dart';
import 'maintenance_form_screen.dart';
import 'maintenance_reminders.dart';
import 'vehicle_selector.dart';

/// EKRAN 5 — Periyodik Bakım & Masraf Takip (1. Öğrenci).
/// Bakım ekle/düzenle/tamamla/sil, kategoriye göre filtrele, toplam masraf ve
/// matematiksel Araç Bakım Sağlık Skoru.
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key});

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> with DbListener {
  Vehicle? _vehicle;
  List<MaintenanceRecord> _records = [];
  HealthScoreResult? _health;
  double _totalCost = 0;
  String? _filter; // null = Tümü
  bool _loading = true;

  @override
  Future<void> reload() async {
    final db = DatabaseService.instance;
    final id = AppState.instance.selectedVehicleId.value;
    final v = id == null ? null : await db.getVehicle(id);
    if (v == null) {
      if (mounted) {
        setState(() {
          _vehicle = null;
          _loading = false;
        });
      }
      return;
    }
    // Skor her zaman tüm kayıtlardan; liste ve toplam ise filtreye göre.
    final all = await db.getMaintenance(vehicleId: v.id);
    final filtered = _filter == null ? all : await db.getMaintenance(vehicleId: v.id, category: _filter);
    final total = await db.getTotalMaintenanceCost(vehicleId: v.id, category: _filter);
    if (!mounted) return;
    setState(() {
      _vehicle = v;
      _records = filtered;
      _health = HealthScore.calculate(all, v.currentKm);
      _totalCost = total;
      _loading = false;
    });
  }

  Future<void> _open([MaintenanceRecord? r]) async {
    final v = _vehicle;
    if (v == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => MaintenanceFormScreen(vehicle: v, record: r)),
    );
  }

  Future<void> _toggleCompleted(MaintenanceRecord r, bool done) async {
    final updated = r.copyWith(isCompleted: done);
    await DatabaseService.instance.updateMaintenance(updated);
    await MaintenanceReminders.schedule(_vehicle!, updated);
    if (mounted) {
      Ui.ok(context, done ? '"${r.title}" tamamlandı olarak işaretlendi.' : '"${r.title}" yeniden açıldı.');
    }
  }

  Future<void> _delete(MaintenanceRecord r) async {
    if (!await Ui.confirmDelete(context, '"${r.title}" kaydı')) return;
    await DatabaseService.instance.deleteMaintenance(r.id!);
    await MaintenanceReminders.cancel(r.id!);
    if (mounted) Ui.ok(context, 'Bakım kaydı silindi.');
  }

  Future<void> _checkReminders() async {
    final v = _vehicle;
    if (v == null) return;
    final all = await DatabaseService.instance.getMaintenance(vehicleId: v.id);
    final n = await MaintenanceReminders.notifyDue(v, all);
    if (!mounted) return;
    if (n == 0) {
      Ui.info(context, '7 gün / 500 km içinde yaklaşan veya geciken bakım yok.');
    } else {
      Ui.ok(context, '$n bakım hatırlatma bildirimi gönderildi.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bakım & Masraf'),
        actions: [
          IconButton(
            tooltip: 'Bakım hatırlatmalarını kontrol et',
            onPressed: _vehicle == null ? null : _checkReminders,
            icon: const Icon(Icons.notifications_active),
          ),
        ],
      ),
      floatingActionButton: _vehicle == null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'fab_maintenance',
              onPressed: () => _open(),
              icon: const Icon(Icons.add),
              label: const Text('Bakım Ekle'),
            ),
      body: Column(children: [
        const VehicleSelector(),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _vehicle == null
                  ? Ui.emptyState(Icons.build_outlined, 'Araç seçilmedi',
                      'Bakım takibi için Ana Pano\'dan bir araç ekleyin.')
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: [
                        _scoreCard(),
                        _filterChips(),
                        if (_records.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(
                              _filter == null
                                  ? 'Bu araç için bakım kaydı yok.'
                                  : '"$_filter" kategorisinde kayıt yok.',
                              textAlign: TextAlign.center,
                              style: const TextStyle(color: Colors.grey),
                            ),
                          ),
                        for (final r in _records) _recordTile(r),
                      ],
                    ),
        ),
      ]),
    );
  }

  Widget _scoreCard() {
    final h = _health!;
    final color = AppTheme.scoreColor(h.score);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(children: [
          Row(children: [
            SizedBox(
              width: 84,
              height: 84,
              child: Stack(alignment: Alignment.center, children: [
                SizedBox(
                  width: 84,
                  height: 84,
                  child: CircularProgressIndicator(
                    value: h.score / 100,
                    strokeWidth: 8,
                    color: color,
                    backgroundColor: color.withValues(alpha: 0.15),
                  ),
                ),
                Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('${h.score}',
                      style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: color)),
                  const Text('/100', style: TextStyle(fontSize: 11)),
                ]),
              ]),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Araç Bakım Sağlık Skoru', style: TextStyle(color: Colors.grey)),
                Text(h.label,
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: color)),
                const SizedBox(height: 4),
                Text(
                  _filter == null ? 'Toplam bakım harcaması' : '$_filter harcaması',
                  style: const TextStyle(color: Colors.grey),
                ),
                Text(Ui.tl(_totalCost),
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              ]),
            ),
          ]),
          if (h.risks.isNotEmpty) ...[
            const Divider(height: 24),
            for (final r in h.risks.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(children: [
                  Icon(r.isOverdue ? Icons.error : Icons.schedule,
                      size: 16, color: r.isOverdue ? AppTheme.danger : AppTheme.warn),
                  const SizedBox(width: 6),
                  Expanded(child: Text('${r.record.title}: ${r.reason}')),
                  Text('-${(r.risk * HealthScore.penaltyPerRisk).round()} puan',
                      style: const TextStyle(color: Colors.grey, fontSize: 12)),
                ]),
              ),
          ],
        ]),
      ),
    );
  }

  Widget _filterChips() => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(children: [
          for (final c in <String?>[null, ...MaintenanceRecord.categories])
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: ChoiceChip(
                label: Text(c ?? 'Tümü'),
                selected: _filter == c,
                onSelected: (_) {
                  setState(() => _filter = c);
                  reload();
                },
              ),
            ),
        ]),
      );

  Widget _recordTile(MaintenanceRecord r) {
    final risk = HealthScore.analyze(r, _vehicle!.currentKm, DateTime.now());
    final Color c = r.isCompleted
        ? Colors.grey
        : risk.isOverdue
            ? AppTheme.danger
            : risk.needsReminder
                ? AppTheme.warn
                : AppTheme.ok;
    return Card(
      child: ListTile(
        onTap: () => _open(r),
        leading: Checkbox(
          value: r.isCompleted,
          onChanged: (v) => _toggleCompleted(r, v ?? false),
        ),
        title: Text(
          r.title,
          style: TextStyle(decoration: r.isCompleted ? TextDecoration.lineThrough : null),
        ),
        subtitle: Text(
          '${r.category} • ${Ui.date.format(r.dueDate)}'
          '${r.targetKm == null ? '' : ' • ${Ui.km(r.targetKm!)} km'}\n'
          '${r.isCompleted ? 'Tamamlandı' : risk.reason} • ${Ui.tl(r.cost)}',
          style: TextStyle(color: c),
        ),
        isThreeLine: true,
        trailing: IconButton(
          tooltip: 'Sil',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _delete(r),
        ),
      ),
    );
  }
}
