import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:silecekqr_parkasistan/core/app_state.dart';
import 'package:silecekqr_parkasistan/core/database_service.dart';
import 'package:silecekqr_parkasistan/main.dart';
import 'package:silecekqr_parkasistan/mod2_silecek_qr/alert_send_screen.dart';
import 'package:silecekqr_parkasistan/models/qr_alert.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// Ekranların gerçek veritabanıyla açıldığını ve temel akışların çalıştığını
/// doğrulayan arayüz testleri.
void main() {
  sqfliteFfiInit();
  final db = DatabaseService.instance;

  setUp(() async {
    await db.close();
    await db.init(factory: databaseFactoryFfiNoIsolate, path: inMemoryDatabasePath);
    AppState.instance.tabIndex.value = 0;
    AppState.instance.selectedVehicleId.value = null;
  });

  tearDown(() => db.close());

  Future<void> boot(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const SilecekQrApp());
    await tester.pumpAndSettle();
  }

  testWidgets('Ana pano örnek aracı ve sağlık skorunu gösterir', (tester) async {
    await boot(tester);
    expect(find.text('25 ATU 2026'), findsWidgets);
    expect(find.text('Araçlarım'), findsOneWidget);
    expect(find.text('51'), findsOneWidget); // örnek verinin sağlık skoru
  });

  testWidgets('Boş araç formu gönderilemez (doğrulama)', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Araç Ekle').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('Plaka boş bırakılamaz'), findsOneWidget);
    expect(find.text('Kilometre girin'), findsOneWidget);
    expect(find.text('Lütfen işaretli alanları düzeltin.'), findsOneWidget);
  });

  testWidgets('Yeni araç eklenir ve listede görünür', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Araç Ekle').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Plaka'), '34abc123');
    await tester.enterText(find.widgetWithText(TextFormField, 'Marka / Model'), 'Fiat Egea');
    await tester.enterText(find.widgetWithText(TextFormField, 'Güncel Kilometre'), '42000');
    await tester.tap(find.text('Kaydet'));
    await tester.pumpAndSettle();
    expect(find.text('34 ABC 123'), findsWidgets);
    expect((await db.getVehicles()).length, 2);
  });

  testWidgets('5 sekme açılır: bakım, etiket, tarayıcı, park', (tester) async {
    await boot(tester);
    await tester.tap(find.text('Bakım'));
    await tester.pumpAndSettle();
    expect(find.text('Araç Bakım Sağlık Skoru'), findsOneWidget);
    expect(find.text('TÜVTÜRK Araç Muayenesi'), findsOneWidget);

    await tester.tap(find.text('SilecekQR'));
    await tester.pumpAndSettle();
    expect(find.text('SQR-25ATU2026'), findsOneWidget);
    expect(find.text('Telefon numarası paylaşılmaz'), findsOneWidget);

    await tester.tap(find.text('Tarayıcı'));
    await tester.pumpAndSettle();
    expect(find.text('Kamerayla QR Okut'), findsOneWidget);
    expect(find.text('Demo: Listeden Seç'), findsOneWidget);

    await tester.tap(find.text('Park'));
    await tester.pumpAndSettle();
    expect(find.text('Aktif park yok'), findsOneWidget);
    expect(find.text('Buraya Park Ettim'), findsOneWidget);
  });

  testWidgets('QR uyarı akışı: gönder → sürücü 5 Dk yanıtı → gönderen kartı yeşil', (tester) async {
    await boot(tester);
    // Gönderen: tarayıcıdan demo ile etiketi seç
    await tester.tap(find.text('Tarayıcı'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo: Listeden Seç'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, 'SQR-25ATU2026'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertSendScreen), findsOneWidget);

    // Gizlilik: yalnızca durum notu görünür
    expect(find.descendant(of: find.byType(AlertSendScreen), matching: find.textContaining('Dersteyim')),
        findsOneWidget);
    await tester.ensureVisible(find.text(QrAlert.typeBlocking));
    await tester.pumpAndSettle();
    await tester.tap(find.text(QrAlert.typeBlocking));
    // Titreşim deseni (3 darbe arası 180 ms bekleme) tamamlansın.
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    // Listenin başına dön: gönderilen uyarının "Bekliyor" kartı en üstte.
    await tester.drag(
      find.descendant(of: find.byType(AlertSendScreen), matching: find.byType(ListView)),
      const Offset(0, 2000),
    );
    await tester.pumpAndSettle();
    expect(
      find.descendant(of: find.byType(AlertSendScreen), matching: find.text(QrAlert.statusWaiting)),
      findsOneWidget,
    );
    expect(await db.countWaitingAlerts(), 1);

    // Sürücü rolüne geç ve yanıtla
    await tester.tap(find.text('Demo: Araç sahibi olarak yanıtla'));
    await tester.pumpAndSettle();
    expect(AppState.instance.tabIndex.value, 2);
    // "Uyarı gönderildi" SnackBar'ı kendiliğinden kapansın (butonun üstünü örtmesin).
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('5 Dk'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('5 Dk'));
    await tester.pumpAndSettle();

    final a = (await db.getAlerts()).single;
    expect(a.status, QrAlert.status5);

    // Gönderen ekranında durum anında güncellenir
    await tester.tap(find.text('Tarayıcı'));
    await tester.pumpAndSettle();
    expect(find.text(QrAlert.status5), findsWidgets);
    expect(find.textContaining('5 dakika içinde aracımın yanındayım'), findsOneWidget);
  });
}
