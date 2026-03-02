// lib/features/items/data/items_dao.dart
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/database/database_service.dart';
import 'package:taam_warehouse/features/items/data/item_suggestions_seed.dart';

class ItemsDao {
  ItemsDao();

  final _service = DatabaseService.instance;

  /// تطبيع كود المادة داخل النظام حتى لا يتأثر بـ:
  /// - الفراغات
  /// - الحروف الكبيرة/الصغيرة
  ///
  /// القاعدة: إزالة كل الـ whitespace + تحويل إلى UPPERCASE.
  /// يرجع null إذا كان الإدخال فارغًا بعد التنظيف.
  static String? normalizeCodeKey(String? raw) {
    final s = raw?.trim();
    if (s == null || s.isEmpty) return null;
    final noSpaces = s.replaceAll(RegExp(r'\s+'), '');
    if (noSpaces.isEmpty) return null;
    return noSpaces.toUpperCase();
  }


  /// تطبيع اسم المادة داخل النظام حتى لا يتأثر بـ:
  /// - الفراغات الزائدة (داخل الاسم)
  /// - الحروف الكبيرة/الصغيرة (للإنجليزية)
  ///
  /// القاعدة:
  /// - trim
  /// - توحيد الفراغات الداخلية إلى فراغ واحد
  /// - تحويل إلى lowercase
  /// يرجع null إذا كان الإدخال فارغًا بعد التنظيف.
  static String? normalizeNameKey(String? raw) {
    final s0 = raw?.trim();
    if (s0 == null || s0.isEmpty) return null;
    final oneSpace = s0.replaceAll(RegExp(r'\s+'), ' ');
    final v = oneSpace.trim().toLowerCase();
    return v.isEmpty ? null : v;
  }

  /// اقتراح أسماء مواد بناءً على بادئة/بحث بسيط.
  Future<List<String>> suggest(String pattern, {int limit = 6}) async {
    await _service.init();
    final p = pattern.trim();
    if (p.isEmpty) return const [];
    final rows = await _service.db.rawQuery('''
      SELECT name
      FROM items
      WHERE (name LIKE ? OR IFNULL(name_key, '') LIKE ?)
      ORDER BY name COLLATE NOCASE ASC
      LIMIT ?
    ''', ['%$p%', '%${normalizeNameKey(p) ?? p}%', limit]);

    final fromDb = rows.map((e) => (e['name'] as String)).toList();

    // دمج مع قائمة الاقتراحات (إن لم توجد بالمخزن)
    if (fromDb.length >= limit) return fromDb;
    final lowerDb = fromDb.map((e) => e.toLowerCase()).toSet();
    final extra = <String>[];
    for (final s in kItemSuggestions) {
      if (extra.length + fromDb.length >= limit) break;
      if (!s.toLowerCase().contains(p.toLowerCase())) continue;
      if (lowerDb.contains(s.toLowerCase())) continue;
      extra.add(s);
    }
    return [...fromDb, ...extra];
  }

  /// اقتراح أسماء مواد **للصادر فقط** من المواد الموجودة في الوارد (حتى لو الكمية = 0).
  /// - يعتمد على جدول incoming_lines مباشرة.
  /// - يعيد أسماء مميزة (distinct) مرتبة.
  Future<List<String>> suggestFromIncomingOnly(String pattern, {int limit = 6}) async {
  await _service.init();
  final p = pattern.trim();
  if (p.isEmpty) return const [];

  final rows = await _service.db.rawQuery('''
    SELECT MIN(il.item_name) AS name
    FROM incoming_lines il
    WHERE (il.item_name LIKE ? OR IFNULL(il.item_name_key, '') LIKE ?)
    GROUP BY IFNULL(il.item_name_key, il.item_name)
    ORDER BY name COLLATE NOCASE ASC
    LIMIT ?
  ''', ['%$p%', '%${normalizeNameKey(p) ?? p}%', limit]);

  return rows.map((e) => (e['name'] as String)).toList();
}

  /// يضمن وجود item بالاسم داخل جدول items لاستخدامه للاقتراحات فقط.
  Future<void> markUsed(String name) async {
    await _service.init();
    final display = name.trim();
    if (display.isEmpty) return;

    final key = normalizeNameKey(display);
    if (key == null) return;

    // منع تكرار نفس الاسم بسبب اختلاف الكابتل/سمول أو الفراغات.
    final exists = await _service.db.rawQuery(
      'SELECT 1 FROM items WHERE name_key = ? LIMIT 1',
      [key],
    );
    if (exists.isNotEmpty) return;

    await _service.db.insert(
      'items',
      {'name': display, 'name_key': key},
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );

    DbChangeNotifier.bump();
  }
}
