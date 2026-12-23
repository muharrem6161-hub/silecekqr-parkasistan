import 'package:flutter_test/flutter_test.dart';
import 'package:silecekqr_parkasistan/core/database_service.dart';
import 'package:silecekqr_parkasistan/models/maintenance_record.dart';
import 'package:silecekqr_parkasistan/models/parking_session.dart';
import 'package:silecekqr_parkasistan/models/qr_alert.dart';
import 'package:silecekqr_parkasistan/models/vehicle.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 4 tablonun tamamı için gerçek SQLite üzerinde CRUD testleri.
void main() {
  sqfliteFfiInit();
  final db = DatabaseService.instance;

  setUp(() async {
    await db.close();
    await db.init(factory: databaseFactoryFfi, path: inMemoryDatabasePath);
  });

  tearDown(() => db.close());

  test('ilk açılışta örnek araç ve 2 bakım kaydı oluşur', () async {
    final vehicles = await db.getVehicles();
    expect(vehicles.length, 1);
    expect(vehicles.first.plateCode, '25 ATU 2026');
    expect(vehicles.first.qrToken, 'SQR-25ATU2026');
    expect((await db.getMaintenance(vehicleId: vehicles.first.id)).length, 2);
    // Tekrar seed çağrılırsa çoğaltmaz
    await db.seedIfEmpty();
    expect((await db.getVehicles()).length, 1);
  });

  test('vehicles: ekle, listele, güncelle, sil + benzersiz plaka', () async {
    final id = await db.insertVehicle(const Vehicle(
      plateCode: '34 ABC 123',
      brandModel: 'Fiat Egea',
      currentKm: 1000,
      qrToken: 'SQR-34ABC123',
      ownerStatusNote: 'Yakındayım',
    ));
    expect((await db.getVehicles()).length, 2);
    final v = (await db.getVehicle(id))!;
    await db.updateVehicle(v.copyWith(currentKm: 1500, ownerStatusNote: 'Toplantıdayım'));
    final u = (await db.getVehicle(id))!;
    expect(u.currentKm, 1500);
    expect(u.ownerStatusNote, 'Toplantıdayım');
    expect((await db.getVehicleByToken('sqr-34abc123'))?.id, id);

    expect(
      () => db.insertVehicle(v.copyWith(id: null)),
      throwsA(isA<DatabaseException>()),
    );

    await db.deleteVehicle(id);
    expect(await db.getVehicle(id), isNull);
  });

  test('maintenance_records: ekle, filtrele, tamamla, toplam, sil', () async {
    final vid = (await db.getVehicles()).first.id!;
    final id = await db.insertMaintenance(MaintenanceRecord(
      vehicleId: vid,
      title: 'Kasko',
      category: 'Sigorta',
      dueDate: DateTime(2027, 1, 15),
      cost: 9000,
    ));
    expect((await db.getMaintenance(vehicleId: vid)).length, 3);
    expect((await db.getMaintenance(vehicleId: vid, category: 'Sigorta')).single.title, 'Kasko');
    expect(await db.getTotalMaintenanceCost(vehicleId: vid), 2750 + 3200 + 9000);
    expect(await db.getTotalMaintenanceCost(vehicleId: vid, category: 'Sigorta'), 9000);

    final r = (await db.getMaintenance(category: 'Sigorta')).single;
    await db.updateMaintenance(r.copyWith(isCompleted: true, cost: 9500));
    final u = (await db.getMaintenance(category: 'Sigorta')).single;
    expect(u.isCompleted, isTrue);
    expect(u.cost, 9500);

    await db.deleteMaintenance(id);
    expect(await db.getMaintenance(category: 'Sigorta'), isEmpty);
  });

  test('qr_alerts: uyarı gönder, sürücü yanıtla, çözülenleri sil', () async {
    final v = (await db.getVehicles()).first;
    final id = await db.insertAlert(QrAlert(
      vehicleId: v.id!,
      plateCode: v.plateCode,
      alertType: QrAlert.typeBlocking,
      senderNote: 'Çıkamıyorum',
      createdAt: DateTime.now(),
    ));
    expect(await db.countWaitingAlerts(), 1);
    final a = (await db.getAlert(id))!;
    expect(a.status, QrAlert.statusWaiting);

    await db.updateAlert(a.copyWith(status: QrAlert.status5, ownerReply: 'Geliyorum'));
    final u = (await db.getAlert(id))!;
    expect(u.status, QrAlert.status5);
    expect(u.ownerReply, 'Geliyorum');
    expect(await db.countWaitingAlerts(), 0);

    await db.updateAlert(u.copyWith(status: QrAlert.statusResolved));
    expect(await db.deleteResolvedAlerts(), 1);
    expect(await db.getAlerts(), isEmpty);

    final id2 = await db.insertAlert(QrAlert(
      vehicleId: v.id!,
      plateCode: v.plateCode,
      alertType: QrAlert.typeLights,
      createdAt: DateTime.now(),
    ));
    await db.deleteAlert(id2);
    expect(await db.getAlert(id2), isNull);
  });

  test('parking_sessions: park et, güncelle, sonlandır, geçmiş, sil', () async {
    final vid = (await db.getVehicles()).first.id!;
    ParkingSession make(String note) => ParkingSession(
          vehicleId: vid,
          latitude: 39.9,
          longitude: 41.24,
          floorOrPillarNote: note,
          parkedAt: DateTime.now(),
          tariffDurationMinutes: 60,
          hourlyFee: 40,
        );
    final id1 = await db.insertParking(make('B2 - C14'));
    expect((await db.getActiveParking(vid))?.id, id1);

    // Yeni park eskisini otomatik sonlandırır (tek aktif park)
    final id2 = await db.insertParking(make('A1 - D3'));
    expect((await db.getActiveParking(vid))?.id, id2);
    final all = await db.getParkingSessions(vehicleId: vid);
    expect(all.length, 2);
    expect(all.where((s) => s.isActive).length, 1);

    final active = (await db.getActiveParking(vid))!;
    await db.updateParking(active.copyWith(floorOrPillarNote: 'A1 - D4', tariffDurationMinutes: 120));
    final u = (await db.getActiveParking(vid))!;
    expect(u.floorOrPillarNote, 'A1 - D4');
    expect(u.tariffDurationMinutes, 120);

    await db.updateParking(u.copyWith(endedAt: DateTime.now()));
    expect(await db.getActiveParking(vid), isNull);

    await db.deleteParking(id1);
    expect((await db.getParkingSessions(vehicleId: vid)).length, 1);
  });

  test('araç silinince bağlı kayıtlar da silinir (CASCADE)', () async {
    final v = (await db.getVehicles()).first;
    await db.insertAlert(QrAlert(
        vehicleId: v.id!, plateCode: v.plateCode, alertType: QrAlert.typeTowing, createdAt: DateTime.now()));
    await db.insertParking(ParkingSession(
        vehicleId: v.id!,
        latitude: 1,
        longitude: 1,
        floorOrPillarNote: 'x',
        parkedAt: DateTime.now(),
        tariffDurationMinutes: 30,
        hourlyFee: 10));
    await db.deleteVehicle(v.id!);
    expect(await db.getMaintenance(), isEmpty);
    expect(await db.getAlerts(), isEmpty);
    expect(await db.getParkingSessions(), isEmpty);
  });

  test('veriler kalıcıdır: bağlantı kapatılıp açılınca kayıtlar durur', () async {
    await db.close();
    final path = '${(await databaseFactoryFfi.getDatabasesPath())}/kalicilik_test.db';
    await databaseFactoryFfi.deleteDatabase(path);
    await db.init(factory: databaseFactoryFfi, path: path);
    await db.insertVehicle(const Vehicle(
        plateCode: '06 TR 1923', brandModel: 'Togg T10X', currentKm: 10, qrToken: 'SQR-06TR1923', ownerStatusNote: 'x'));
    await db.close(); // "uygulama kapatıldı"
    await db.init(factory: databaseFactoryFfi, path: path); // "yeniden açıldı"
    final plates = (await db.getVehicles()).map((v) => v.plateCode);
    expect(plates, containsAll(['25 ATU 2026', '06 TR 1923']));
    await db.close();
    await databaseFactoryFfi.deleteDatabase(path);
  });
}
