// lib/features/incoming/data/incoming_dao.dart
import 'package:sqflite_common/sqlite_api.dart' show Database, Transaction;
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/database/database_service.dart';
import 'package:taam_warehouse/features/incoming/data/incoming_models.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';

class IncomingDocItemsPreview {
  final int docId;
  final List<String> items;
  const IncomingDocItemsPreview({required this.docId, required this.items});
}

/// معلومات أساسية تُستورد من آخر سجل وارد لنفس المادة.
/// (أشياء غالبًا ما تتكرر ولا تتغير كثيرًا: الوحدات / المعدة / رقم المعدة)
class IncomingItemBaseInfo {
  final String unit;
  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final String? itemCodeDisplay;
  final String? itemCodeKey;

  const IncomingItemBaseInfo({
    required this.unit,
    this.equipment,
    this.equipmentNo,
    this.driver,
    this.itemCodeDisplay,
    this.itemCodeKey,
  });
}

class IncomingDao {
  IncomingDao();
  Database get _db => DatabaseService.instance.db;
  final _items = ItemsDao();

  Future<int> createDoc({required int departmentId, String? notes}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = await _db.insert('incoming_docs', {
      // يُترك NULL حتى إضافة أول مادة (حتى لا يتأثر التسلسل بوصل فارغ).
      'doc_no': null,
      'department_id': departmentId,
      'created_at': now,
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
      'FROM incoming_docs '
      'WHERE department_id = ? AND doc_no IS NOT NULL',
      [departmentId],
    );
    return (rows.first['next_no'] as num?)?.toInt() ?? 1;
  }

  Future<void> _ensureDocNoAssignedTxn(Transaction txn, int docId) async {
    final r = await txn.rawQuery(
      'SELECT id, department_id, doc_no FROM incoming_docs WHERE id = ? LIMIT 1',
      [docId],
    );
    if (r.isEmpty) return;
    final docNo = (r.first['doc_no'] as num?)?.toInt();
    if (docNo != null && docNo > 0) return;

    final deptId = (r.first['department_id'] as num).toInt();
    final nextRows = await txn.rawQuery(
      'SELECT IFNULL(MAX(doc_no), 0) + 1 AS next_no '
      'FROM incoming_docs '
      'WHERE department_id = ? AND doc_no IS NOT NULL',
      [deptId],
    );
    final nextNo = (nextRows.first['next_no'] as num?)?.toInt() ?? 1;

    await txn.update(
      'incoming_docs',
      {'doc_no': nextNo},
      where: 'id = ?',
      whereArgs: [docId],
    );
  }

  Future<void> updateDoc(int id, {int? departmentId, String? notes}) async {
    final map = <String, Object?>{};
    if (departmentId != null) map['department_id'] = departmentId;
    map['notes'] = notes;
    await _db.update('incoming_docs', map, where: 'id = ?', whereArgs: [id]);
    DbChangeNotifier.bump();
  }

  Future<void> deleteDoc(int id) async {
    await _db.delete('incoming_docs', where: 'id = ?', whereArgs: [id]);
    DbChangeNotifier.bump();
  }

  Future<int?> getDocNo(int docId) async {
    final rows = await _db.rawQuery(
      'SELECT doc_no FROM incoming_docs WHERE id = ? LIMIT 1',
      [docId],
    );
    if (rows.isEmpty) return null;
    return (rows.first['doc_no'] as num?)?.toInt();
  }

  Future<String?> getDocNotes(int docId) async {
    final rows = await _db.rawQuery(
      'SELECT notes FROM incoming_docs WHERE id = ? LIMIT 1',
      [docId],
    );
    if (rows.isEmpty) return null;
    return rows.first['notes'] as String?;
  }

  /// يحذف الوصل إذا كان فارغًا (بدون مواد).
  /// يرجع true إذا تم الحذف.
  Future<bool> deleteDocIfEmpty(int docId) async {
    final c = await countLines(docId);
    if (c > 0) return false;
    await deleteDoc(docId);
    return true;
  }

  Future<int> countDocs({String? search, int? departmentId}) async {
    final w = <String>[];
    final args = <Object?>[];

    // إخفاء الوصولات الفارغة نهائيًا.
    w.add('EXISTS (SELECT 1 FROM incoming_lines il WHERE il.doc_id = idoc.id)');

    if (departmentId != null) {
      w.add('idoc.department_id = ?');
      args.add(departmentId);
    }

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      if (s.startsWith('#')) {
        final n = int.tryParse(s.substring(1));
        if (n != null) {
          w.add('idoc.doc_no = ?');
          args.add(n);
        }
      } else {
        w.add('('
            'idoc.notes LIKE ? OR d.name LIKE ? OR '
            'EXISTS ('
              'SELECT 1 '
              'FROM incoming_lines il '
              'WHERE il.doc_id = idoc.id AND ('
                'il.item_name LIKE ? OR '
                "IFNULL(il.item_code_display, '') LIKE ? OR "
                "IFNULL(il.item_code_key, '') LIKE ? OR "
                "IFNULL(il.equipment, '') LIKE ? OR "
                "IFNULL(il.equipment_no, '') LIKE ? OR "
                "IFNULL(il.driver, '') LIKE ? OR "
                "IFNULL(il.notes, '') LIKE ?"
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
          ..add(likeCodeKey)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like);
      }
    }

    final rows = await _db.rawQuery('''
      SELECT COUNT(*) AS c
      FROM incoming_docs idoc
      JOIN departments d ON d.id = idoc.department_id
      ${w.isEmpty ? '' : 'WHERE ${w.join(' AND ')}'}
    ''', args);
    return (rows.first['c'] as num).toInt();
  }

