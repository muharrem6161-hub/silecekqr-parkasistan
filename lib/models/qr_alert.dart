/// qr_alerts tablosunun satırını temsil eden model (2. Öğrenci).
class QrAlert {
  // Uyarı türleri (QR okutan kişinin seçebileceği 4 buton)
  static const String typeBlocking = 'Çıkışımı Kapatıyorsunuz';
  static const String typeLights = 'Farınız/Camınız Açık';
  static const String typeTowing = 'Hatalı Park/Çekici Riski';
  static const String typeEmergency = 'Acil Durum';
  static const List<String> alertTypes = [
    typeBlocking,
    typeLights,
    typeTowing,
    typeEmergency,
  ];

  // Durumlar (Bekliyor -> 5/15 Dk İçinde Geliyor -> Çözüldü)
  static const String statusWaiting = 'Bekliyor';
  static const String status5 = '5 Dk İçinde Geliyor';
  static const String status15 = '15 Dk İçinde Geliyor';
  static const String statusResolved = 'Çözüldü';

  final int? id;
  final int vehicleId;
  final String plateCode;
  final String alertType;
  final String senderNote;
  final String status;
  final String ownerReply;
  final DateTime createdAt;

  const QrAlert({
    this.id,
    required this.vehicleId,
    required this.plateCode,
    required this.alertType,
    this.senderNote = '',
    this.status = statusWaiting,
    this.ownerReply = '',
    required this.createdAt,
  });

  bool get isAnswered => status != statusWaiting;

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'vehicleId': vehicleId,
        'plateCode': plateCode,
        'alertType': alertType,
        'senderNote': senderNote,
        'status': status,
        'ownerReply': ownerReply,
        'createdAt': createdAt.toIso8601String(),
      };

  factory QrAlert.fromMap(Map<String, Object?> m) => QrAlert(
        id: m['id'] as int?,
        vehicleId: m['vehicleId'] as int,
        plateCode: m['plateCode'] as String,
        alertType: m['alertType'] as String,
        senderNote: (m['senderNote'] as String?) ?? '',
        status: m['status'] as String,
        ownerReply: (m['ownerReply'] as String?) ?? '',
        createdAt: DateTime.parse(m['createdAt'] as String),
      );

  QrAlert copyWith({String? status, String? ownerReply, String? senderNote}) =>
      QrAlert(
        id: id,
        vehicleId: vehicleId,
        plateCode: plateCode,
        alertType: alertType,
        senderNote: senderNote ?? this.senderNote,
        status: status ?? this.status,
        ownerReply: ownerReply ?? this.ownerReply,
        createdAt: createdAt,
      );
}
