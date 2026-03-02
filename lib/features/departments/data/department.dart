// lib/features/departments/data/department.dart
class Department {
  final int id;
  final String name;

  const Department({required this.id, required this.name});

  factory Department.fromMap(Map<String, Object?> m) {
    return Department(
      id: (m['id'] as num).toInt(),
      name: (m['name'] as String?) ?? '',
    );
  }
}
