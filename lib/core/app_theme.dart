import 'package:material_ui/material_ui.dart';

/// Uygulama genelindeki renkler ve tema.
class AppTheme {
  AppTheme._();

  static const Color brand = Color(0xFF0B5FA5); // Atatürk Üni. mavisi tonu
  static const Color ok = Color(0xFF2E7D32);
  static const Color warn = Color(0xFFEF6C00);
  static const Color danger = Color(0xFFC62828);

  static ThemeData light() {
    final scheme = ColorScheme.fromSeed(seedColor: brand);
    return ThemeData(
      colorScheme: scheme,
      useMaterial3: true,
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        centerTitle: false,
      ),
      cardTheme: const CardThemeData(
        margin: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: const InputDecorationTheme(
        border: OutlineInputBorder(),
      ),
      snackBarTheme: const SnackBarThemeData(behavior: SnackBarBehavior.floating),
    );
  }

  /// 0-100 sağlık skoruna göre renk.
  static Color scoreColor(int score) {
    if (score >= 80) return ok;
    if (score >= 50) return warn;
    return danger;
  }
}
