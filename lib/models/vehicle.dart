/// vehicles tablosunun satırını temsil eden model (1. Öğrenci).
class Vehicle {
  final int? id;
  final String plateCode; // Örn: "25 ATU 2026"
  final String brandModel; // Örn: "Renault Clio"
  final int currentKm; // Güncellenebilir kilometre
  final String qrToken; // Benzersiz QR kodu: "SQR-25ATU2026"
  final String ownerStatusNote; // Örn: "Dersteyim, bildirim atın"

  const Vehicle({
    this.id,
    required this.plateCode,
    required this.brandModel,
    required this.currentKm,
    required this.qrToken,
    required this.ownerStatusNote,
  });

  /// Plakadan QR token üretir: "25 ATU 2026" -> "SQR-25ATU2026".
  /// Token, telefon numarası gibi kişisel bilgi taşımaz.
  static String tokenFromPlate(String plate) =>
      'SQR-${plate.replaceAll(' ', '').toUpperCase()}';

  /// Plakayı standart biçime getirir: "25atu2026" -> "25 ATU 2026".
  static String normalizePlate(String input) {
    final compact = input.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final match = RegExp(r'^(\d{2})([A-Z]{1,3})(\d{2,5})$').firstMatch(compact);
    if (match == null) return input.trim().toUpperCase();
    return '${match.group(1)} ${match.group(2)} ${match.group(3)}';
  }

  /// Türk plaka biçimini doğrular (il kodu 01-81, 1-3 harf, 2-5 rakam).
  static bool isValidPlate(String input) {
    final compact = input.replaceAll(RegExp(r'\s+'), '').toUpperCase();
    final match = RegExp(r'^(\d{2})([A-Z]{1,3})(\d{2,5})$').firstMatch(compact);
    if (match == null) return false;
    final city = int.parse(match.group(1)!);
    return city >= 1 && city <= 81;
  }

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'plateCode': plateCode,
        'brandModel': brandModel,
        'currentKm': currentKm,
        'qrToken': qrToken,
        'ownerStatusNote': ownerStatusNote,
      };

  factory Vehicle.fromMap(Map<String, Object?> m) => Vehicle(
        id: m['id'] as int?,
        plateCode: m['plateCode'] as String,
        brandModel: m['brandModel'] as String,
        currentKm: m['currentKm'] as int,
        qrToken: m['qrToken'] as String,
        ownerStatusNote: (m['ownerStatusNote'] as String?) ?? '',
      );

  Vehicle copyWith({
    int? id,
    String? plateCode,
    String? brandModel,
    int? currentKm,
    String? qrToken,
    String? ownerStatusNote,
  }) =>
      Vehicle(
        id: id ?? this.id,
        plateCode: plateCode ?? this.plateCode,
        brandModel: brandModel ?? this.brandModel,
        currentKm: currentKm ?? this.currentKm,
        qrToken: qrToken ?? this.qrToken,
        ownerStatusNote: ownerStatusNote ?? this.ownerStatusNote,
      );
}
