import 'dart:async';
import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/app_theme.dart';
import '../core/database_service.dart';
import '../core/db_listener.dart';
import '../core/ui_helpers.dart';
import '../mod1_arac_bakim/vehicle_selector.dart';
import '../models/parking_session.dart';
import '../models/vehicle.dart';
import 'haversine.dart';
import 'location_helper.dart';
import 'park_form_screen.dart';
import 'parking_alarms.dart';
import 'tariff_calculator.dart';

/// EKRAN 4 — GPS ParkAsistan & Otopark Sayacı (3. Öğrenci).
/// Aktif park kaydı, Haversine mesafe radarı, Google Maps yürüyüş rotası,
/// canlı tarife geri sayımı ve park geçmişi (tam CRUD).
class ParkAssistantScreen extends StatefulWidget {
  const ParkAssistantScreen({super.key});

  @override
  State<ParkAssistantScreen> createState() => _ParkAssistantScreenState();
}

class _ParkAssistantScreenState extends State<ParkAssistantScreen> with DbListener {
  Vehicle? _vehicle;
  ParkingSession? _active;
  List<ParkingSession> _history = [];
  bool _loading = true;

  Timer? _ticker; // Her saniye sayacı günceller
  StreamSubscription<Position>? _gpsSub; // Canlı konum
  Position? _me;
  String? _gpsError;
  final Set<int> _warned = {}; // 15 dk uyarısı gösterilen park kayıtları

  @override
  Future<void> reload() async {
    final db = DatabaseService.instance;
    final id = AppState.instance.selectedVehicleId.value;
    final v = id == null ? null : await db.getVehicle(id);
    final sessions = v == null ? <ParkingSession>[] : await db.getParkingSessions(vehicleId: v.id);
    if (!mounted) return;
    final active = sessions.where((s) => s.isActive).firstOrNull;
    setState(() {
      _vehicle = v;
      _active = active;
      _history = sessions.where((s) => !s.isActive).toList();
      _loading = false;
    });
    _syncLiveUpdates();
  }

  /// Aktif park varsa saniyelik sayaç ve GPS akışını başlatır, yoksa durdurur.
  void _syncLiveUpdates() {
    if (_active == null) {
      _ticker?.cancel();
      _ticker = null;
      _gpsSub?.cancel();
      _gpsSub = null;
      return;
    }
    _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    if (_gpsSub == null) _startGps();
  }

  Future<void> _startGps() async {
    try {
      await LocationHelper.ensurePermission();
      _gpsSub = LocationHelper.positionStream().listen(
        (pos) {
          if (!mounted) return;
          setState(() {
            _me = pos;
            _gpsError = null;
          });
        },
        onError: (Object e) {
          if (mounted) setState(() => _gpsError = 'Canlı konum alınamıyor: $e');
        },
      );
    } catch (e) {
      if (mounted) setState(() => _gpsError = e is LocationException ? e.message : '$e');
    }
  }

  void _tick() {
    final s = _active;
    final v = _vehicle;
    if (!mounted || s == null || v == null) return;
    final st = TariffCalculator.status(
      parkedAt: s.parkedAt,
      tariffMinutes: s.tariffDurationMinutes,
      hourlyFee: s.hourlyFee,
    );
    // Uygulama açıkken 15 dk eşiği geçilince uyarıyı hemen göster.
    if (st.isWarning && !_warned.contains(s.id)) {
      _warned.add(s.id!);
      ParkingAlarms.showNow(s, v.plateCode);
    }
    setState(() {});
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _gpsSub?.cancel();
    super.dispose();
  }

