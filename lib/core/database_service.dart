import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/maintenance_record.dart';
import '../models/parking_session.dart';
import '../models/qr_alert.dart';
import '../models/vehicle.dart';

/// Uygulamanın tek kalıcı veri kaynağı: SQLite veritabanı.
///
/// 4 tablo için eksiksiz CRUD (Create, Read, Update, Delete) metodları içerir.
/// Uygulama kapatılıp açıldığında veriler kaybolmaz; RAM'de tutulan geçici
/// liste kullanılmaz.
class DatabaseService {
  DatabaseService._();
  static final DatabaseService instance = DatabaseService._();

  static const String dbName = 'silecekqr_parkasistan.db';
  static const int dbVersion = 1;

  Database? _db;

  /// Veritabanında bir değişiklik olduğunda artan sayaç. Ekranlar bunu dinleyerek
  /// verilerini yeniden yükler (örn. uyarıya yanıt gelince gönderen ekranı anında
  /// yeşil karta döner).
  final ValueNotifier<int> changes = ValueNotifier<int>(0);

  void _notify() => changes.value++;

  Database get db {
    final d = _db;
    if (d == null) {
      throw StateError('DatabaseService.init() çağrılmadan veritabanı kullanıldı.');
    }
    return d;
  }

  /// Veritabanını açar. Testlerde [factory] ve [path] ile bellek içi/ffi
  /// veritabanı verilebilir.
  Future<void> init({DatabaseFactory? factory, String? path, bool seed = true}) async {
    if (_db != null) return;
    final f = factory ?? databaseFactory;
    final dbPath = path ?? p.join(await f.getDatabasesPath(), dbName);
    _db = await f.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onConfigure: (db) async {
          // Araç silinince ona bağlı bakım, uyarı ve park kayıtları da silinsin.
          await db.execute('PRAGMA foreign_keys = ON');
        },
        onCreate: _createTables,
      ),
    );
    if (seed) await seedIfEmpty();
  }

  /// Testler için bağlantıyı kapatır.
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Future<void> _createTables(Database db, int version) async {
    await db.execute('''
      CREATE TABLE vehicles (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        plateCode TEXT NOT NULL UNIQUE,
        brandModel TEXT NOT NULL,
        currentKm INTEGER NOT NULL,
        qrToken TEXT NOT NULL UNIQUE,
        ownerStatusNote TEXT NOT NULL DEFAULT ''
      )
    ''');
    await db.execute('''
      CREATE TABLE maintenance_records (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicleId INTEGER NOT NULL,
        title TEXT NOT NULL,
        category TEXT NOT NULL,
        dueDate TEXT NOT NULL,
        targetKm INTEGER,
        cost REAL NOT NULL DEFAULT 0,
        isCompleted INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (vehicleId) REFERENCES vehicles(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE qr_alerts (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicleId INTEGER NOT NULL,
        plateCode TEXT NOT NULL,
        alertType TEXT NOT NULL,
        senderNote TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL,
        ownerReply TEXT NOT NULL DEFAULT '',
        createdAt TEXT NOT NULL,
        FOREIGN KEY (vehicleId) REFERENCES vehicles(id) ON DELETE CASCADE
      )
    ''');
    await db.execute('''
      CREATE TABLE parking_sessions (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        vehicleId INTEGER NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        floorOrPillarNote TEXT NOT NULL DEFAULT '',
        photoPath TEXT,
        parkedAt TEXT NOT NULL,
        tariffDurationMinutes INTEGER NOT NULL,
        hourlyFee REAL NOT NULL,
        endedAt TEXT,
        FOREIGN KEY (vehicleId) REFERENCES vehicles(id) ON DELETE CASCADE
      )
    ''');
  }

  /// Veritabanı boşsa sunumda hemen gösterilecek örnek araç ve 2 bakım kaydı
  /// ekler. Bunlar normal kayıtlardır; güncellenip silinebilir.
  Future<void> seedIfEmpty() async {
    final count = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM vehicles'),
        ) ??
        0;
    if (count > 0) return;
    const plate = '25 ATU 2026';
    final vehicleId = await insertVehicle(Vehicle(
      plateCode: plate,
      brandModel: 'Renault Clio',
      currentKm: 84500,
      qrToken: Vehicle.tokenFromPlate(plate),
      ownerStatusNote: 'Dersteyim, bildirim atın',
    ));
    final today = DateTime.now();
    await insertMaintenance(MaintenanceRecord(
      vehicleId: vehicleId,
      title: 'Periyodik Yağ ve Filtre Bakımı',
      category: 'Yağ Bakımı',
      dueDate: DateTime(today.year, today.month, today.day).add(const Duration(days: 20)),
      targetKm: 85000,
      cost: 2750,
    ));
    await insertMaintenance(MaintenanceRecord(
      vehicleId: vehicleId,
      title: 'TÜVTÜRK Araç Muayenesi',
      category: 'Muayene',
      dueDate: DateTime(today.year, today.month, today.day).add(const Duration(days: 6)),
      cost: 3200,
    ));
  }

  // ---------------------------------------------------------------------------
  // 1) vehicles — CRUD
  // ---------------------------------------------------------------------------

  Future<int> insertVehicle(Vehicle v) async {
    final id = await db.insert('vehicles', v.toMap());
    _notify();
    return id;
  }

  Future<List<Vehicle>> getVehicles() async {
    final rows = await db.query('vehicles', orderBy: 'id ASC');
    return rows.map(Vehicle.fromMap).toList();
  }

  Future<Vehicle?> getVehicle(int id) async {
    final rows = await db.query('vehicles', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : Vehicle.fromMap(rows.first);
  }

  Future<Vehicle?> getVehicleByToken(String token) async {
    final rows = await db.query('vehicles',
        where: 'qrToken = ?', whereArgs: [token.trim().toUpperCase()]);
    return rows.isEmpty ? null : Vehicle.fromMap(rows.first);
  }

  Future<int> updateVehicle(Vehicle v) async {
    final n = await db.update('vehicles', v.toMap(),
        where: 'id = ?', whereArgs: [v.id]);
    // Plaka değiştiyse uyarı kayıtlarındaki plaka kopyası da güncellensin.
    await db.update('qr_alerts', {'plateCode': v.plateCode},
        where: 'vehicleId = ?', whereArgs: [v.id]);
    _notify();
    return n;
  }

  Future<int> deleteVehicle(int id) async {
    final n = await db.delete('vehicles', where: 'id = ?', whereArgs: [id]);
    _notify();
    return n;
  }

  // ---------------------------------------------------------------------------
  // 2) maintenance_records — CRUD
  // ---------------------------------------------------------------------------

  Future<int> insertMaintenance(MaintenanceRecord r) async {
    final id = await db.insert('maintenance_records', r.toMap());
    _notify();
    return id;
  }

  /// [category] verilirse o kategoriye göre filtreler (Read/Filtrele).
  Future<List<MaintenanceRecord>> getMaintenance({
    int? vehicleId,
    String? category,
  }) async {
    final where = <String>[];
    final args = <Object?>[];
    if (vehicleId != null) {
      where.add('vehicleId = ?');
      args.add(vehicleId);
    }
    if (category != null) {
      where.add('category = ?');
      args.add(category);
    }
    final rows = await db.query(
      'maintenance_records',
      where: where.isEmpty ? null : where.join(' AND '),
      whereArgs: args.isEmpty ? null : args,
      orderBy: 'isCompleted ASC, dueDate ASC',
    );
    return rows.map(MaintenanceRecord.fromMap).toList();
  }

  /// Seçili araç (ve varsa kategori) için toplam bakım harcaması (TL).
  Future<double> getTotalMaintenanceCost({int? vehicleId, String? category}) async {
    final where = <String>[];
    final args = <Object?>[];
    if (vehicleId != null) {
      where.add('vehicleId = ?');
      args.add(vehicleId);
    }
    if (category != null) {
      where.add('category = ?');
      args.add(category);
    }
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(cost), 0) AS total FROM maintenance_records'
      '${where.isEmpty ? '' : ' WHERE ${where.join(' AND ')}'}',
      args,
    );
    return (rows.first['total'] as num).toDouble();
  }

  Future<int> updateMaintenance(MaintenanceRecord r) async {
    final n = await db.update('maintenance_records', r.toMap(),
        where: 'id = ?', whereArgs: [r.id]);
    _notify();
    return n;
  }

  Future<int> deleteMaintenance(int id) async {
    final n = await db.delete('maintenance_records',
        where: 'id = ?', whereArgs: [id]);
    _notify();
    return n;
  }

  // ---------------------------------------------------------------------------
  // 3) qr_alerts — CRUD
  // ---------------------------------------------------------------------------

  Future<int> insertAlert(QrAlert a) async {
    final id = await db.insert('qr_alerts', a.toMap());
    _notify();
    return id;
  }

  Future<List<QrAlert>> getAlerts({int? vehicleId}) async {
    final rows = await db.query(
      'qr_alerts',
      where: vehicleId == null ? null : 'vehicleId = ?',
      whereArgs: vehicleId == null ? null : [vehicleId],
      orderBy: 'createdAt DESC',
    );
    return rows.map(QrAlert.fromMap).toList();
  }

  Future<QrAlert?> getAlert(int id) async {
    final rows = await db.query('qr_alerts', where: 'id = ?', whereArgs: [id]);
    return rows.isEmpty ? null : QrAlert.fromMap(rows.first);
  }

  Future<int> countWaitingAlerts() async {
    return Sqflite.firstIntValue(await db.rawQuery(
          'SELECT COUNT(*) FROM qr_alerts WHERE status = ?',
          [QrAlert.statusWaiting],
        )) ??
        0;
  }

  Future<int> updateAlert(QrAlert a) async {
    final n = await db.update('qr_alerts', a.toMap(),
        where: 'id = ?', whereArgs: [a.id]);
    _notify();
    return n;
  }

  Future<int> deleteAlert(int id) async {
    final n = await db.delete('qr_alerts', where: 'id = ?', whereArgs: [id]);
    _notify();
    return n;
  }

  /// Çözülmüş tüm uyarıları toplu siler.
  Future<int> deleteResolvedAlerts() async {
    final n = await db.delete('qr_alerts',
        where: 'status = ?', whereArgs: [QrAlert.statusResolved]);
    _notify();
    return n;
  }

  // ---------------------------------------------------------------------------
  // 4) parking_sessions — CRUD
  // ---------------------------------------------------------------------------

  Future<int> insertParking(ParkingSession s) async {
    // Aynı araç için tek aktif park olabilir; eskisi otomatik sonlandırılır.
    await db.update(
      'parking_sessions',
      {'endedAt': DateTime.now().toIso8601String()},
      where: 'vehicleId = ? AND endedAt IS NULL',
      whereArgs: [s.vehicleId],
    );
    final id = await db.insert('parking_sessions', s.toMap());
    _notify();
    return id;
  }

  Future<List<ParkingSession>> getParkingSessions({int? vehicleId}) async {
    final rows = await db.query(
      'parking_sessions',
      where: vehicleId == null ? null : 'vehicleId = ?',
      whereArgs: vehicleId == null ? null : [vehicleId],
      orderBy: 'parkedAt DESC',
    );
    return rows.map(ParkingSession.fromMap).toList();
  }

  Future<ParkingSession?> getActiveParking(int vehicleId) async {
    final rows = await db.query(
      'parking_sessions',
      where: 'vehicleId = ? AND endedAt IS NULL',
      whereArgs: [vehicleId],
      orderBy: 'parkedAt DESC',
      limit: 1,
    );
    return rows.isEmpty ? null : ParkingSession.fromMap(rows.first);
  }

  Future<int> updateParking(ParkingSession s) async {
    final n = await db.update('parking_sessions', s.toMap(),
        where: 'id = ?', whereArgs: [s.id]);
    _notify();
    return n;
  }

  Future<int> deleteParking(int id) async {
    final n = await db.delete('parking_sessions',
        where: 'id = ?', whereArgs: [id]);
    _notify();
    return n;
  }
}
