// lib/core/data/settings_dao.dart
import 'package:taam_warehouse/database/database_service.dart';
import 'package:sqflite_common/sqlite_api.dart' show ConflictAlgorithm;

class SettingsDao {
  static const String lastSelectedDepartmentIdKey = 'last_selected_department_id';

  DatabaseService get _db => DatabaseService.instance;

  Future<String?> getString(String key) async {
    final rows = await _db.db.rawQuery(
      'SELECT value FROM settings WHERE key = ? LIMIT 1',
      [key],
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<void> setString(String key, String? value) async {
    if (value == null) {
      await _db.db.delete('settings', where: 'key = ?', whereArgs: [key]);
      return;
    }
    await _db.db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<int?> getInt(String key) async {
    final s = await getString(key);
    if (s == null) return null;
    return int.tryParse(s);
  }

  Future<void> setInt(String key, int? value) async {
    await setString(key, value?.toString());
  }
}
