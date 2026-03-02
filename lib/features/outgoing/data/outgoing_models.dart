// lib/features/outgoing/data/outgoing_models.dart
class OutgoingDoc {
  final int id;
  final int? docNo;
  final int departmentId;
  final String departmentName;
  final int createdAt;
  final String? address;
  final String? workSupervisor;
  final String? notes;

  const OutgoingDoc({
    required this.id,
    this.docNo,
    required this.departmentId,
    required this.departmentName,
    required this.createdAt,
    this.address,
    this.workSupervisor,
    this.notes,
  });

  factory OutgoingDoc.fromMap(Map<String, Object?> m) {
    return OutgoingDoc(
      id: (m['id'] as num).toInt(),
      docNo: (m['doc_no'] as num?)?.toInt(),
      departmentId: (m['department_id'] as num).toInt(),
      departmentName: (m['department_name'] as String?) ?? '',
      createdAt: (m['created_at'] as num).toInt(),
      address: m['address'] as String?,
      workSupervisor: m['work_supervisor'] as String?,
      notes: m['notes'] as String?,
    );
  }
}

class OutgoingLine {
  final int id;
  final int docId;
  final String itemName;
  final String? itemCode;
  final double qty;
  final String unit;

  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final int lineDate;
  final String? notes;

  const OutgoingLine({
    required this.id,
    required this.docId,
    required this.itemName,
    this.itemCode,
    required this.qty,
    required this.unit,
    this.equipment,
    this.equipmentNo,
    this.driver,
    required this.lineDate,
    this.notes,
  });

  static double _numToDouble(Object? v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  factory OutgoingLine.fromMap(Map<String, Object?> m) {
    return OutgoingLine(
      id: (m['id'] as num).toInt(),
      docId: (m['doc_id'] as num).toInt(),
      itemName: (m['item_name'] as String?) ?? '',
      itemCode: m['item_code'] as String?,
      qty: _numToDouble(m['qty']),
      unit: (m['unit'] as String?) ?? '',
      equipment: m['equipment'] as String?,
      equipmentNo: m['equipment_no'] as String?,
      driver: m['driver'] as String?,
      lineDate: (m['line_date'] as num).toInt(),
      notes: m['notes'] as String?,
    );
  }
}
