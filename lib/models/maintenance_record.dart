/// maintenance_records tablosunun satırını temsil eden model (1. Öğrenci).
class MaintenanceRecord {
  static const List<String> categories = [
    'Muayene',
    'Sigorta',
    'Yağ Bakımı',
    'Kış Lastiği',
    'Diğer',
  ];

  final int? id;
  final int vehicleId;
  final String title;
  final String category;
  final DateTime dueDate; // Hedef tarih
  final int? targetKm; // Hedef KM (bazı bakımlarda yoktur, örn. sigorta)
  final double cost; // Masraf (TL)
  final bool isCompleted;

  const MaintenanceRecord({
    this.id,
    required this.vehicleId,
    required this.title,
    required this.category,
    required this.dueDate,
    this.targetKm,
    required this.cost,
    this.isCompleted = false,
  });

  Map<String, Object?> toMap() => {
        if (id != null) 'id': id,
        'vehicleId': vehicleId,
        'title': title,
        'category': category,
        'dueDate': dueDate.toIso8601String(),
        'targetKm': targetKm,
        'cost': cost,
        'isCompleted': isCompleted ? 1 : 0,
      };

  factory MaintenanceRecord.fromMap(Map<String, Object?> m) => MaintenanceRecord(
        id: m['id'] as int?,
        vehicleId: m['vehicleId'] as int,
        title: m['title'] as String,
        category: m['category'] as String,
        dueDate: DateTime.parse(m['dueDate'] as String),
        targetKm: m['targetKm'] as int?,
        cost: (m['cost'] as num).toDouble(),
        isCompleted: (m['isCompleted'] as int) == 1,
      );

  MaintenanceRecord copyWith({
    int? id,
    int? vehicleId,
    String? title,
    String? category,
    DateTime? dueDate,
    int? targetKm,
    bool clearTargetKm = false,
    double? cost,
    bool? isCompleted,
  }) =>
      MaintenanceRecord(
        id: id ?? this.id,
        vehicleId: vehicleId ?? this.vehicleId,
        title: title ?? this.title,
        category: category ?? this.category,
        dueDate: dueDate ?? this.dueDate,
        targetKm: clearTargetKm ? null : (targetKm ?? this.targetKm),
        cost: cost ?? this.cost,
        isCompleted: isCompleted ?? this.isCompleted,
      );
}
