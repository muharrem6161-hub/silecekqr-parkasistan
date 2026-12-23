import 'package:material_ui/material_ui.dart';

import 'core/app_state.dart';
import 'core/app_theme.dart';
import 'core/database_service.dart';
import 'core/notification_service.dart';
import 'mod1_arac_bakim/dashboard_screen.dart';
import 'mod1_arac_bakim/maintenance_reminders.dart';
import 'mod1_arac_bakim/maintenance_screen.dart';
import 'mod2_silecek_qr/qr_label_alert_center_screen.dart';
import 'mod2_silecek_qr/qr_scanner_screen.dart';
import 'mod3_park_asistan/park_assistant_screen.dart';

/// SilecekQR & ParkAsistan
/// Atatürk Üniversitesi Bilgisayar Mühendisliği — Mobil Programlama Dönem Projesi
///
/// Modüller:
///  - mod1_arac_bakim   (1. Öğrenci): Araçlarım, Bakım/Masraf CRUD, Sağlık Skoru
///  - mod2_silecek_qr   (2. Öğrenci): QR cam etiketi, kamera tarayıcı, uyarı/yanıt
///  - mod3_park_asistan (3. Öğrenci): GPS + fotoğraflı park, Haversine, tarife sayacı
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseService.instance.init();
  await NotificationService.instance.init();
  runApp(const SilecekQrApp());
}

class SilecekQrApp extends StatelessWidget {
  const SilecekQrApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SilecekQR & ParkAsistan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const HomeShell(),
    );
  }
}

/// 5 ana ekranı alt gezinme çubuğuyla bir arada tutan iskelet.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _waitingAlerts = 0;

  static const List<Widget> _pages = [
    DashboardScreen(), // Ekran 1: Ana Pano & Araç Seçici
    MaintenanceScreen(), // Ekran 5: Periyodik Bakım & Masraf Takip
    QrLabelAlertCenterScreen(), // Ekran 2: SilecekQR Etiket & Uyarı Merkezi
    QrScannerScreen(), // Ekran 3: Kamera QR Tarayıcı & Bildirim Gönderme
    ParkAssistantScreen(), // Ekran 4: GPS ParkAsistan & Otopark Sayacı
  ];

  @override
  void initState() {
    super.initState();
    DatabaseService.instance.changes.addListener(_countAlerts);
    _countAlerts();
    WidgetsBinding.instance.addPostFrameCallback((_) => _startupReminders());
  }

  @override
  void dispose() {
    DatabaseService.instance.changes.removeListener(_countAlerts);
    super.dispose();
  }

  Future<void> _countAlerts() async {
    final n = await DatabaseService.instance.countWaitingAlerts();
    if (mounted) setState(() => _waitingAlerts = n);
  }

  /// Açılışta yaklaşan / geciken bakımlar için bir kez bildirim gönderir.
  Future<void> _startupReminders() async {
    final db = DatabaseService.instance;
    for (final v in await db.getVehicles()) {
      await MaintenanceReminders.notifyDue(v, await db.getMaintenance(vehicleId: v.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppState.instance.tabIndex,
      builder: (context, index, _) => Scaffold(
        body: IndexedStack(index: index, children: _pages),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: (i) => AppState.instance.tabIndex.value = i,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Pano',
            ),
            const NavigationDestination(
              icon: Icon(Icons.build_outlined),
              selectedIcon: Icon(Icons.build),
              label: 'Bakım',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: _waitingAlerts > 0,
                label: Text('$_waitingAlerts'),
                backgroundColor: AppTheme.danger,
                child: const Icon(Icons.qr_code_2),
              ),
              label: 'SilecekQR',
            ),
            const NavigationDestination(
              icon: Icon(Icons.qr_code_scanner),
              label: 'Tarayıcı',
            ),
            const NavigationDestination(
              icon: Icon(Icons.local_parking_outlined),
              selectedIcon: Icon(Icons.local_parking),
              label: 'Park',
            ),
          ],
        ),
      ),
    );
  }
}
