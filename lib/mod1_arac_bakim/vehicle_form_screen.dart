import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

import '../core/app_state.dart';
import '../core/database_service.dart';
import '../core/ui_helpers.dart';
import '../models/vehicle.dart';

/// Araç ekleme (Create) ve düzenleme (Update) formu.
class VehicleFormScreen extends StatefulWidget {
  final Vehicle? vehicle; // null ise yeni araç
  const VehicleFormScreen({super.key, this.vehicle});

  @override
  State<VehicleFormScreen> createState() => _VehicleFormScreenState();
}

class _VehicleFormScreenState extends State<VehicleFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _plate;
  late final TextEditingController _model;
  late final TextEditingController _km;
  late final TextEditingController _note;
  bool _saving = false;

  bool get _isEdit => widget.vehicle != null;

  static const List<String> _noteSuggestions = [
    'Dersteyim, bildirim atın',
    'Hastanedeyim, 10 dk içinde gelirim',
    'Yakındayım, hemen gelirim',
    'Toplantıdayım, lütfen yazın',
  ];

  @override
  void initState() {
    super.initState();
    final v = widget.vehicle;
    _plate = TextEditingController(text: v?.plateCode ?? '');
    _model = TextEditingController(text: v?.brandModel ?? '');
    _km = TextEditingController(text: v?.currentKm.toString() ?? '');
    _note = TextEditingController(text: v?.ownerStatusNote ?? _noteSuggestions.first);
  }

  @override
  void dispose() {
    _plate.dispose();
    _model.dispose();
    _km.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      Ui.error(context, 'Lütfen işaretli alanları düzeltin.');
      return;
    }
    setState(() => _saving = true);
    final plate = Vehicle.normalizePlate(_plate.text);
    final v = Vehicle(
      id: widget.vehicle?.id,
      plateCode: plate,
      brandModel: _model.text.trim(),
      currentKm: int.parse(_km.text.trim()),
      qrToken: Vehicle.tokenFromPlate(plate),
      ownerStatusNote: _note.text.trim(),
    );
    try {
      if (_isEdit) {
        await DatabaseService.instance.updateVehicle(v);
      } else {
        final id = await DatabaseService.instance.insertVehicle(v);
        AppState.instance.selectedVehicleId.value = id;
      }
      if (!mounted) return;
      Ui.ok(context, _isEdit ? '$plate güncellendi.' : '$plate eklendi.');
      Navigator.pop(context, true);
    } on DatabaseException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      Ui.error(
        context,
        e.isUniqueConstraintError()
            ? '$plate plakalı bir araç zaten kayıtlı.'
            : 'Kayıt sırasında hata: $e',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final oldToken = widget.vehicle?.qrToken;
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Aracı Düzenle' : 'Yeni Araç')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _plate,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Plaka',
                hintText: '25 ATU 2026',
                prefixIcon: Icon(Icons.badge),
              ),
              validator: (s) {
                if (s == null || s.trim().isEmpty) return 'Plaka boş bırakılamaz';
                if (!Vehicle.isValidPlate(s)) {
                  return 'Geçerli bir plaka girin (örn. 25 ATU 2026)';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _model,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Marka / Model',
                hintText: 'Renault Clio',
                prefixIcon: Icon(Icons.directions_car),
              ),
              validator: (s) => (s == null || s.trim().length < 2)
                  ? 'Marka/model en az 2 karakter olmalı'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _km,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Güncel Kilometre',
                suffixText: 'km',
                prefixIcon: Icon(Icons.speed),
              ),
              validator: (s) {
                final n = int.tryParse(s?.trim() ?? '');
                if (n == null) return 'Kilometre girin';
                if (n > 2000000) return 'Kilometre gerçekçi değil';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _note,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Cam Etiketi Durum Notu',
                helperText: 'QR okutanlar bu notu görür; telefon numaranız asla gösterilmez.',
                prefixIcon: Icon(Icons.chat_bubble_outline),
              ),
              validator: (s) => (s == null || s.trim().isEmpty)
                  ? 'Durum notu boş bırakılamaz'
                  : null,
            ),
            Wrap(spacing: 6, children: [
              for (final s in _noteSuggestions)
                ActionChip(label: Text(s), onPressed: () => setState(() => _note.text = s)),
            ]),
            if (_isEdit) ...[
              const SizedBox(height: 12),
              Text(
                'Plakayı değiştirirseniz QR kodu da değişir ($oldToken). '
                'Cam etiketini yeniden yazdırmanız gerekir.',
                style: const TextStyle(color: Colors.grey),
              ),
            ],
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save),
              label: Text(_isEdit ? 'Güncelle' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}
