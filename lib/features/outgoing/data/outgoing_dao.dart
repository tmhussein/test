// lib/features/outgoing/data/outgoing_dao.dart
import 'package:sqflite_common/sqlite_api.dart' show Database, Transaction;
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/database/database_service.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_models.dart';

class OutgoingDocItemsPreview {
  final int docId;
  final List<String> items;
  const OutgoingDocItemsPreview({required this.docId, required this.items});
}

class OutgoingDao {
  OutgoingDao();
  Database get _db => DatabaseService.instance.db;
  final _items = ItemsDao();

  Future<Map<String, Object?>?> _latestIncomingMetaForItemName(String itemName) async {
    final n = itemName.trim();
    if (n.isEmpty) return null;
    final rows = await _db.rawQuery('''
      SELECT
        unit,
        equipment,
        equipment_no,
        item_code_display,
        item_code_key
      FROM incoming_lines
      WHERE item_name = ? COLLATE NOCASE
      ORDER BY line_date DESC, id DESC
      LIMIT 1
    ''', [n]);
    if (rows.isEmpty) return null;
    return rows.first;
  }

  Future<int> createDoc({
    required int departmentId,
    String? address,
    String? workSupervisor,
    String? notes,
  }) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await _db.insert('outgoing_docs', {
      // يُترك NULL حتى إضافة أول مادة (حتى لا يتأثر التسلسل بوصل فارغ).
      'doc_no': null,
      'department_id': departmentId,
      'created_at': now,
      'address': address,
      'work_supervisor': workSupervisor,
      'notes': notes,
    });
    DbChangeNotifier.bump();
    return id;
  }

  /// رقم وصل متوقع (Preview) قبل إضافة أول مادة.
  /// لا يكتب في قاعدة البيانات، فقط للعرض الفوري في الواجهة.
  Future<int> peekNextDocNo(int departmentId) async {
    final rows = await _db.rawQuery(
      'SELECT IFNULL(MAX(doc_no), 0) + 1 AS next_no '
      'FROM outgoing_docs '
      'WHERE department_id = ? AND doc_no IS NOT NULL',
      [departmentId],
    );
    return (rows.first['next_no'] as num?)?.toInt() ?? 1;
  }

  Future<void> _ensureDocNoAssignedTxn(Transaction txn, int docId) async {
    final r = await txn.rawQuery(
      'SELECT id, department_id, doc_no FROM outgoing_docs WHERE id = ? LIMIT 1',
      [docId],
    );
    if (r.isEmpty) return;
    final docNo = (r.first['doc_no'] as num?)?.toInt();
    if (docNo != null && docNo > 0) return;

    final deptId = (r.first['department_id'] as num).toInt();
    final nextRows = await txn.rawQuery(
      'SELECT IFNULL(MAX(doc_no), 0) + 1 AS next_no '
      'FROM outgoing_docs '
      'WHERE department_id = ? AND doc_no IS NOT NULL',
      [deptId],
    );
    final nextNo = (nextRows.first['next_no'] as num?)?.toInt() ?? 1;

    await txn.update(
      'outgoing_docs',
      {'doc_no': nextNo},
      where: 'id = ?',
      whereArgs: [docId],
    );
  }

  Future<void> updateDoc(
    int id, {
    int? departmentId,
    String? address,
    String? workSupervisor,
    String? notes,
  }) async {
    final map = <String, Object?>{};
    if (departmentId != null) map['department_id'] = departmentId;
    map['address'] = address;
    map['work_supervisor'] = workSupervisor;
    map['notes'] = notes;
    await _db.update('outgoing_docs', map, where: 'id = ?', whereArgs: [id]);
    DbChangeNotifier.bump();
  }

  Future<void> deleteDoc(int id) async {
    await _db.delete('outgoing_docs', where: 'id = ?', whereArgs: [id]);
    DbChangeNotifier.bump();
  }

  Future<int?> getDocNo(int docId) async {
    final rows = await _db.rawQuery(
      'SELECT doc_no FROM outgoing_docs WHERE id = ? LIMIT 1',
      [docId],
    );
    if (rows.isEmpty) return null;
    return (rows.first['doc_no'] as num?)?.toInt();
  }

  /// يحذف الوصل إذا كان فارغًا (بدون مواد).
  /// يرجع true إذا تم الحذف.
  Future<bool> deleteDocIfEmpty(int docId) async {
    final c = await countLines(docId);
    if (c > 0) return false;
    await deleteDoc(docId);
    return true;
  }

  /// كمية المادة المتاحة للوصل الحالي (مخصصة لفحص واجهة الإدخال قبل الحفظ).
  /// تستخدم نفس منطق (الوحدة + الكود) الخاص بالصادر حتى يكون الفحص مطابقًا.
  Future<double> availableQtyForDoc(
    int docId, {
    required String itemName,
    required String unit,
    String? itemCode,
  }) async {
    final name = itemName.trim();
    if (name.isEmpty) return 0;

    final incoming = await _latestIncomingMetaForItemName(name);
    if (incoming == null) return 0;

    final forcedUnit = (incoming['unit'] as String?)?.trim();
    final resolvedUnit = (forcedUnit != null && forcedUnit.isNotEmpty) ? forcedUnit : unit.trim();

    final userDisplayCode = (itemCode?.trim().isEmpty ?? true) ? null : itemCode!.trim();
    final userCodeKey = ItemsDao.normalizeCodeKey(userDisplayCode);

    final incomingCodeKey = (incoming['item_code_key'] as String?)?.trim();
    final codeKey = userCodeKey ?? (incomingCodeKey?.isEmpty ?? true ? null : incomingCodeKey);

    return _availableQtyForDocItem(
      docId,
      itemName: name,
      itemCodeKey: codeKey,
      unit: resolvedUnit,
    );
  }

  /// الحد الأعلى المسموح به عند تعديل سطر موجود.
  /// لأن السطر القديم محسوب أصلاً ضمن المخزن، نضيفه مرة ثانية للحد المسموح.
  Future<double> maxAllowedQtyForDocEdit(
    int docId, {
    required String itemName,
    required String unit,
    String? itemCode,
    required double oldQty,
  }) async {
    final availableNow = await availableQtyForDoc(
      docId,
      itemName: itemName,
      unit: unit,
      itemCode: itemCode,
    );
    return availableNow + oldQty;
  }

  Future<int> countDocs({String? search, int? departmentId}) async {
    final w = <String>[];
    final args = <Object?>[];

    // إخفاء الوصولات الفارغة نهائيًا.
    w.add('EXISTS (SELECT 1 FROM outgoing_lines ol WHERE ol.doc_id = odoc.id)');

    if (departmentId != null) {
      w.add('odoc.department_id = ?');
      args.add(departmentId);
    }

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      if (s.startsWith('#')) {
        final n = int.tryParse(s.substring(1));
        if (n != null) {
          w.add('odoc.doc_no = ?');
          args.add(n);
        }
      } else {
        w.add('('
            'odoc.notes LIKE ? OR odoc.address LIKE ? OR IFNULL(odoc.work_supervisor, \'\') LIKE ? OR d.name LIKE ? OR '
            'EXISTS ('
              'SELECT 1 '
              'FROM outgoing_lines ol '
              'WHERE ol.doc_id = odoc.id AND ('
                'ol.item_name LIKE ? OR '
                "IFNULL(ol.item_code_display, '') LIKE ? OR "
                "IFNULL(ol.item_code_key, '') LIKE ? OR "
                "IFNULL(ol.equipment, '') LIKE ? OR "
                "IFNULL(ol.equipment_no, '') LIKE ? OR "
                "IFNULL(ol.driver, '') LIKE ? OR "
                "IFNULL(ol.notes, '') LIKE ?"
              ')'
            ')'
          ')');
        final like = '%$s%';
        final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
        args
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(likeCodeKey)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like);
      }
    }

    final rows = await _db.rawQuery('''
      SELECT COUNT(*) AS c
      FROM outgoing_docs odoc
      JOIN departments d ON d.id = odoc.department_id
      ${w.isEmpty ? '' : 'WHERE ${w.join(' AND ')}'}
    ''', args);
    return (rows.first['c'] as num).toInt();
  }

  Future<List<OutgoingDoc>> listDocs({
    String? search,
    int? departmentId,
    int limit = 50,
    int offset = 0,
  }) async {
    final w = <String>[];
    final args = <Object?>[];

    // إخفاء الوصولات الفارغة نهائيًا.
    w.add('EXISTS (SELECT 1 FROM outgoing_lines ol WHERE ol.doc_id = odoc.id)');

    if (departmentId != null) {
      w.add('odoc.department_id = ?');
      args.add(departmentId);
    }

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      if (s.startsWith('#')) {
        final n = int.tryParse(s.substring(1));
        if (n != null) {
          w.add('odoc.doc_no = ?');
          args.add(n);
        }
      } else {
        w.add('('
            'odoc.notes LIKE ? OR odoc.address LIKE ? OR d.name LIKE ? OR '
            'EXISTS ('
              'SELECT 1 '
              'FROM outgoing_lines ol '
              'WHERE ol.doc_id = odoc.id AND ('
                'ol.item_name LIKE ? OR '
                "IFNULL(ol.item_code_display, '') LIKE ? OR "
                "IFNULL(ol.item_code_key, '') LIKE ? OR "
                "IFNULL(ol.equipment, '') LIKE ? OR "
                "IFNULL(ol.equipment_no, '') LIKE ? OR "
                "IFNULL(ol.driver, '') LIKE ? OR "
                "IFNULL(ol.notes, '') LIKE ?"
              ')'
            ')'
          ')');
        final like = '%$s%';
        final likeCodeKey = '%${ItemsDao.normalizeCodeKey(s) ?? s}%';
        args
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(likeCodeKey)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like);
      }
    }

    args..add(limit)..add(offset);

    final rows = await _db.rawQuery('''
      SELECT odoc.*, d.name AS department_name
      FROM outgoing_docs odoc
      JOIN departments d ON d.id = odoc.department_id
      ${w.isEmpty ? '' : 'WHERE ${w.join(' AND ')}'}
      ORDER BY COALESCE(odoc.doc_no, odoc.id) DESC
      LIMIT ? OFFSET ?
    ''', args);

    return rows.map((e) => OutgoingDoc.fromMap(e)).toList();
  }

  Future<OutgoingDoc?> getDocById(int id) async {
    final rows = await _db.rawQuery('''
      SELECT odoc.*, d.name AS department_name
      FROM outgoing_docs odoc
      JOIN departments d ON d.id = odoc.department_id
      WHERE odoc.id = ?
      LIMIT 1
    ''', [id]);
    if (rows.isEmpty) return null;
    return OutgoingDoc.fromMap(rows.first);
  }

  Future<int> countLines(int docId) async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS c FROM outgoing_lines WHERE doc_id = ?', [docId]);
    return (rows.first['c'] as num).toInt();
  }

  Future<Map<int, int>> countLinesForDocs(List<int> docIds) async {
    if (docIds.isEmpty) return {};
    final placeholders = List.filled(docIds.length, '?').join(',');
    final rows = await _db.rawQuery('''
      SELECT doc_id, COUNT(*) AS c
      FROM outgoing_lines
      WHERE doc_id IN ($placeholders)
      GROUP BY doc_id
    ''', docIds);

    final map = <int, int>{};
    for (final r in rows) {
      final id = (r['doc_id'] as num).toInt();
      final c = (r['c'] as num?)?.toInt() ?? 0;
      map[id] = c;
    }
    return map;
  }


  Future<List<OutgoingLine>> listLines(
    int docId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final rows = await _db.rawQuery('''
      SELECT ol.*, ol.item_code_display AS item_code
      FROM outgoing_lines ol
      WHERE ol.doc_id = ?
      ORDER BY ol.id DESC
      LIMIT ? OFFSET ?
    ''', [docId, limit, offset]);
    return rows.map((e) => OutgoingLine.fromMap(e)).toList();
  }

  Future<int> addLine(
    int docId, {
    required String itemName,
    required double qty,
    required String unit,
    String? itemCode,
    String? equipment,
    String? equipmentNo,
    String? driver,
    required int lineDate,
    String? notes,
  }) async {
    final name = itemName.trim();
    if (name.isEmpty) throw ArgumentError('اسم المادة فارغ.');

    if (qty <= 0) throw ArgumentError('الكمية يجب أن تكون أكبر من صفر.');

    // الصادر يجب أن يكون من مادة موجودة مسبقًا في الوارد.
    // ونضمن توحيد (الوحدة + الكود) حتى لا ينقسم المخزن إلى صفين لنفس المادة.
    final incoming = await _latestIncomingMetaForItemName(name);
    if (incoming == null) {
      throw ArgumentError('هذه المادة غير موجودة في الوارد، لا يمكن إصدارها.');
    }

    await _items.markUsed(name);

    final forcedUnit = (incoming['unit'] as String?)?.trim();
    final resolvedUnit = (forcedUnit != null && forcedUnit.isNotEmpty) ? forcedUnit : unit.trim();

    final userDisplayCode = (itemCode?.trim().isEmpty ?? true) ? null : itemCode!.trim();
    final userCodeKey = ItemsDao.normalizeCodeKey(userDisplayCode);

    final incomingDisplayCode = (incoming['item_code_display'] as String?)?.trim();
    final incomingCodeKey = (incoming['item_code_key'] as String?)?.trim();

    final displayCode = userDisplayCode ?? (incomingDisplayCode?.isEmpty ?? true ? null : incomingDisplayCode);
    final codeKey = userCodeKey ?? (incomingCodeKey?.isEmpty ?? true ? null : incomingCodeKey);

    // منع السالب نهائيًا: تحقق من الرصيد قبل الإدخال.
    final available = await _availableQtyForDocItem(
      docId,
      itemName: name,
      itemCodeKey: codeKey,
      unit: resolvedUnit,
    );
    if (qty > available) {
      final a = _fmtQty(available);
      final q = _fmtQty(qty);
      throw ArgumentError('الكمية المطلوبة ($q) أكبر من الكمية الموجودة بالمخزن ($a).');
    }

    final id = await _db.transaction((txn) async {
      // تثبيت رقم الوصل عند أول مادة فقط.
      await _ensureDocNoAssignedTxn(txn, docId);

      return txn.insert('outgoing_lines', {
        'doc_id': docId,
        'item_name': name,
        'item_name_key': ItemsDao.normalizeNameKey(name) ?? name.toLowerCase(),
        'item_code_key': codeKey,
        'item_code_display': displayCode,
        'qty': qty,
        'unit': resolvedUnit,
        'equipment': equipment?.trim(),
        'equipment_no': equipmentNo?.trim(),
        'driver': driver?.trim(),
        'line_date': lineDate,
        'notes': notes?.trim(),
      });
    });

    DbChangeNotifier.bump();
    return id;
  }

  Future<void> updateLine(
    int lineId, {
    required String itemName,
    required double qty,
    required String unit,
    String? itemCode,
    String? equipment,
    String? equipmentNo,
    String? driver,
    required int lineDate,
    String? notes,
  }) async {
    final name = itemName.trim();
    if (name.isEmpty) throw ArgumentError('اسم المادة فارغ.');

    final incoming = await _latestIncomingMetaForItemName(name);
    if (incoming == null) {
      throw ArgumentError('هذه المادة غير موجودة في الوارد، لا يمكن تعديلها على الصادر.');
    }

    await _items.markUsed(name);

    final forcedUnit = (incoming['unit'] as String?)?.trim();
    final resolvedUnit = (forcedUnit != null && forcedUnit.isNotEmpty) ? forcedUnit : unit.trim();

    final userDisplayCode = (itemCode?.trim().isEmpty ?? true) ? null : itemCode!.trim();
    final userCodeKey = ItemsDao.normalizeCodeKey(userDisplayCode);

    final incomingDisplayCode = (incoming['item_code_display'] as String?)?.trim();
    final incomingCodeKey = (incoming['item_code_key'] as String?)?.trim();

    final displayCode = userDisplayCode ?? (incomingDisplayCode?.isEmpty ?? true ? null : incomingDisplayCode);
    final codeKey = userCodeKey ?? (incomingCodeKey?.isEmpty ?? true ? null : incomingCodeKey);

    // منع السالب نهائيًا عند التعديل: نسمح لك تزيد الكمية فقط ضمن الرصيد المتاح + الكمية القديمة للسطر.
    final oldRow = await _db.rawQuery('''
      SELECT ol.doc_id, ol.qty
      FROM outgoing_lines ol
      WHERE ol.id = ?
      LIMIT 1
    ''', [lineId]);
    if (oldRow.isEmpty) {
      throw ArgumentError('تعذر تعديل السطر لأن السطر غير موجود.');
    }
    final oldDocId = (oldRow.first['doc_id'] as num).toInt();
    final oldQty = _numToDouble(oldRow.first['qty']);

    final availableNow = await _availableQtyForDocItem(
      oldDocId,
      itemName: name,
      itemCodeKey: codeKey,
      unit: resolvedUnit,
    );

    // لأن السطر القديم محسوب أصلاً ضمن stock_view كخصم، نعيد إضافته كحد مسموح.
    final maxAllowed = availableNow + oldQty;
    if (qty > maxAllowed) {
      final a = _fmtQty(maxAllowed);
      final q = _fmtQty(qty);
      throw ArgumentError('الكمية المطلوبة ($q) أكبر من الكمية المتاحة بعد احتساب السطر الحالي ($a).');
    }

    await _db.update(
      'outgoing_lines',
      {
        'item_name': name,
        'item_name_key': ItemsDao.normalizeNameKey(name) ?? name.toLowerCase(),
        'item_code_key': codeKey,
        'item_code_display': displayCode,
        'qty': qty,
        'unit': resolvedUnit,
        'equipment': equipment?.trim(),
        'equipment_no': equipmentNo?.trim(),
        'driver': driver?.trim(),
        'line_date': lineDate,
        'notes': notes?.trim(),
      },
      where: 'id = ?',
      whereArgs: [lineId],
    );

    DbChangeNotifier.bump();
  }

  // =========================
  // Helpers (no-negative stock)
  // =========================

  static double _numToDouble(Object? v) {
    if (v == null) return 0;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? 0;
  }

  static String _fmtQty(double v) {
    final isInt = (v - v.round()).abs() < 0.000001;
    return isInt ? v.round().toString() : v.toStringAsFixed(2);
  }

  Future<double> _availableQtyForDocItem(
    int docId, {
    required String itemName,
    required String unit,
    required String? itemCodeKey,
  }) async {
    final rows = await _db.rawQuery('''
      SELECT IFNULL(sv.qty, 0) AS qty
      FROM outgoing_docs od
      LEFT JOIN stock_view sv
        ON sv.department_id = od.department_id
       AND sv.item_name_key = ?
       AND sv.unit = ?
       AND sv.item_code_key IS ?
      WHERE od.id = ?
      LIMIT 1
    ''', [ItemsDao.normalizeNameKey(itemName) ?? itemName.toLowerCase(), unit, itemCodeKey, docId]);

    if (rows.isEmpty) return 0;
    return _numToDouble(rows.first['qty']);
  }

  Future<void> deleteLine(int lineId) async {
    await _db.delete('outgoing_lines', where: 'id = ?', whereArgs: [lineId]);
    DbChangeNotifier.bump();
  }

  Future<void> addManyLines(int docId, List<Map<String, Object?>> lines) async {
    await _db.transaction((txn) async {
      // تثبيت رقم الوصل قبل أول إدخال ضمن الاستيراد.
      await _ensureDocNoAssignedTxn(txn, docId);
      for (final l in lines) {
        await _addLineTxn(txn, docId, l);
      }
    });
    DbChangeNotifier.bump();
  }

  Future<void> _addLineTxn(Transaction txn, int docId, Map<String, Object?> l) async {
    final itemName = (l['item_name'] ?? '').toString();
    if (itemName.trim().isEmpty) return;

    final rawCode = l['item_code']?.toString();
    final displayCode = (rawCode?.trim().isEmpty ?? true) ? null : rawCode!.trim();
    final codeKey = ItemsDao.normalizeCodeKey(displayCode);

    final qtyV = (l['qty'] as num?)?.toDouble() ?? 0;
    if (qtyV <= 0) {
      throw ArgumentError('الكمية يجب أن تكون أكبر من صفر.');
    }

    await txn.insert('outgoing_lines', {
      'doc_id': docId,
      'item_name': itemName.trim(),
      'item_name_key': ItemsDao.normalizeNameKey(itemName.trim()) ?? itemName.trim().toLowerCase(),
      'item_code_key': codeKey,
      'item_code_display': displayCode,
      'qty': qtyV,
      'unit': (l['unit'] ?? '').toString(),
      'equipment': l['equipment']?.toString(),
      'equipment_no': l['equipment_no']?.toString(),
      'driver': l['driver']?.toString(),
      'line_date': (l['line_date'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      'notes': l['notes']?.toString(),
    });
  }

  Future<Map<int, OutgoingDocItemsPreview>> previewItemsForDocs(List<int> docIds, {int take = 3}) async {
    if (docIds.isEmpty) return {};
    final placeholders = List.filled(docIds.length, '?').join(',');
    final rows = await _db.rawQuery('''
      SELECT doc_id, item_name
      FROM outgoing_lines
      WHERE doc_id IN ($placeholders)
      ORDER BY id DESC
    ''', docIds);

    final map = <int, List<String>>{};
    for (final r in rows) {
      final id = (r['doc_id'] as num).toInt();
      map.putIfAbsent(id, () => []);
      if (map[id]!.length >= take) continue;
      map[id]!.add((r['item_name'] as String?) ?? '');
    }

    return {
      for (final e in map.entries) e.key: OutgoingDocItemsPreview(docId: e.key, items: e.value),
    };
  }
}
