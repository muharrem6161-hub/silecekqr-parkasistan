import 'dart:io';

import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:url_launcher/url_launcher.dart';

/// Konum veya izin hatası; kullanıcıya gösterilecek Türkçe mesaj taşır.
class LocationException implements Exception {
  final String message;
  const LocationException(this.message);
  @override
  String toString() => message;
}

/// GPS, kamera fotoğrafı ve harita bağlantısı işlemleri (3. Öğrenci).
class LocationHelper {
  LocationHelper._();

  static const LocationSettings _settings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 3, // 3 metreden küçük hareketlerde güncelleme gönderme
  );

  /// Konum servisinin açık ve iznin verilmiş olduğundan emin olur.
  static Future<void> ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException('Telefonun konum (GPS) servisi kapalı. Lütfen açın.');
    }
    var perm = await Geolocator.checkPermission();
    if (perm == LocationPermission.denied) {
      perm = await Geolocator.requestPermission();
    }
    if (perm == LocationPermission.denied) {
      throw const LocationException('Konum izni verilmedi.');
    }
    if (perm == LocationPermission.deniedForever) {
      throw const LocationException(
          'Konum izni kalıcı olarak reddedildi. Ayarlardan SilecekQR için konum iznini açın.');
    }
  }

  /// Gerçek GPS koordinatını alır.
  static Future<Position> currentPosition() async {
    await ensurePermission();
    return Geolocator.getCurrentPosition(locationSettings: _settings)
        .timeout(const Duration(seconds: 20), onTimeout: () async {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) return last;
      throw const LocationException('GPS sinyali alınamadı. Açık alanda tekrar deneyin.');
    });
  }

  /// Canlı konum akışı (mesafe radarı için).
  static Stream<Position> positionStream() =>
      Geolocator.getPositionStream(locationSettings: _settings);

  /// Kamerayla otopark kat/direk fotoğrafı çeker ve uygulamanın kalıcı
  /// klasörüne kopyalar (geçici önbellek temizlense de fotoğraf kaybolmaz).
  static Future<String?> takeParkingPhoto() async {
    final shot = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1280,
      imageQuality: 75,
    );
    if (shot == null) return null;
    final dir = Directory(p.join((await getApplicationDocumentsDirectory()).path, 'park_photos'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final target = p.join(dir.path, 'park_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await File(shot.path).copy(target);
    return target;
  }

  /// Park kaydı silinince fotoğraf dosyasını da siler.
  static Future<void> deletePhoto(String? path) async {
    if (path == null) return;
    final f = File(path);
    if (await f.exists()) await f.delete();
  }

  /// Google Maps'te araca yürüyüş rotası açar.
  static Future<bool> openWalkingRoute(double lat, double lng) {
    final uri = Uri.parse(
        'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=walking');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
