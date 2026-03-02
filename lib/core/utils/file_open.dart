// lib/core/utils/file_open.dart
import 'dart:io';

/// فتح ملف بالتطبيق الافتراضي (Desktop).
/// - Windows: Start-Process
/// - Linux: xdg-open
Future<void> openFileWithDefaultApp(String path) async {
  final p = path.trim();
  if (p.isEmpty) return;

  if (Platform.isWindows) {
    final escaped = p.replaceAll("'", "''");
    final res = await Process.run(
      'powershell',
      ['-NoProfile', '-Command', "Start-Process -FilePath '$escaped'"],
    );
    if (res.exitCode != 0) {
      final err = (res.stderr ?? '').toString().trim();
      throw Exception(err.isEmpty ? 'فشل فتح الملف.' : err);
    }
    return;
  }

  // أنظمة أخرى: افتح بالتطبيق الافتراضي.
  final res = await Process.run('xdg-open', [p]);
  if (res.exitCode != 0) {
    final err = (res.stderr ?? '').toString().trim();
    throw Exception(err.isEmpty ? 'فشل فتح الملف.' : err);
  }
}