  Future<List<IncomingDoc>> listDocs({
    String? search,
    int? departmentId,
    int limit = 50,
    int offset = 0,
  }) async {
    final w = <String>[];
    final args = <Object?>[];

    // إخفاء الوصولات الفارغة نهائيًا.
    w.add('EXISTS (SELECT 1 FROM incoming_lines il WHERE il.doc_id = idoc.id)');

    if (departmentId != null) {
      w.add('idoc.department_id = ?');
      args.add(departmentId);
    }

    final s = search?.trim();
    if (s != null && s.isNotEmpty) {
      if (s.startsWith('#')) {
        final n = int.tryParse(s.substring(1));
        if (n != null) {
          w.add('idoc.doc_no = ?');
          args.add(n);
        }
      } else {
        w.add('('
            'idoc.notes LIKE ? OR d.name LIKE ? OR '
            'EXISTS ('
              'SELECT 1 '
              'FROM incoming_lines il '
              'WHERE il.doc_id = idoc.id AND ('
                'il.item_name LIKE ? OR '
                "IFNULL(il.item_code_display, '') LIKE ? OR "
                "IFNULL(il.item_code_key, '') LIKE ? OR "
                "IFNULL(il.equipment, '') LIKE ? OR "
                "IFNULL(il.equipment_no, '') LIKE ? OR "
                "IFNULL(il.driver, '') LIKE ? OR "
                "IFNULL(il.notes, '') LIKE ?"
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
          ..add(likeCodeKey)
          ..add(like)
          ..add(like)
          ..add(like)
          ..add(like);
      }
    }

    args..add(limit)..add(offset);

    final rows = await _db.rawQuery('''
      SELECT idoc.*, d.name AS department_name
      FROM incoming_docs idoc
      JOIN departments d ON d.id = idoc.department_id
      ${w.isEmpty ? '' : 'WHERE ${w.join(' AND ')}'}
      ORDER BY COALESCE(idoc.doc_no, idoc.id) DESC
      LIMIT ? OFFSET ?
    ''', args);

    return rows.map((e) => IncomingDoc.fromMap(e)).toList();
  }

  Future<int> countLines(int docId) async {
    final rows = await _db.rawQuery('SELECT COUNT(*) AS c FROM incoming_lines WHERE doc_id = ?', [docId]);
    return (rows.first['c'] as num).toInt();
  }

  Future<Map<int, int>> countLinesForDocs(List<int> docIds) async {
    if (docIds.isEmpty) return {};
    final placeholders = List.filled(docIds.length, '?').join(',');
    final rows = await _db.rawQuery('''
      SELECT doc_id, COUNT(*) AS c
      FROM incoming_lines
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


  Future<List<IncomingLine>> listLines(
    int docId, {
    int limit = 50,
    int offset = 0,
  }) async {
    final rows = await _db.rawQuery('''
      SELECT il.*, il.item_code_display AS item_code
      FROM incoming_lines il
      WHERE il.doc_id = ?
      ORDER BY il.id DESC
      LIMIT ? OFFSET ?
    ''', [docId, limit, offset]);
    return rows.map((e) => IncomingLine.fromMap(e)).toList();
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

    await _items.markUsed(name);

    final displayCode = (itemCode?.trim().isEmpty ?? true) ? null : itemCode!.trim();
    final codeKey = ItemsDao.normalizeCodeKey(displayCode);

    final id = await _db.transaction((txn) async {
      // تثبيت رقم الوصل عند أول مادة فقط.
      await _ensureDocNoAssignedTxn(txn, docId);

      return txn.insert('incoming_lines', {
        'doc_id': docId,
        'item_name': name,
        'item_name_key': ItemsDao.normalizeNameKey(name) ?? name.toLowerCase(),
        'item_code_key': codeKey,
        'item_code_display': displayCode,
        'qty': qty,
        'unit': unit.trim(),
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
    if (qty <= 0) throw ArgumentError('الكمية يجب أن تكون أكبر من صفر.');

    await _items.markUsed(name);

    final displayCode = (itemCode?.trim().isEmpty ?? true) ? null : itemCode!.trim();
    final codeKey = ItemsDao.normalizeCodeKey(displayCode);

    await _db.update(
      'incoming_lines',
      {
        'item_name': name,
        'item_name_key': ItemsDao.normalizeNameKey(name) ?? name.toLowerCase(),
        'item_code_key': codeKey,
        'item_code_display': displayCode,
        'qty': qty,
        'unit': unit.trim(),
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

  Future<void> deleteLine(int lineId) async {
    await _db.delete('incoming_lines', where: 'id = ?', whereArgs: [lineId]);
    DbChangeNotifier.bump();
  }

  /// هل هذه المادة موجودة مسبقًا في الوارد (أي وصل سابق)؟
  /// - يعتمد على الاسم فقط.
  /// - Case-insensitive.
  Future<bool> hasAnyIncomingLineForItemName(String itemName) async {
    final n = itemName.trim();
    if (n.isEmpty) return false;
    final rows = await _db.rawQuery(
      'SELECT 1 FROM incoming_lines WHERE (item_name_key = ? OR item_name = ? COLLATE NOCASE) LIMIT 1',
      [ItemsDao.normalizeNameKey(n) ?? n.toLowerCase(), n],
    );
    return rows.isNotEmpty;
  }

  /// يجلب آخر معلومات أساسية مسجلة لنفس المادة في الوارد (الأحدث).
  /// - الأحدث = الأعلى line_date ثم id.
  /// - Case-insensitive.
  Future<IncomingItemBaseInfo?> latestBaseInfoForItemName(String itemName) async {
    final n = itemName.trim();
    if (n.isEmpty) return null;

    final rows = await _db.rawQuery('''
      SELECT unit, equipment, equipment_no, driver, item_code_display, item_code_key
      FROM incoming_lines
      WHERE (item_name_key = ? OR item_name = ? COLLATE NOCASE)
      ORDER BY line_date DESC, id DESC
      LIMIT 1
    ''', [ItemsDao.normalizeNameKey(n) ?? n.toLowerCase(), n]);

    if (rows.isEmpty) return null;
    final r = rows.first;
    return IncomingItemBaseInfo(
      unit: (r['unit'] as String?) ?? '',
      equipment: r['equipment'] as String?,
      equipmentNo: r['equipment_no'] as String?,
      driver: r['driver'] as String?,
      itemCodeDisplay: r['item_code_display'] as String?,
      itemCodeKey: r['item_code_key'] as String?,
    );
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

    final qty = (l['qty'] as num?)?.toDouble() ?? 0;
    if (qty <= 0) {
      throw ArgumentError('الكمية يجب أن تكون أكبر من صفر.');
    }

    await txn.insert('incoming_lines', {
      'doc_id': docId,
      'item_name': itemName,
      'item_name_key': ItemsDao.normalizeNameKey(itemName) ?? itemName.toLowerCase(),
      'item_code_key': codeKey,
      'item_code_display': displayCode,
      'qty': qty,
      'unit': (l['unit'] ?? '').toString(),
      'equipment': l['equipment']?.toString(),
      'equipment_no': l['equipment_no']?.toString(),
      'driver': l['driver']?.toString(),
      'line_date': (l['line_date'] as num?)?.toInt() ?? DateTime.now().millisecondsSinceEpoch,
      'notes': l['notes']?.toString(),
    });
  }

  Future<Map<int, IncomingDocItemsPreview>> previewItemsForDocs(List<int> docIds, {int take = 3}) async {
    if (docIds.isEmpty) return {};
    final placeholders = List.filled(docIds.length, '?').join(',');
    final rows = await _db.rawQuery('''
      SELECT doc_id, item_name
      FROM incoming_lines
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
      for (final e in map.entries) e.key: IncomingDocItemsPreview(docId: e.key, items: e.value),
    };
  }
}
