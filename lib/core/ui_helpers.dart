import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'app_theme.dart';

/// Ortak arayüz yardımcıları: SnackBar onayları, silme onayı, biçimlendirme.
class Ui {
  Ui._();

  static final DateFormat date = DateFormat('dd.MM.yyyy');
  static final DateFormat dateTime = DateFormat('dd.MM.yyyy HH:mm');
  static final DateFormat time = DateFormat('HH:mm');
  static final NumberFormat _tl = NumberFormat('#,##0.00', 'en_US');
  static final NumberFormat _int = NumberFormat('#,##0', 'en_US');

  /// 1234.5 -> "1.234,50 TL"
  static String tl(double v) {
    final s = _tl.format(v); // 1,234.50
    return '${s.replaceAll(',', '#').replaceAll('.', ',').replaceAll('#', '.')} TL';
  }

  /// 84500 -> "84.500"
  static String km(int v) => _int.format(v).replaceAll(',', '.');

  static void ok(BuildContext context, String message) =>
      _snack(context, message, AppTheme.ok, Icons.check_circle);

  static void error(BuildContext context, String message) =>
      _snack(context, message, AppTheme.danger, Icons.error);

  static void info(BuildContext context, String message) =>
      _snack(context, message, AppTheme.brand, Icons.info);

  static void _snack(BuildContext context, String message, Color color, IconData icon) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        backgroundColor: color,
        content: Row(children: [
          Icon(icon, color: Colors.white),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(color: Colors.white))),
        ]),
      ));
  }

  /// Silme işlemlerinden önce onay diyaloğu gösterir.
  static Future<bool> confirmDelete(BuildContext context, String what) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.delete_forever, color: AppTheme.danger, size: 36),
        title: const Text('Silinsin mi?'),
        content: Text('$what kalıcı olarak silinecek. Bu işlem geri alınamaz.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.danger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  /// "Araç seçilmedi" boş durum görünümü.
  static Widget emptyState(IconData icon, String title, String subtitle, {Widget? action}) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 64, color: Colors.grey),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(subtitle, textAlign: TextAlign.center, style: const TextStyle(color: Colors.grey)),
          if (action != null) ...[const SizedBox(height: 16), action],
        ]),
      ),
    );
  }
}
