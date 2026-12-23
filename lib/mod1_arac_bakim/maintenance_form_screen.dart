import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/database_service.dart';
import '../core/ui_helpers.dart';
import '../models/maintenance_record.dart';
import '../models/vehicle.dart';
import 'maintenance_reminders.dart';

/// Bakım / masraf kaydı ekleme (Create) ve düzenleme (Update) formu.
class MaintenanceFormScreen extends StatefulWidget {
  final Vehicle vehicle;
  final MaintenanceRecord? record; // null ise yeni kayıt
  const MaintenanceFormScreen({super.key, required this.vehicle, this.record});

  @override
  State<MaintenanceFormScreen> createState() => _MaintenanceFormScreenState();
}

class _MaintenanceFormScreenState extends State<MaintenanceFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _title;
  late final TextEditingController _targetKm;
  late final TextEditingController _cost;
  late String _category;
  late DateTime _dueDate;
  late bool _completed;
  bool _saving = false;

  bool get _isEdit => widget.record != null;

  /// Kategori seçilince başlık boşsa önerilen başlık.
  static const Map<String, String> _defaultTitles = {
    'Muayene': 'TÜVTÜRK Araç Muayenesi',
    'Sigorta': 'Zorunlu Trafik Sigortası',
    'Yağ Bakımı': 'Periyodik Yağ ve Filtre Bakımı',
    'Kış Lastiği': 'Kış Lastiği Takılması',
    'Diğer': '',
  };

  @override
  void initState() {
    super.initState();
    final r = widget.record;
    _category = r?.category ?? 'Yağ Bakımı';
    _title = TextEditingController(text: r?.title ?? _defaultTitles[_category]);
    _targetKm = TextEditingController(text: r?.targetKm?.toString() ?? '');
    _cost = TextEditingController(text: r == null ? '' : r.cost.toStringAsFixed(2));
    final now = DateTime.now();
    _dueDate = r?.dueDate ?? DateTime(now.year, now.month, now.day).add(const Duration(days: 30));
    _completed = r?.isCompleted ?? false;
  }

  @override
  void dispose() {
    _title.dispose();
    _targetKm.dispose();
    _cost.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 10),
      helpText: 'Hedef tarih',
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      Ui.error(context, 'Lütfen işaretli alanları düzeltin.');
      return;
    }
    setState(() => _saving = true);
    final kmText = _targetKm.text.trim();
    final r = MaintenanceRecord(
      id: widget.record?.id,
      vehicleId: widget.vehicle.id!,
      title: _title.text.trim(),
      category: _category,
      dueDate: _dueDate,
      targetKm: kmText.isEmpty ? null : int.parse(kmText),
      cost: double.parse(_cost.text.trim().replaceAll(',', '.')),
      isCompleted: _completed,
    );
    final db = DatabaseService.instance;
    final MaintenanceRecord saved;
    if (_isEdit) {
      await db.updateMaintenance(r);
      saved = r;
    } else {
      final id = await db.insertMaintenance(r);
      saved = r.copyWith(id: id);
    }
    await MaintenanceReminders.schedule(widget.vehicle, saved);
    if (!mounted) return;
    Ui.ok(context, _isEdit ? 'Bakım kaydı güncellendi.' : 'Bakım kaydı eklendi.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Bakımı Düzenle' : 'Yeni Bakım / Masraf')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text('${widget.vehicle.plateCode} • Güncel ${Ui.km(widget.vehicle.currentKm)} km',
                style: const TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Kategori', prefixIcon: Icon(Icons.category)),
              items: [
                for (final c in MaintenanceRecord.categories)
                  DropdownMenuItem(value: c, child: Text(c)),
              ],
              onChanged: (c) {
                if (c == null) return;
                setState(() {
                  final wasDefault = _defaultTitles.values.contains(_title.text);
                  _category = c;
                  if (_title.text.trim().isEmpty || wasDefault) {
                    _title.text = _defaultTitles[c] ?? '';
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Başlık', prefixIcon: Icon(Icons.title)),
              validator: (s) =>
                  (s == null || s.trim().length < 3) ? 'Başlık en az 3 karakter olmalı' : null,
            ),
            const SizedBox(height: 12),
            ListTile(
              shape: RoundedRectangleBorder(
                side: const BorderSide(color: Colors.grey),
                borderRadius: BorderRadius.circular(4),
              ),
              leading: const Icon(Icons.event),
              title: const Text('Hedef Tarih'),
              subtitle: Text(Ui.date.format(_dueDate)),
              trailing: const Icon(Icons.edit_calendar),
              onTap: _pickDate,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _targetKm,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Hedef KM (isteğe bağlı)',
                helperText: 'Sigorta gibi kilometreye bağlı olmayan kayıtlarda boş bırakın',
                suffixText: 'km',
                prefixIcon: Icon(Icons.speed),
              ),
              validator: (s) {
                if (s == null || s.trim().isEmpty) return null;
                final n = int.tryParse(s.trim());
                if (n == null || n <= 0) return 'Geçerli bir kilometre girin';
                if (n > 2000000) return 'Kilometre gerçekçi değil';
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cost,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
              decoration: const InputDecoration(
                labelText: 'Masraf',
                suffixText: 'TL',
                prefixIcon: Icon(Icons.payments),
              ),
              validator: (s) {
                final v = double.tryParse((s ?? '').trim().replaceAll(',', '.'));
                if (v == null) return 'Masraf girin (bilinmiyorsa 0)';
                if (v < 0) return 'Masraf negatif olamaz';
                return null;
              },
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              value: _completed,
              onChanged: (v) => setState(() => _completed = v),
              title: const Text('Tamamlandı'),
              subtitle: const Text('Tamamlanan bakımlar sağlık skorunu düşürmez'),
            ),
            const SizedBox(height: 16),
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
