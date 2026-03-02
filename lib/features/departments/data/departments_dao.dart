// lib/features/departments/data/departments_dao.dart
import 'package:sqflite_common/sqlite_api.dart' show Database;
import 'package:taam_warehouse/database/database_service.dart';
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/features/departments/data/department.dart';

class DepartmentsDao {
  DepartmentsDao();
  Database get _db => DatabaseService.instance.db;

  Future<int> insert(String name) async {
    final id = await _db.insert('departments', {'name': name.trim()});
    DbChangeNotifier.bump();
    return id;
  }

  Future<int> create(String name) async {
    return insert(name);
  }

  Future<int> updateById(int id, String name) async {
    final n = await _db.update('departments', {'name': name.trim()}, where: 'id = ?', whereArgs: [id]);
    DbChangeNotifier.bump();
    return n;
  }

  Future<int> update(int id, String name) async {
    return updateById(id, name);
  }

  Future<int> updateDepartment(Department d) async {
    final n = await _db.update('departments', {'name': d.name.trim()}, where: 'id = ?', whereArgs: [d.id]);
    DbChangeNotifier.bump();
    return n;
  }

  Future<int> delete(int id) async {
    final n = await _db.delete('departments', where: 'id = ?', whereArgs: [id]);
    DbChangeNotifier.bump();
    return n;
  }

  Future<List<Department>> getAll({String? search}) async {
    final s = search?.trim();
    final rows = await _db.query(
      'departments',
      where: (s == null || s.isEmpty) ? null : 'name LIKE ?',
      whereArgs: (s == null || s.isEmpty) ? null : ['%$s%'],
      orderBy: 'name COLLATE NOCASE ASC',
    );
    return rows.map((e) => Department.fromMap(e)).toList();
  }
}