  Future<void> _openForm([ParkingSession? s]) async {
    final v = _vehicle;
    if (v == null) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ParkFormScreen(vehicle: v, session: s)),
    );
  }

  Future<void> _endParking() async {
    final s = _active;
    if (s == null) return;
    final st = TariffCalculator.status(
        parkedAt: s.parkedAt, tariffMinutes: s.tariffDurationMinutes, hourlyFee: s.hourlyFee);
    await DatabaseService.instance.updateParking(s.copyWith(endedAt: DateTime.now()));
    await ParkingAlarms.cancel(s.id!);
    if (mounted) {
      Ui.ok(context, 'Park sonlandırıldı. Toplam ücret: ${Ui.tl(st.currentFee)}');
    }
  }

  Future<void> _delete(ParkingSession s) async {
    if (!await Ui.confirmDelete(context, '${Ui.dateTime.format(s.parkedAt)} tarihli park kaydı')) return;
    await DatabaseService.instance.deleteParking(s.id!);
    await ParkingAlarms.cancel(s.id!);
    await LocationHelper.deletePhoto(s.photoPath);
    if (mounted) Ui.ok(context, 'Park kaydı silindi.');
  }

  /// Sınıfta 1 saat beklememek için: 5 saniye sonra tarife bildirimi tetikler.
  void _demoWarning() {
    final s = _active;
    final v = _vehicle;
    if (s == null || v == null) return;
    Ui.info(context, '5 saniye içinde tarife uyarı bildirimi gelecek...');
    Timer(const Duration(seconds: 5), () => ParkingAlarms.showNow(s, v.plateCode));
  }

  Future<void> _route() async {
    final s = _active;
    if (s == null) return;
    final ok = await LocationHelper.openWalkingRoute(s.latitude, s.longitude);
    if (!ok && mounted) Ui.error(context, 'Harita uygulaması açılamadı.');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ParkAsistan'),
        actions: [
          if (_active != null)
            IconButton(
              tooltip: 'Park kaydını düzenle',
              onPressed: () => _openForm(_active),
              icon: const Icon(Icons.edit),
            ),
        ],
      ),
      floatingActionButton: _vehicle == null || _active != null
          ? null
          : FloatingActionButton.extended(
              heroTag: 'fab_park',
              onPressed: () => _openForm(),
              icon: const Icon(Icons.add_location_alt),
              label: const Text('Buraya Park Ettim'),
            ),
      body: Column(children: [
        const VehicleSelector(),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _vehicle == null
                  ? Ui.emptyState(Icons.local_parking, 'Araç seçilmedi',
                      'Park kaydı için Ana Pano\'dan bir araç ekleyin.')
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 96),
                      children: [
                        if (_active == null)
                          Padding(
                            padding: const EdgeInsets.all(8),
                            child: Ui.emptyState(
                              Icons.local_parking,
                              'Aktif park yok',
                              'Aracınızı park edince GPS konumunu ve kat/direk fotoğrafını kaydedin; '
                                  'dönüşte mesafe radarı sizi araca götürsün.',
                            ),
                          )
                        else ...[
                          _radarCard(_active!),
                          _tariffCard(_active!),
                        ],
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                          child: Text('Park Geçmişi (${_history.length})',
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                        ),
                        if (_history.isEmpty)
                          const Padding(
                            padding: EdgeInsets.all(16),
                            child: Text('Sonlandırılmış park kaydı yok.',
                                textAlign: TextAlign.center, style: TextStyle(color: Colors.grey)),
                          ),
                        for (final s in _history) _historyTile(s),
                      ],
                    ),
        ),
      ]),
    );
  }

  Widget _radarCard(ParkingSession s) {
    final me = _me;
    final dist = me == null
        ? null
        : Haversine.distanceMeters(me.latitude, me.longitude, s.latitude, s.longitude);
    final hasPhoto = s.photoPath != null && File(s.photoPath!).existsSync();
    return Card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (hasPhoto)
          GestureDetector(
            onTap: () => _showPhoto(s.photoPath!),
            child: Image.file(File(s.photoPath!), height: 160, fit: BoxFit.cover),
          ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              const Icon(Icons.local_parking, color: AppTheme.brand, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(s.floorOrPillarNote,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              ),
            ]),
            Text('Park: ${Ui.dateTime.format(s.parkedAt)}', style: const TextStyle(color: Colors.grey)),
            const Divider(height: 24),
            Row(children: [
              const Icon(Icons.radar, color: AppTheme.brand),
              const SizedBox(width: 8),
              Expanded(
                child: dist == null
                    ? Text(_gpsError ?? 'Canlı konumunuz bekleniyor...',
                        style: TextStyle(color: _gpsError == null ? Colors.grey : AppTheme.danger))
                    : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Aracınıza ${Haversine.format(dist)} uzaklıktasınız',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
                        Text('≈ ${Haversine.walkingMinutes(dist)} dk yürüme • GPS ±${me!.accuracy.round()} m',
                            style: const TextStyle(color: Colors.grey)),
                      ]),
              ),
            ]),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _route,
              icon: const Icon(Icons.directions_walk),
              label: const Text('Google Maps ile Yürüyüş Rotası'),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _tariffCard(ParkingSession s) {
    final st = TariffCalculator.status(
      parkedAt: s.parkedAt,
      tariffMinutes: s.tariffDurationMinutes,
      hourlyFee: s.hourlyFee,
    );
    final color = st.isOver
        ? AppTheme.danger
        : st.isWarning
            ? AppTheme.warn
            : AppTheme.ok;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.timer, color: color),
            const SizedBox(width: 8),
            Text(
              st.isOver ? 'Tarife aşıldı!' : 'Tarifenin bitmesine',
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            Text('${s.tariffDurationMinutes} dk tarife', style: const TextStyle(color: Colors.grey)),
          ]),
          const SizedBox(height: 4),
          Text(
            TariffCalculator.formatDuration(st.remaining),
            style: TextStyle(
              fontSize: 44,
              fontWeight: FontWeight.bold,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          LinearProgressIndicator(
            value: st.progress,
            minHeight: 8,
            color: color,
            backgroundColor: color.withValues(alpha: 0.15),
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 10),
          Text('Geçen süre: ${TariffCalculator.formatDuration(st.elapsed)}'),
          Text('Güncel ücret: ${Ui.tl(st.currentFee)}  (${Ui.tl(s.hourlyFee)}/saat)',
              style: const TextStyle(fontWeight: FontWeight.w600)),
          if (st.isOver)
            Text('Aşım: ${TariffCalculator.formatDuration(st.overtime)} • Ek ücret: ${Ui.tl(st.extraFee)}',
                style: const TextStyle(color: AppTheme.danger, fontWeight: FontWeight.w600)),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _demoWarning,
            icon: const Icon(Icons.notifications_active),
            label: const Text('Demo: 5 Saniyede Tarife Bildirimi Tetikle'),
          ),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(backgroundColor: AppTheme.ok),
                onPressed: _endParking,
                icon: const Icon(Icons.flag),
                label: const Text('Parkı Sonlandır'),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(foregroundColor: AppTheme.danger),
              onPressed: () => _delete(s),
              icon: const Icon(Icons.delete),
              label: const Text('Sil'),
            ),
          ]),
        ]),
      ),
    );
  }

  Widget _historyTile(ParkingSession s) {
    final end = s.endedAt!;
    final minutes = end.difference(s.parkedAt).inMinutes;
    final fee = TariffCalculator.feeFor(minutes, s.hourlyFee);
    final hasPhoto = s.photoPath != null && File(s.photoPath!).existsSync();
    return Card(
      child: ListTile(
        leading: hasPhoto
            ? GestureDetector(
                onTap: () => _showPhoto(s.photoPath!),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.file(File(s.photoPath!), width: 48, height: 48, fit: BoxFit.cover),
                ),
              )
            : const CircleAvatar(child: Icon(Icons.local_parking)),
        title: Text(s.floorOrPillarNote),
        subtitle: Text('${Ui.dateTime.format(s.parkedAt)} → ${Ui.time.format(end)}\n'
            '$minutes dk • ${Ui.tl(fee)}'),
        isThreeLine: true,
        trailing: IconButton(
          tooltip: 'Sil',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _delete(s),
        ),
      ),
    );
  }

  void _showPhoto(String path) => showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          child: InteractiveViewer(child: Image.file(File(path))),
        ),
      );
}
