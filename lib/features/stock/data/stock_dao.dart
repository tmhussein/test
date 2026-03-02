// lib/features/stock/data/stock_dao.dart
import 'package:sqflite_common/sqlite_api.dart' show Database;
import 'package:taam_warehouse/database/database_service.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';

class StockRow {
  final int departmentId;
  final String departmentName;
  final String itemName;
  final String? itemCode;
  final String unit;
  final double qty;

  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final int? lineDate;
  final String? notes;

  const StockRow({
    required this.departmentId,
    required this.departmentName,
    required this.itemName,
    this.itemCode,
    required this.unit,
    required this.qty,
    this.equipment,
    this.equipmentNo,
    this.driver,
    this.lineDate,
    this.notes,
  });

  static double _numToDouble(Object? v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  factory StockRow.fromMap(Map<String, Object?> m) {
    return StockRow(
      departmentId: (m['department_id'] as num).toInt(),
      departmentName: (m['department_name'] as String?) ?? '',
      itemName: (m['item_name'] as String?) ?? '',
      itemCode: m['item_code'] as String?,
      unit: (m['unit'] as String?) ?? '',
      qty: _numToDouble(m['qty']),
      equipment: m['equipment'] as String?,
      equipmentNo: m['equipment_no'] as String?,
      driver: m['driver'] as String?,
      lineDate: (m['line_date'] as num?)?.toInt(),
      notes: m['notes'] as String?,
    );
  }
}

class StockDao {
  StockDao();
  Database get _db => DatabaseService.instance.db;

  Future<int> countStock({
    required int departmentId,
    String? search,
    bool onlyOutOfStock = false,
  }) async {
    final w = <String>['department_id = ?'];
    final args = <Object?>[departmentId];

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      w.add("(item_name LIKE ? OR IFNULL(item_name_key, '') LIKE ? OR IFNULL(item_code, '') LIKE ? OR IFNULL(item_code_key, '') LIKE ? OR unit LIKE ? OR IFNULL(equipment, '') LIKE ? OR IFNULL(equipment_no, '') LIKE ? OR IFNULL(driver, '') LIKE ? OR IFNULL(notes, '') LIKE ? OR CAST(qty AS TEXT) LIKE ? OR CAST(line_date AS TEXT) LIKE ?)");
      final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
      args
        ..add('%$s%')
        ..add('%${ItemsDao.normalizeNameKey(s) ?? s.toLowerCase()}%')
        ..add('%$s%')
        ..add(likeCodeKey)
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%');
    }

    if (onlyOutOfStock) {
      w.add('qty <= 0');
    }

    final rows = await _db.rawQuery('''
      SELECT COUNT(*) AS c
      FROM stock_view
      WHERE ${w.join(' AND ')}
    ''', args);
    return (rows.first['c'] as num).toInt();
  }

  Future<List<StockRow>> listStock({
    required int departmentId,
    String? search,
    bool onlyOutOfStock = false,
    int limit = 50,
    int offset = 0,
  }) async {
    final w = <String>['department_id = ?'];
    final args = <Object?>[departmentId];

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      w.add("(item_name LIKE ? OR IFNULL(item_name_key, '') LIKE ? OR IFNULL(item_code, '') LIKE ? OR IFNULL(item_code_key, '') LIKE ? OR unit LIKE ? OR IFNULL(equipment, '') LIKE ? OR IFNULL(equipment_no, '') LIKE ? OR IFNULL(driver, '') LIKE ? OR IFNULL(notes, '') LIKE ? OR CAST(qty AS TEXT) LIKE ? OR CAST(line_date AS TEXT) LIKE ?)");
      final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
      args
        ..add('%$s%')
        ..add('%${ItemsDao.normalizeNameKey(s) ?? s.toLowerCase()}%')
        ..add('%$s%')
        ..add(likeCodeKey)
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%');
    }

    if (onlyOutOfStock) {
      w.add('qty <= 0');
    }

    args..add(limit)..add(offset);

    final rows = await _db.rawQuery('''
      SELECT *
      FROM stock_view
      WHERE ${w.join(' AND ')}
      ORDER BY item_name COLLATE NOCASE ASC
      LIMIT ? OFFSET ?
    ''', args);

    return rows.map((e) => StockRow.fromMap(e)).toList();
  }

  Future<List<StockRow>> listAllForReport({
    required int departmentId,
    String? search,
    bool onlyOutOfStock = false,
  }) async {
    final w = <String>['department_id = ?'];
    final args = <Object?>[departmentId];

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      w.add(
        "(item_name LIKE ? OR IFNULL(item_name_key, '') LIKE ? OR IFNULL(item_code, '') LIKE ? OR IFNULL(item_code_key, '') LIKE ? OR unit LIKE ? OR IFNULL(equipment, '') LIKE ? OR IFNULL(equipment_no, '') LIKE ? OR IFNULL(driver, '') LIKE ? OR IFNULL(notes, '') LIKE ? OR CAST(qty AS TEXT) LIKE ? OR CAST(line_date AS TEXT) LIKE ?)",
      );
      final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
      args
        ..add('%$s%')
        ..add('%${ItemsDao.normalizeNameKey(s) ?? s.toLowerCase()}%')
        ..add('%$s%')
        ..add(likeCodeKey)
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%')
        ..add('%$s%');
    }

    if (onlyOutOfStock) {
      w.add('qty <= 0');
    }

    final rows = await _db.rawQuery('''
      SELECT *
      FROM stock_view
      WHERE ${w.join(' AND ')}
      ORDER BY item_name COLLATE NOCASE ASC
    ''', args);
    return rows.map((e) => StockRow.fromMap(e)).toList();
  }
}
