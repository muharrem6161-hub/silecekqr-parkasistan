import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/database_service.dart';
import '../core/ui_helpers.dart';
import '../models/parking_session.dart';
import '../models/vehicle.dart';
import 'location_helper.dart';
import 'parking_alarms.dart';
import 'tariff_calculator.dart';

/// GPS + fotoğraflı park kaydı oluşturma (Create) ve düzenleme (Update) formu.
class ParkFormScreen extends StatefulWidget {
  final Vehicle vehicle;
  final ParkingSession? session; // null ise yeni park
  const ParkFormScreen({super.key, required this.vehicle, this.session});

  @override
  State<ParkFormScreen> createState() => _ParkFormScreenState();
}

class _ParkFormScreenState extends State<ParkFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _note;
  late final TextEditingController _fee;
  late final TextEditingController _customMinutes;
  late int _tariffMinutes;
  double? _lat;
  double? _lng;
  double? _accuracy;
  String? _photoPath;
  bool _locating = false;
  bool _saving = false;
  String? _locationError;

  static const List<int> _presets = [30, 60, 120, 180, 240];

  bool get _isEdit => widget.session != null;

  @override
  void initState() {
    super.initState();
    final s = widget.session;
    _note = TextEditingController(text: s?.floorOrPillarNote ?? '');
    _fee = TextEditingController(text: s == null ? '40' : s.hourlyFee.toStringAsFixed(0));
    _tariffMinutes = s?.tariffDurationMinutes ?? 60;
    _customMinutes = TextEditingController(
        text: _presets.contains(_tariffMinutes) ? '' : _tariffMinutes.toString());
    _lat = s?.latitude;
    _lng = s?.longitude;
    _photoPath = s?.photoPath;
    if (!_isEdit) _getLocation();
  }

  @override
  void dispose() {
    _note.dispose();
    _fee.dispose();
    _customMinutes.dispose();
    super.dispose();
  }

  Future<void> _getLocation() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });
    try {
      final pos = await LocationHelper.currentPosition();
      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        _accuracy = pos.accuracy;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _locationError = e is LocationException ? e.message : 'Konum alınamadı: $e');
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  Future<void> _takePhoto() async {
    try {
      final path = await LocationHelper.takeParkingPhoto();
      if (path == null || !mounted) return;
      final old = _photoPath;
      setState(() => _photoPath = path);
      // Yeni kayıtta değiştirilen eski fotoğraf hemen silinir; düzenlemede ise
      // kaydedilince silinir (vazgeçilirse eski fotoğraf korunur).
      if (!_isEdit && old != null) await LocationHelper.deletePhoto(old);
      if (mounted) Ui.ok(context, 'Kat/direk fotoğrafı eklendi.');
    } catch (e) {
      if (mounted) Ui.error(context, 'Fotoğraf çekilemedi: $e');
    }
  }

  Future<void> _save() async {
    if (_lat == null || _lng == null) {
      Ui.error(context, 'Önce GPS konumunu alın.');
      return;
    }
    if (!_formKey.currentState!.validate()) {
      Ui.error(context, 'Lütfen işaretli alanları düzeltin.');
      return;
    }
    setState(() => _saving = true);
    final custom = int.tryParse(_customMinutes.text.trim());
    final minutes = custom ?? _tariffMinutes;
    final fee = double.parse(_fee.text.trim().replaceAll(',', '.'));
    final db = DatabaseService.instance;
    ParkingSession saved;
    if (_isEdit) {
      final old = widget.session!;
      saved = old.copyWith(
        floorOrPillarNote: _note.text.trim(),
        photoPath: _photoPath,
        tariffDurationMinutes: minutes,
        hourlyFee: fee,
      );
      await db.updateParking(saved);
      if (old.photoPath != null && old.photoPath != _photoPath) {
        await LocationHelper.deletePhoto(old.photoPath);
      }
    } else {
      final s = ParkingSession(
        vehicleId: widget.vehicle.id!,
        latitude: _lat!,
        longitude: _lng!,
        floorOrPillarNote: _note.text.trim(),
        photoPath: _photoPath,
        parkedAt: DateTime.now(),
        tariffDurationMinutes: minutes,
        hourlyFee: fee,
      );
      final id = await db.insertParking(s);
      saved = ParkingSession.fromMap({...s.toMap(), 'id': id});
    }
    await ParkingAlarms.schedule(saved, widget.vehicle.plateCode);
    if (!mounted) return;
    Ui.ok(context, _isEdit ? 'Park kaydı güncellendi.' : 'Park yeri kaydedildi. Sayaç başladı.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Park Kaydını Düzenle' : 'Aracımı Buraya Park Ettim')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _locationCard(),
            const SizedBox(height: 12),
            _photoCard(),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              decoration: const InputDecoration(
                labelText: 'Kat / Direk Notu',
                hintText: 'B2 Katı - C14 Direği',
                prefixIcon: Icon(Icons.local_parking),
              ),
              validator: (s) =>
                  (s == null || s.trim().isEmpty) ? 'Kat/direk notu boş bırakılamaz' : null,
            ),
            const SizedBox(height: 16),
            const Text('Ödenen Tarife Süresi', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final m in _presets)
                ChoiceChip(
                  label: Text(m < 60 ? '$m dk' : '${m ~/ 60} saat'),
                  selected: _customMinutes.text.isEmpty && _tariffMinutes == m,
                  onSelected: (_) => setState(() {
                    _tariffMinutes = m;
                    _customMinutes.clear();
                  }),
                ),
            ]),
            const SizedBox(height: 8),
            TextFormField(
              controller: _customMinutes,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'veya özel süre (dakika)',
                suffixText: 'dk',
                prefixIcon: Icon(Icons.timer),
              ),
              validator: (s) {
                if (s == null || s.trim().isEmpty) return null;
                final n = int.tryParse(s.trim());
                if (n == null || n < 1) return 'En az 1 dakika olmalı';
                if (n > 24 * 60) return 'En fazla 24 saat (1440 dk)';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _fee,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'Saatlik Ücret',
                suffixText: 'TL/saat',
                prefixIcon: Icon(Icons.payments),
              ),
              validator: (s) {
                final v = double.tryParse((s ?? '').trim().replaceAll(',', '.'));
                if (v == null) return 'Saatlik ücret girin (ücretsizse 0)';
                if (v < 0) return 'Ücret negatif olamaz';
                return null;
              },
            ),
            const SizedBox(height: 8),
            _feePreview(),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _saving || _locating ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_isEdit ? 'Güncelle' : 'Park Yerini Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _feePreview() {
    final minutes = int.tryParse(_customMinutes.text.trim()) ?? _tariffMinutes;
    final fee = double.tryParse(_fee.text.trim().replaceAll(',', '.'));
    if (fee == null || minutes < 1) return const SizedBox.shrink();
    return Text(
      'Ödenecek: ${TariffCalculator.billedHours(minutes)} saat × ${Ui.tl(fee)} = '
      '${Ui.tl(TariffCalculator.feeFor(minutes, fee))}',
      style: const TextStyle(color: Colors.grey),
    );
  }

  Widget _locationCard() => Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: _locating
              ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(_lat == null ? Icons.location_off : Icons.gps_fixed,
                  color: _lat == null ? Colors.red : Colors.green),
          title: Text(_locating
              ? 'GPS konumu alınıyor...'
              : _lat == null
                  ? 'Konum alınmadı'
                  : '${_lat!.toStringAsFixed(6)}, ${_lng!.toStringAsFixed(6)}'),
          subtitle: Text(_locationError ??
              (_isEdit
                  ? 'Park konumu değiştirilemez; yeni yer için parkı sonlandırıp yeniden kaydedin.'
                  : _accuracy == null
                      ? 'Aracınızın yanındayken konumu alın'
                      : 'Doğruluk: ±${_accuracy!.round()} m')),
          trailing: _isEdit
              ? null
              : IconButton(
                  tooltip: 'Konumu yenile',
                  onPressed: _locating ? null : _getLocation,
                  icon: const Icon(Icons.my_location),
                ),
        ),
      );

  Widget _photoCard() => Card(
        margin: EdgeInsets.zero,
        child: Column(children: [
          if (_photoPath != null && File(_photoPath!).existsSync())
            Image.file(File(_photoPath!), height: 180, width: double.infinity, fit: BoxFit.cover),
          ListTile(
            leading: const Icon(Icons.photo_camera),
            title: Text(_photoPath == null ? 'Kat / direk fotoğrafı (isteğe bağlı)' : 'Fotoğraf eklendi'),
            subtitle: const Text('Kapalı otoparkta GPS zayıfsa direk numarası fotoğrafı yolu kolaylaştırır'),
            trailing: FilledButton.tonal(
              onPressed: _takePhoto,
              child: Text(_photoPath == null ? 'Çek' : 'Yeniden'),
            ),
          ),
        ]),
      );
}
