import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/database_service.dart';
import '../models/vehicle.dart';

/// Her modül ekranının üstünde görünen araç seçici. Seçim AppState'te tutulur,
/// böylece bakım, QR ve park ekranları aynı araç üzerinde çalışır.
class VehicleSelector extends StatefulWidget {
  const VehicleSelector({super.key});

  @override
  State<VehicleSelector> createState() => _VehicleSelectorState();
}

class _VehicleSelectorState extends State<VehicleSelector> {
  List<Vehicle> _vehicles = [];

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    DatabaseService.instance.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final list = await DatabaseService.instance.getVehicles();
    if (!mounted) return;
    setState(() => _vehicles = list);
    final sel = AppState.instance.selectedVehicleId;
    if (list.isEmpty) {
      sel.value = null;
    } else if (sel.value == null || !list.any((v) => v.id == sel.value)) {
      sel.value = list.first.id;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_vehicles.isEmpty) return const SizedBox.shrink();
    return ValueListenableBuilder<int?>(
      valueListenable: AppState.instance.selectedVehicleId,
      builder: (context, selected, _) => Container(
        color: Theme.of(context).colorScheme.primaryContainer,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(children: [
          const Icon(Icons.directions_car),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                isExpanded: true,
                value: _vehicles.any((v) => v.id == selected) ? selected : null,
                items: [
                  for (final v in _vehicles)
                    DropdownMenuItem(
                      value: v.id,
                      child: Text('${v.plateCode} — ${v.brandModel}',
                          overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (id) => AppState.instance.selectedVehicleId.value = id,
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
