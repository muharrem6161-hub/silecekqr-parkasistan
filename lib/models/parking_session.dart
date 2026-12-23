/// parking_sessions tablosunun satırını temsil eden model (3. Öğrenci).
class ParkingSession {
  final int? id;
  final int vehicleId;
  final double latitude;
  final double longitude;
  final String floorOrPillarNote; // Örn: "B2 Katı - C14 Direği"
  final String? photoPath; // Kamerayla çekilen direk fotoğrafının kalıcı yolu
  final DateTime parkedAt;
  final int tariffDurationMinutes; // Ödenen tarife süresi (örn. 60 dk)
  final double hourlyFee; // Saatlik ücret (TL)
  final DateTime? endedAt; // Park sonlandırıldıysa bitiş zamanı (null = aktif)

  const ParkingSession({
    this.id,
    required this.vehicleId,
    required this.latitude,
    required this.longitude,
    required this.floorOrPillarNote,
    this.photoPath,
    required this.parkedAt,
    required this.tariffDurationMinutes,
    required this.hourlyFee,
    this.endedAt,
  });

  bool get isActive => endedAt == null;

  DateTime get tariffEndsAt =>
      parkedAt.add(Duration(minutes: tariffDurationMinutes));

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'vehicleId': vehicleId,
        'latitude': latitude,
        'longitude': longitude,
        'floorOrPillarNote': floorOrPillarNote,
        'photoPath': photoPath,
        'parkedAt': parkedAt.toIso8601String(),
        'tariffDurationMinutes': tariffDurationMinutes,
        'hourlyFee': hourlyFee,
        'endedAt': endedAt?.toIso8601String(),
      };

  factory ParkingSession.fromMap(Map<String, Object?> m) => ParkingSession(
        id: m['id'] as int?,
        vehicleId: m['vehicleId'] as int,
        latitude: (m['latitude'] as num).toDouble(),
        longitude: (m['longitude'] as num).toDouble(),
        floorOrPillarNote: (m['floorOrPillarNote'] as String?) ?? '',
        photoPath: m['photoPath'] as String?,
        parkedAt: DateTime.parse(m['parkedAt'] as String),
        tariffDurationMinutes: m['tariffDurationMinutes'] as int,
        hourlyFee: (m['hourlyFee'] as num).toDouble(),
        endedAt: m['endedAt'] == null
            ? null
            : DateTime.parse(m['endedAt'] as String),
      );

  ParkingSession copyWith({
    String? floorOrPillarNote,
    String? photoPath,
    int? tariffDurationMinutes,
    double? hourlyFee,
    DateTime? endedAt,
  }) =>
      ParkingSession(
        id: id,
        vehicleId: vehicleId,
        latitude: latitude,
        longitude: longitude,
        floorOrPillarNote: floorOrPillarNote ?? this.floorOrPillarNote,
        photoPath: photoPath ?? this.photoPath,
        parkedAt: parkedAt,
        tariffDurationMinutes:
            tariffDurationMinutes ?? this.tariffDurationMinutes,
        hourlyFee: hourlyFee ?? this.hourlyFee,
        endedAt: endedAt ?? this.endedAt,
      );
}
