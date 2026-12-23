import 'package:flutter/foundation.dart';

/// Ekranlar arasında paylaşılan seçili araç ve sekme bilgisi.
///
/// Bu bilgi veri değil, yalnızca arayüz durumudur (hangi aracın seçili olduğu);
/// tüm kalıcı veriler DatabaseService üzerinden SQLite'ta tutulur.
class AppState {
  AppState._();
  static final AppState instance = AppState._();

  /// Ana panoda seçilen aracın kimliği.
  final ValueNotifier<int?> selectedVehicleId = ValueNotifier<int?>(null);

  /// Alt menüde açık olan sekme (0: Pano, 1: Bakım, 2: SilecekQR, 3: Tarayıcı, 4: Park).
  final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);
}
