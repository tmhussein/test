// lib/features/movements/data/movements_dao.dart
import 'package:sqflite_common/sqlite_api.dart' show Database;
import 'package:taam_warehouse/database/database_service.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';

class MovementRow {
  final String movementType; // incoming | outgoing
  final int departmentId;
  final String departmentName;

  final int docId;

  /// رقم الوصل الظاهر للمستخدم (متسلسل ولا يتأثر بحذف/إخفاء الوصولات الفارغة).
  /// قد يكون null لوصلات قديمة جدًا قبل إضافة العمود، أو إن لم يتم اعتماد الرقم بعد.
  final int? docNo;

  final int lineId;

  final String itemName;
  final String? itemCode;
  final double qty;
  final String unit;

  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final String? address;
  final int lineDate;
  final String? notes;

  const MovementRow({
    required this.movementType,
    required this.departmentId,
    required this.departmentName,
    required this.docId,
    this.docNo,
    required this.lineId,
    required this.itemName,
    this.itemCode,
    required this.qty,
    required this.unit,
    this.equipment,
    this.equipmentNo,
    this.driver,
    this.address,
    required this.lineDate,
    this.notes,
  });

  static double _numToDouble(Object? v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  factory MovementRow.fromMap(Map<String, Object?> m) {
    return MovementRow(
      movementType: (m['movement_type'] as String?) ?? '',
      departmentId: (m['department_id'] as num).toInt(),
      departmentName: (m['department_name'] as String?) ?? '',
      docId: (m['doc_id'] as num).toInt(),
      docNo: (m['doc_no'] as num?)?.toInt(),
      lineId: (m['line_id'] as num).toInt(),
      itemName: (m['item_name'] as String?) ?? '',
      itemCode: m['item_code'] as String?,
      qty: _numToDouble(m['qty']),
      unit: (m['unit'] as String?) ?? '',
      equipment: m['equipment'] as String?,
      equipmentNo: m['equipment_no'] as String?,
      driver: m['driver'] as String?,
      address: m['address'] as String?,
      lineDate: (m['line_date'] as num).toInt(),
      notes: m['notes'] as String?,
    );
  }
}


class MovementsDao {
  MovementsDao();
  Database get _db => DatabaseService.instance.db;

  Future<int> countMovements({
    required int departmentId,
    String? search,
    String? movementType, // incoming | outgoing | null(all)
    int? dateFromMs,
    int? dateToMs,
  }) async {
    final w = <String>['department_id = ?'];
    final args = <Object?>[departmentId];

    final mt = movementType?.trim();
    if (mt != null && mt.isNotEmpty && mt != 'all') {
      w.add('movement_type = ?');
      args.add(mt);
    }

    if (dateFromMs != null) {
      w.add('line_date >= ?');
      args.add(dateFromMs);
    }

    if (dateToMs != null) {
      w.add('line_date <= ?');
      args.add(dateToMs);
    }

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      w.add(
        "(item_name LIKE ? OR IFNULL(item_code, '') LIKE ? OR IFNULL(item_code_key, '') LIKE ? OR unit LIKE ? OR IFNULL(equipment, '') LIKE ? OR IFNULL(equipment_no, '') LIKE ? OR IFNULL(driver, '') LIKE ? OR IFNULL(address, '') LIKE ? OR IFNULL(notes, '') LIKE ? OR movement_type LIKE ? OR CAST(qty AS TEXT) LIKE ? OR CAST(doc_id AS TEXT) LIKE ? OR CAST(line_date AS TEXT) LIKE ?)",
      );
      final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
      args
        ..add('%$s%')
        ..add('%$s%')
        ..add(likeCodeKey)
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%');
    }

    final rows = await _db.rawQuery('''
      SELECT COUNT(*) AS c
      FROM movements_view
      WHERE ${w.join(' AND ')}
    ''', args);
    return (rows.first['c'] as num).toInt();
  }

  Future<List<MovementRow>> listMovements({
    required int departmentId,
    String? search,
    String? movementType, // incoming | outgoing | null(all)
    int? dateFromMs,
    int? dateToMs,
    int limit = 50,
    int offset = 0,
  }) async {
    final w = <String>['department_id = ?'];
    final args = <Object?>[departmentId];

    final mt = movementType?.trim();
    if (mt != null && mt.isNotEmpty && mt != 'all') {
      w.add('movement_type = ?');
      args.add(mt);
    }

    if (dateFromMs != null) {
      w.add('line_date >= ?');
      args.add(dateFromMs);
    }

    if (dateToMs != null) {
      w.add('line_date <= ?');
      args.add(dateToMs);
    }

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      w.add(
        "(item_name LIKE ? OR IFNULL(item_code, '') LIKE ? OR IFNULL(item_code_key, '') LIKE ? OR unit LIKE ? OR IFNULL(equipment, '') LIKE ? OR IFNULL(equipment_no, '') LIKE ? OR IFNULL(driver, '') LIKE ? OR IFNULL(address, '') LIKE ? OR IFNULL(notes, '') LIKE ? OR movement_type LIKE ? OR CAST(qty AS TEXT) LIKE ? OR CAST(doc_id AS TEXT) LIKE ? OR CAST(line_date AS TEXT) LIKE ?)",
      );
      final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
      args
        ..add('%$s%')
        ..add('%$s%')
        ..add(likeCodeKey)
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%');
    }

    args..add(limit)..add(offset);

    final rows = await _db.rawQuery('''
      SELECT *
      FROM movements_view
      WHERE ${w.join(' AND ')}
      ORDER BY line_date DESC, line_id DESC
      LIMIT ? OFFSET ?
    ''', args);

    return rows.map((e) => MovementRow.fromMap(e)).toList();
  }

  Future<List<MovementRow>> listAllForReport({
    required int departmentId,
    String? search,
    String? movementType, // incoming | outgoing | all
    int? dateFromMs,
    int? dateToMs,
  }) async {
    final w = <String>['department_id = ?'];
    final args = <Object?>[departmentId];

    final mt = movementType?.trim();
    if (mt != null && mt.isNotEmpty && mt != 'all') {
      w.add('movement_type = ?');
      args.add(mt);
    }

    if (dateFromMs != null) {
      w.add('line_date >= ?');
      args.add(dateFromMs);
    }

    if (dateToMs != null) {
      w.add('line_date <= ?');
      args.add(dateToMs);
    }

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      w.add(
        "(item_name LIKE ? OR IFNULL(item_code, '') LIKE ? OR IFNULL(item_code_key, '') LIKE ? OR unit LIKE ? OR IFNULL(equipment, '') LIKE ? OR IFNULL(equipment_no, '') LIKE ? OR IFNULL(driver, '') LIKE ? OR IFNULL(address, '') LIKE ? OR IFNULL(notes, '') LIKE ? OR movement_type LIKE ? OR CAST(qty AS TEXT) LIKE ? OR CAST(doc_id AS TEXT) LIKE ? OR CAST(line_date AS TEXT) LIKE ?)",
      );
      final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
      args
        ..add('%$s%')
        ..add('%$s%')
        ..add(likeCodeKey)
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%');
    }

    final rows = await _db.rawQuery('''
      SELECT *
      FROM movements_view
      WHERE ${w.join(' AND ')}
      ORDER BY line_date DESC, line_id DESC
    ''', args);

    return rows.map((e) => MovementRow.fromMap(e)).toList();
  }
}
