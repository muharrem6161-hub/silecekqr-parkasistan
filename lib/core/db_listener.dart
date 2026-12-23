import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'database_service.dart';

/// Veritabanı veya seçili araç değiştiğinde ekranın verisini yeniden yükleyen
/// ortak yardımcı. Ekran yalnızca [reload] metodunu yazar.
mixin DbListener<T extends StatefulWidget> on State<T> {
  Future<void> reload();

  void _onChange() {
    if (mounted) reload();
  }

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.changes.addListener(_onChange);
    AppState.instance.selectedVehicleId.addListener(_onChange);
    reload();
  }

  @override
  void dispose() {
    DatabaseService.instance.changes.removeListener(_onChange);
    AppState.instance.selectedVehicleId.removeListener(_onChange);
    super.dispose();
  }
}
