// lib/database/database_service.dart
import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// قاعدة بيانات نظام مخازن تام (نسخة الأدوات الاحتياطية)
/// - بدون: صادر مؤقت، تالف/مفقود
/// - المخزن والحركات حسب المشروع (department)
/// - مسح كامل للبيانات القديمة عند الترقية لـ v5
///
/// إضافات الحماية والنسخ الاحتياطي:
/// - تفعيل WAL + synchronous=FULL + busy_timeout
/// - نسخ احتياطي آمن عبر VACUUM INTO (ملف مؤقت + فحص integrity_check + Rename)
/// - نسخ تلقائي منفصل عن النسخ اليدوي
/// - حفظ مجلدات النسخ الاحتياطي كتلميح خارج قاعدة البيانات لغايات الاسترجاع عند التلف
class DatabaseService {
  DatabaseService._();
  static final DatabaseService _instance = DatabaseService._();
  factory DatabaseService() => _instance;

  static DatabaseService get instance => _instance;

  // رفع نسخة القاعدة لتنفيذ ترقية حقيقية (حتى لو تم مسح البيانات).
  // المستخدم طلب صراحة تعديل الداتا بيس بشكل جذري بدون حلول ترقيعية.
  static const int dbVersion = 7;

  /// اسم ملف قاعدة البيانات الجديد حتى لا يفتح DB القديمة
  static const String dbFileName = 'taam_spares_v7.db';

  // تعريف موحّد لـ stock_view (يُستخدم في الإنشاء والترقية) لتجنّب اختلاف النسخ.
  static const String _stockViewSql = '''
    CREATE VIEW IF NOT EXISTS stock_view AS
    WITH agg AS (
      SELECT
        department_id,
        item_name_key,
        item_code_key,
        unit,
        SUM(delta_qty) AS qty
      FROM (
        SELECT
          idoc.department_id AS department_id,
          il.item_name_key   AS item_name_key,
          il.item_code_key   AS item_code_key,
          il.unit            AS unit,
          il.qty             AS delta_qty
        FROM incoming_lines il
        JOIN incoming_docs idoc ON idoc.id = il.doc_id

        UNION ALL

        SELECT
          odoc.department_id AS department_id,
          ol.item_name_key   AS item_name_key,
          ol.item_code_key   AS item_code_key,
          ol.unit            AS unit,
          -ol.qty            AS delta_qty
        FROM outgoing_lines ol
        JOIN outgoing_docs odoc ON odoc.id = ol.doc_id
      )
      GROUP BY department_id, item_name_key, item_code_key, unit
    ),
    ranked AS (
      SELECT
        mv.department_id,
        mv.item_name_key,
        mv.item_code_key,
        mv.unit,
        mv.item_name,
        mv.item_code,
        mv.equipment,
        mv.equipment_no,
        mv.driver,
        mv.line_date,
        mv.notes,
        ROW_NUMBER() OVER (
          PARTITION BY mv.department_id, mv.item_name_key, mv.item_code_key, mv.unit
          ORDER BY mv.line_date DESC, mv.line_id DESC
        ) AS rn
      FROM movements_view mv
    )
    SELECT
      a.department_id,
      d.name AS department_name,
      r.item_name,
      r.item_code,
      a.item_code_key,
      a.item_name_key,
      a.unit,
      a.qty,
      r.equipment,
      r.equipment_no,
      r.driver,
      r.line_date,
      r.notes,
      r.line_date AS last_movement_at
    FROM agg a
    JOIN departments d ON d.id = a.department_id
    LEFT JOIN ranked r
      ON r.department_id = a.department_id
      AND r.item_name_key = a.item_name_key
      AND r.unit = a.unit
      AND r.item_code_key IS a.item_code_key
      AND r.rn = 1
  ''';


  // ===== Settings keys =====
  static const String backupFolderKey = 'backup_folder';

  static const String autoBackupEnabledKey = 'auto_backup_enabled';
  static const String autoBackupFolderKey = 'auto_backup_folder';
  static const String autoBackupEveryHoursKey = 'auto_backup_every_hours';

  // Auto backup #2 (second separate schedule)
  static const String autoBackup2EnabledKey = 'auto_backup2_enabled';
  static const String autoBackup2FolderKey = 'auto_backup2_folder';
  static const String autoBackup2EveryHoursKey = 'auto_backup2_every_hours';

  // ===== Hint files (outside DB) =====
  static const String _backupFolderHintFileName = 'backup_folder_hint.txt';
  static const String _autoBackupFolderHintFileName = 'auto_backup_folder_hint.txt';
  static const String _autoBackup2FolderHintFileName = 'auto_backup2_folder_hint.txt';

  static const String _walSuffix = '-wal';
  static const String _shmSuffix = '-shm';

  String? _dbPath;
  bool _isOpen = false;

  Database? _db;
  Database get db {
    final v = _db;
    if (v == null) {
      throw StateError('Database is not initialized. Call init() first.');
    }
    return v;
  }

  // ===== Auto backup runtime state (optional for UI display) =====
  Timer? _autoBackupTimer;
  bool _autoBackupRunning = false;

  Timer? _autoBackup2Timer;
  bool _autoBackup2Running = false;

  DateTime? autoBackupNextRunAt;
  DateTime? autoBackupLastRunAt;
  String? autoBackupLastBackupPath;
  String? autoBackupLastError;

  DateTime? autoBackup2NextRunAt;
  DateTime? autoBackup2LastRunAt;
  String? autoBackup2LastBackupPath;
  String? autoBackup2LastError;

  bool recoveredFromBackupOnInit = false;
  String? recoveredFromBackupPathOnInit;

  Future<void> init() async {
    if (_isOpen) return;
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    final dir = await getApplicationSupportDirectory();
    final dbPath = p.join(dir.path, dbFileName);
    _dbPath = dbPath;

    // محاولة فتح الداتا بيس، وإذا فشل بسبب تلف/قفل/إطفاء مفاجئ نحاول الاسترجاع.
    try {
      await _openDatabaseInternal(dbPath);
    } catch (_) {
      await _attemptRecoveryOnInit(dbPath);
      await _openDatabaseInternal(dbPath);
    }

    await _ensureSchemaCompat();

    // تطبيق إعدادات الأمان (WAL + FULL)
    await _applySafetyPragmas();

    // فحص سريع للسلامة. إذا فشل نحاول استرجاع آخر نسخة.
    final ok = await _quickCheckOk();
    if (!ok) {
      await close();
      await _attemptRecoveryOnInit(dbPath);
      await _openDatabaseInternal(dbPath);
      await _applySafetyPragmas();
    }

    // تشغيل النسخ التلقائي حسب الإعدادات
    await restartAutoBackupTimer(forceRestart: true);
    await restartAutoBackup2Timer(forceRestart: true);
  }

  Future<void> _openDatabaseInternal(String dbPath) async {
    _db = await databaseFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: dbVersion,
        onCreate: (db, v) async {
          await _createAll(db);
        },
        onUpgrade: (db, oldV, newV) async {
          // حسب طلب المستخدم: حذف القديم نهائيًا عند الترقية.
          // نعيد إنشاء الجداول من الصفر.
          await _dropAll(db);
          await _createAll(db);
        },
      ),
    );
    _isOpen = true;
  }

  Future<void> _applySafetyPragmas() async {
    if (!_isOpen) return;

    // ملاحظة: هذه الأوامر تُطبّق على كل فتح للقاعدة (مو فقط onCreate).
    await db.execute('PRAGMA foreign_keys = ON');

    // WAL يزيد تحمل الانطفاء المفاجئ ويقلل فرص التلف.
    await db.rawQuery('PRAGMA journal_mode = WAL');

    // أعلى أمان للكتابة على القرص (أبطأ قليلًا لكنه الأنسب لحالة الكهرباء).
    await db.rawQuery('PRAGMA synchronous = FULL');

    // تجنب خطأ database is locked عند عمليات كثيرة.
    await db.execute('PRAGMA busy_timeout = 5000');
  }


  Future<void> _ensureSchemaCompat() async {
    // لا نرفع نسخة قاعدة البيانات حتى لا نحذف بيانات المستخدم (لأن onUpgrade يحذف كل شيء).
    // بدلًا من ذلك: نضيف الأعمدة/الفهارس/الـ Views الناقصة بشكل ترقية حقيقية عند التشغيل.

    // أعمدة مطلوبة
    await _ensureColumnExists('incoming_docs', 'doc_no', 'INTEGER');
    await _ensureColumnExists('outgoing_docs', 'doc_no', 'INTEGER');

    await _ensureColumnExists('outgoing_docs', 'receiver', 'TEXT');
    await _ensureColumnExists('outgoing_docs', 'address', 'TEXT');
    await _ensureColumnExists('outgoing_docs', 'work_supervisor', 'TEXT');

    await _ensureColumnExists('items', 'name_key', 'TEXT');

    await _ensureColumnExists('incoming_lines', 'item_name_key', 'TEXT');
    await _ensureColumnExists('incoming_lines', 'item_code_key', 'TEXT');
    await _ensureColumnExists('incoming_lines', 'item_code_display', 'TEXT');

    await _ensureColumnExists('outgoing_lines', 'item_name_key', 'TEXT');
    await _ensureColumnExists('outgoing_lines', 'item_code_key', 'TEXT');
    await _ensureColumnExists('outgoing_lines', 'item_code_display', 'TEXT');

    // تعبئة المفاتيح + إزالة التكرارات (خصوصاً items)
    await _backfillNameKeys();

    // فهارس (بعد الـ backfill)
    await _ensureIndex(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_items_name_key ON items(name_key)',
    );

    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_in_lines_doc ON incoming_lines(doc_id)',
    );
    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_out_lines_doc ON outgoing_lines(doc_id)',
    );

    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_in_lines_name_key ON incoming_lines(item_name_key)',
    );
    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_out_lines_name_key ON outgoing_lines(item_name_key)',
    );

    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_in_lines_code_key ON incoming_lines(item_code_key)',
    );
    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_out_lines_code_key ON outgoing_lines(item_code_key)',
    );

    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_in_docs_dept ON incoming_docs(department_id)',
    );
    await _ensureIndex(
      'CREATE INDEX IF NOT EXISTS idx_out_docs_dept ON outgoing_docs(department_id)',
    );

    // ترقيم متسلسل لكل قسم حسب doc_no
    await _ensureIndex(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_in_docs_dept_docno ON incoming_docs(department_id, doc_no)',
    );
    await _ensureIndex(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_out_docs_dept_docno ON outgoing_docs(department_id, doc_no)',
    );

    // إعادة إنشاء الـ Views لضمان اعتمادها على الأعمدة الجديدة
    await _recreateMovementsView();
    await _recreateStockView();
  }

  Future<bool> _tableExists(String table) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=? LIMIT 1",
      [table],
    );
    return rows.isNotEmpty;
  }

  Future<void> _ensureColumnExists(
    String table,
    String column,
    String typeSql,
  ) async {
    if (!await _tableExists(table)) return;

    final rows = await db.rawQuery('PRAGMA table_info($table)');
    final exists = rows.any(
      (r) =>
          (r['name']?.toString() ?? '').toLowerCase() ==
          column.toLowerCase(),
    );
    if (exists) return;

    await db.execute('ALTER TABLE $table ADD COLUMN $column $typeSql');
  }

  Future<void> _ensureIndex(String sql) async {
    await db.execute(sql);
  }


  Future<void> _recreateMovementsView() async {
    try {
      await db.execute('DROP VIEW IF EXISTS movements_view');
    } catch (_) {
      // ignore
    }

    await db.execute('''
      CREATE VIEW IF NOT EXISTS movements_view AS
      SELECT
        'incoming' AS movement_type,
        d.id       AS department_id,
        d.name     AS department_name,
        il.id      AS line_id,
        idoc.id    AS doc_id,
        il.item_name AS item_name,
        il.item_name_key AS item_name_key,
        il.item_code_display AS item_code,
        il.item_code_key     AS item_code_key,
        il.qty       AS qty,
        il.unit      AS unit,
        il.equipment AS equipment,
        il.equipment_no AS equipment_no,
        il.driver    AS driver,
        il.line_date AS line_date,
        NULL         AS receiver,
        NULL         AS address,
        il.notes     AS notes
      FROM incoming_lines il
      JOIN incoming_docs idoc ON idoc.id = il.doc_id
      JOIN departments d ON d.id = idoc.department_id

      UNION ALL

      SELECT
        'outgoing' AS movement_type,
        d.id       AS department_id,
        d.name     AS department_name,
        ol.id      AS line_id,
        odoc.id    AS doc_id,
        ol.item_name AS item_name,
        ol.item_name_key AS item_name_key,
        ol.item_code_display AS item_code,
        ol.item_code_key     AS item_code_key,
        ol.qty       AS qty,
        ol.unit      AS unit,
        ol.equipment AS equipment,
        ol.equipment_no AS equipment_no,
        ol.driver    AS driver,
        ol.line_date AS line_date,
        odoc.receiver AS receiver,
        odoc.address  AS address,
        ol.notes     AS notes
      FROM outgoing_lines ol
      JOIN outgoing_docs odoc ON odoc.id = ol.doc_id
      JOIN departments d ON d.id = odoc.department_id
    ''');
  }



String _normalizeNameKey(String? raw) {
  final s = (raw ?? '').trim();
  if (s.isEmpty) return '';
  final compactSpaces = s.replaceAll(RegExp(r'\s+'), ' ');
  return compactSpaces.toLowerCase();
}

  Future<void> _backfillNameKeys() async {
  if (!_isOpen) return;

  await _backfillItemsNameKey();
  await _backfillLinesNameKey('incoming_lines');
  await _backfillLinesNameKey('outgoing_lines');
}

  Future<void> _backfillItemsNameKey() async {
  try {
    final rows = await db.query(
      'items',
      columns: ['id', 'name', 'name_key'],
      orderBy: 'id ASC',
    );

    final keepByKey = <String, int>{};

    for (final r in rows) {
      final id = (r['id'] as num?)?.toInt();
      if (id == null) continue;

      final name = r['name']?.toString() ?? '';
      final key = _normalizeNameKey(name);
      if (key.isEmpty) continue;

      final keptId = keepByKey[key];
      if (keptId == null) {
        keepByKey[key] = id;
        await db.update(
          'items',
          {'name_key': key},
          where: 'id = ?',
          whereArgs: [id],
        );
      } else {
        final disambiguated = '${key}__dup$id';
        await db.update(
          'items',
          {'name_key': disambiguated},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
  } catch (_) {
    // ignore
  }
}

  Future<void> _backfillLinesNameKey(String table) async {
  try {
    final rows = await db.query(
      table,
      columns: ['id', 'item_name', 'item_name_key'],
      orderBy: 'id ASC',
    );

    for (final r in rows) {
      final id = (r['id'] as num?)?.toInt();
      if (id == null) continue;

      final name = r['item_name']?.toString() ?? '';
      final key = _normalizeNameKey(name);
      if (key.isEmpty) continue;

      final existing = (r['item_name_key']?.toString() ?? '').trim();
      if (existing == key) continue;

      await db.update(
        table,
        {'item_name_key': key},
        where: 'id = ?',
        whereArgs: [id],
      );
    }
  } catch (_) {
    // ignore
  }
}

  Future<void> _recreateStockView() async {
  try {
    await db.execute('DROP VIEW IF EXISTS stock_view');
  } catch (_) {
    // ignore
  }

  await db.execute(_stockViewSql);
}

  Future<String> getDbPath() async {
    if (_dbPath != null && _dbPath!.trim().isNotEmpty) return _dbPath!;
    final dir = await getApplicationSupportDirectory();
    _dbPath = p.join(dir.path, dbFileName);
    return _dbPath!;
  }

  Future<void> close() async {
    await stopAutoBackupTimer();
    await stopAutoBackup2Timer();
    if (!_isOpen) return;
    await db.close();
    _db = null;
    _isOpen = false;
  }

  // =========================
  // Recovery & Checks
  // =========================

  Future<bool> _quickCheckOk() async {
    try {
      final rows = await db.rawQuery('PRAGMA quick_check(1)');
      final v = _singleValue(rows)?.toString().toLowerCase().trim();
      return v == 'ok';
    } catch (_) {
      return false;
    }
  }

  Future<void> _attemptRecoveryOnInit(String dbPath) async {
    // نحاول من آخر نسخة موجودة من:
    // - مجلد النسخ اليدوي
    // - مجلد النسخ التلقائي
    final latest = await _findLatestBackupCandidate();
    if (latest == null) return;

    // احتفظ بالملف التالف إن وجد
    final corrupt = File(dbPath);
    if (await corrupt.exists()) {
      final ts = DateTime.now();
      final stamp =
          '${ts.year}${ts.month.toString().padLeft(2, '0')}${ts.day.toString().padLeft(2, '0')}_'
          '${ts.hour.toString().padLeft(2, '0')}${ts.minute.toString().padLeft(2, '0')}${ts.second.toString().padLeft(2, '0')}';
      final keepPath = p.join(corrupt.parent.path, 'corrupt_$stamp.db');
      try {
        await corrupt.rename(keepPath);
      } catch (_) {
        // إذا فشل rename (مقفل مثلاً) نتجاهل.
      }
      await _deleteWalShm(dbPath);
    }

    await _copyFile(latest.path, dbPath);

    recoveredFromBackupOnInit = true;
    recoveredFromBackupPathOnInit = latest.path;
  }

  Future<File?> _findLatestBackupCandidate() async {
    final folders = <String>[];

    final safe = await loadBackupFolderHint();
    final auto = await loadAutoBackupFolderHint();
    final auto2 = await loadAutoBackup2FolderHint();

    if (safe != null && safe.trim().isNotEmpty) folders.add(safe.trim());
    if (auto != null && auto.trim().isNotEmpty) folders.add(auto.trim());
    if (auto2 != null && auto2.trim().isNotEmpty) folders.add(auto2.trim());

    File? best;
    DateTime? bestTime;

    for (final folder in folders) {
      final dir = Directory(folder);
      if (!await dir.exists()) continue;

      final files = dir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.db'))
          .toList();

      for (final f in files) {
        try {
          final st = f.statSync();
          if (bestTime == null || st.modified.isAfter(bestTime!)) {
            bestTime = st.modified;
            best = f;
          }
        } catch (_) {
          // ignore
        }
      }
    }

    // تأكد من سلامة النسخة المختارة قبل الاسترجاع
    if (best != null) {
      final ok = await _integrityCheckFile(best.path);
      if (!ok) return null;
    }

    return best;
  }

  // =========================
  // Backup folders hints (outside DB)
  // =========================

  Future<String?> loadBackupFolderHint() async {
    return _loadHintFile(_backupFolderHintFileName);
  }

  Future<String?> loadAutoBackupFolderHint() async {
    return _loadHintFile(_autoBackupFolderHintFileName);
  }

  Future<String?> loadAutoBackup2FolderHint() async {
    return _loadHintFile(_autoBackup2FolderHintFileName);
  }

  Future<void> saveBackupFolderHint(String folder) async {
    await _saveHintFile(_backupFolderHintFileName, folder);
  }

  Future<void> saveAutoBackupFolderHint(String folder) async {
    await _saveHintFile(_autoBackupFolderHintFileName, folder);
  }

  Future<void> saveAutoBackup2FolderHint(String folder) async {
    await _saveHintFile(_autoBackup2FolderHintFileName, folder);
  }

  Future<String?> _loadHintFile(String name) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File(p.join(dir.path, name));
      if (!await f.exists()) return null;
      final s = (await f.readAsString()).trim();
      return s.isEmpty ? null : s;
    } catch (_) {
      return null;
    }
  }

  Future<void> _saveHintFile(String name, String value) async {
    try {
      final dir = await getApplicationSupportDirectory();
      final f = File(p.join(dir.path, name));
      await f.writeAsString(value.trim(), flush: true);
    } catch (_) {
      // ignore
    }
  }

  // =========================
  // Settings helpers
  // =========================

  Future<String?> _getSettingValue(String key) async {
    final rows = await db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    return rows.isEmpty ? null : (rows.first['value'] as String?);
  }

  Future<void> _setSettingValue(String key, String? value) async {
    if (value == null || value.trim().isEmpty) {
      await db.delete('settings', where: 'key = ?', whereArgs: [key]);
      return;
    }
    await db.rawInsert(
      'INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)',
      [key, value.trim()],
    );
  }

  // =========================
  // Safe backup & restore
  // =========================

  /// إنشاء نسخة احتياطية "آمنة" داخل مجلد معين.
  /// - تُنشأ أولاً كملف مؤقت ثم يتم فحصها بـ integrity_check ثم Rename.
  /// - `isAuto=true` يجعل اسم الملف يبدأ بـ auto_backup بدل backup.
  Future<String> createSafeBackupInFolder(
    String folder, {
    bool isAuto = false,
    int autoSlot = 1,
  }) async {
    if (!_isOpen) {
      throw StateError('Database is not open.');
    }

    final dir = Directory(folder);
    await dir.create(recursive: true);

    // نحاول تقليل WAL قبل النسخ (اختياري لكنه مفيد).
    try {
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');
    } catch (_) {
      // ignore
    }

    final ts = DateTime.now();
    final stamp =
        '${ts.year}${ts.month.toString().padLeft(2, '0')}${ts.day.toString().padLeft(2, '0')}_'
        '${ts.hour.toString().padLeft(2, '0')}${ts.minute.toString().padLeft(2, '0')}${ts.second.toString().padLeft(2, '0')}';

    final prefix = isAuto
        ? (autoSlot == 2 ? 'auto2_backup' : 'auto_backup')
        : 'backup';
    final tmpPath = p.join(folder, '${prefix}_$stamp.tmp');
    final finalPath = p.join(folder, '${prefix}_$stamp.db');

    // VACUUM INTO ينشئ نسخة متسقة حتى لو القاعدة تعمل.
    _assertVacuumIntoSafePath(tmpPath);
    await db.execute("VACUUM INTO '$tmpPath'");

    final ok = await _integrityCheckFile(tmpPath);
    if (!ok) {
      try {
        await File(tmpPath).delete();
      } catch (_) {
        // ignore
      }
      throw StateError('فشل فحص سلامة النسخة الاحتياطية.');
    }

    // Rename داخل نفس المجلد (عملية شبه ذرّية على نفس الـ filesystem).
    await File(tmpPath).rename(finalPath);

    // حفظ تلميح المجلد خارج قاعدة البيانات
    if (isAuto) {
      if (autoSlot == 2) {
        await saveAutoBackup2FolderHint(folder);
      } else {
        await saveAutoBackupFolderHint(folder);
      }
    } else {
      await saveBackupFolderHint(folder);
    }

    return finalPath;
  }

  /// استعادة نسخة احتياطية (db فقط) واستبدال القاعدة الحالية.
  /// يقوم بإغلاق الاتصال وحذف WAL/SHM ثم نسخ ملف النسخة إلى مسار قاعدة البيانات.
  Future<void> restoreFromBackup(String backupFilePath) async {
    final dstDbPath = await getDbPath();

    await close();

    await _deleteWalShm(dstDbPath);
    await _copyFile(backupFilePath, dstDbPath);

    // إعادة فتح قاعدة البيانات بعد الاستعادة.
    await init();
  }

  Future<void> _deleteWalShm(String baseDbPath) async {
    try {
      final wal = File('$baseDbPath$_walSuffix');
      if (await wal.exists()) await wal.delete();
    } catch (_) {}
    try {
      final shm = File('$baseDbPath$_shmSuffix');
      if (await shm.exists()) await shm.delete();
    } catch (_) {}
  }

  Future<void> _copyFile(String from, String to) async {
    final src = File(from);
    final dst = File(to);
    await dst.parent.create(recursive: true);
    await dst.writeAsBytes(await src.readAsBytes(), flush: true);
  }

  Future<bool> _integrityCheckFile(String dbFilePath) async {
    try {
      final tmpDb = await databaseFactory.openDatabase(dbFilePath);

      // تأكيد نمط السجل قبل الفحص (خصوصاً لملفات منشأة عبر VACUUM INTO).
      try {
        await tmpDb.rawQuery('PRAGMA journal_mode = WAL');
      } catch (_) {
        // ignore
      }

      final rows = await tmpDb.rawQuery('PRAGMA integrity_check');
      final fk = await tmpDb.rawQuery('PRAGMA foreign_key_check');
      await tmpDb.close();

      final v = _singleValue(rows)?.toString().toLowerCase().trim();
      return v == 'ok' && fk.isEmpty;
    } catch (_) {
      return false;
    }
  }

  // =========================
  // Auto Backup (separate)
  // =========================

  /// حفظ إعدادات النسخ التلقائي (منفصل عن النسخ اليدوي).
  Future<void> saveAutoBackupConfig({
    required bool enabled,
    required String? folder,
    required int everyHours,
  }) async {
    await _setSettingValue(autoBackupEnabledKey, enabled ? '1' : '0');
    await _setSettingValue(autoBackupFolderKey, folder);
    await _setSettingValue(autoBackupEveryHoursKey, everyHours.toString());

    if (folder != null && folder.trim().isNotEmpty) {
      await saveAutoBackupFolderHint(folder.trim());
    }

    await restartAutoBackupTimer(forceRestart: true);
  }

  /// حفظ إعدادات النسخ التلقائي #2 (منفصل عن النسخ اليدوي وعن التلقائي #1).
  Future<void> saveAutoBackup2Config({
    required bool enabled,
    required String? folder,
    required int everyHours,
  }) async {
    await _setSettingValue(autoBackup2EnabledKey, enabled ? '1' : '0');
    await _setSettingValue(autoBackup2FolderKey, folder);
    await _setSettingValue(autoBackup2EveryHoursKey, everyHours.toString());

    if (folder != null && folder.trim().isNotEmpty) {
      await saveAutoBackup2FolderHint(folder.trim());
    }

    await restartAutoBackup2Timer(forceRestart: true);
  }

  Future<AutoBackupConfig> loadAutoBackupConfig() async {
    final enabledRaw = (await _getSettingValue(autoBackupEnabledKey))?.trim();
    final folder = (await _getSettingValue(autoBackupFolderKey))?.trim();
    final hoursRaw = (await _getSettingValue(autoBackupEveryHoursKey))?.trim();

    final enabled = enabledRaw == '1';
    final hours = int.tryParse(hoursRaw ?? '') ?? 6;

    return AutoBackupConfig(
      enabled: enabled,
      folder: (folder == null || folder.isEmpty) ? null : folder,
      everyHours: hours <= 0 ? 6 : hours,
    );
  }

  Future<AutoBackupConfig> loadAutoBackup2Config() async {
    final enabledRaw = (await _getSettingValue(autoBackup2EnabledKey))?.trim();
    final folder = (await _getSettingValue(autoBackup2FolderKey))?.trim();
    final hoursRaw = (await _getSettingValue(autoBackup2EveryHoursKey))?.trim();

    final enabled = enabledRaw == '1';
    final hours = int.tryParse(hoursRaw ?? '') ?? 12;

    return AutoBackupConfig(
      enabled: enabled,
      folder: (folder == null || folder.isEmpty) ? null : folder,
      everyHours: hours <= 0 ? 12 : hours,
    );
  }

  Future<void> restartAutoBackupTimer({bool forceRestart = false}) async {
    if (!_isOpen) return;

    final cfg = await loadAutoBackupConfig();

    if (!forceRestart && _autoBackupTimer?.isActive == true) {
      return;
    }

    await stopAutoBackupTimer();

    if (!cfg.enabled) return;

    final folder = cfg.folder ?? (await loadAutoBackupFolderHint());
    if (folder == null || folder.trim().isEmpty) return;

    final hours = cfg.everyHours <= 0 ? 6 : cfg.everyHours;
    final interval = Duration(hours: hours);

    autoBackupLastError = null;
    autoBackupNextRunAt = DateTime.now().add(interval);

    _autoBackupTimer = Timer.periodic(interval, (_) async {
      autoBackupNextRunAt = DateTime.now().add(interval);
      await _runAutoBackupOnce(folder.trim());
    });
  }

  Future<void> restartAutoBackup2Timer({bool forceRestart = false}) async {
    if (!_isOpen) return;

    final cfg = await loadAutoBackup2Config();

    if (!forceRestart && _autoBackup2Timer?.isActive == true) {
      return;
    }

    await stopAutoBackup2Timer();

    if (!cfg.enabled) return;

    final folder = cfg.folder ?? (await loadAutoBackup2FolderHint());
    if (folder == null || folder.trim().isEmpty) return;

    final hours = cfg.everyHours <= 0 ? 12 : cfg.everyHours;
    final interval = Duration(hours: hours);

    autoBackup2LastError = null;
    autoBackup2NextRunAt = DateTime.now().add(interval);

    _autoBackup2Timer = Timer.periodic(interval, (_) async {
      autoBackup2NextRunAt = DateTime.now().add(interval);
      await _runAutoBackup2Once(folder.trim());
    });
  }

  Future<void> stopAutoBackupTimer() async {
    _autoBackupTimer?.cancel();
    _autoBackupTimer = null;
    autoBackupNextRunAt = null;
  }

  Future<void> stopAutoBackup2Timer() async {
    _autoBackup2Timer?.cancel();
    _autoBackup2Timer = null;
    autoBackup2NextRunAt = null;
  }

  Future<void> _runAutoBackupOnce(String folder) async {
    if (_autoBackupRunning || !_isOpen) return;
    _autoBackupRunning = true;
    try {
      final created = await createSafeBackupInFolder(folder, isAuto: true, autoSlot: 1);
      autoBackupLastRunAt = DateTime.now();
      autoBackupLastBackupPath = created;
      autoBackupLastError = null;
    } catch (e) {
      autoBackupLastError = e.toString();
    } finally {
      _autoBackupRunning = false;
    }
  }

  Future<void> _runAutoBackup2Once(String folder) async {
    if (_autoBackup2Running || !_isOpen) return;
    _autoBackup2Running = true;
    try {
      final created = await createSafeBackupInFolder(folder, isAuto: true, autoSlot: 2);
      autoBackup2LastRunAt = DateTime.now();
      autoBackup2LastBackupPath = created;
      autoBackup2LastError = null;
    } catch (e) {
      autoBackup2LastError = e.toString();
    } finally {
      _autoBackup2Running = false;
    }
  }

  // =========================
  // Schema
  // =========================

  Future<void> _dropAll(Database db) async {
    // Views
    await db.execute('DROP VIEW IF EXISTS stock_view');
    await db.execute('DROP VIEW IF EXISTS movements_view');

    // Tables
    await db.execute('DROP TABLE IF EXISTS outgoing_lines');
    await db.execute('DROP TABLE IF EXISTS outgoing_docs');
    await db.execute('DROP TABLE IF EXISTS incoming_lines');
    await db.execute('DROP TABLE IF EXISTS incoming_docs');
    await db.execute('DROP TABLE IF EXISTS items');
    await db.execute('DROP TABLE IF EXISTS departments');
    await db.execute('DROP TABLE IF EXISTS settings');
  }

  Future<void> _createAll(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS settings (
        key   TEXT PRIMARY KEY,
        value TEXT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS departments (
        id   INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS items (
        id       INTEGER PRIMARY KEY AUTOINCREMENT,
        name     TEXT NOT NULL,
        name_key TEXT NOT NULL UNIQUE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS incoming_docs (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        doc_no        INTEGER,
        department_id INTEGER NOT NULL,
        created_at    INTEGER NOT NULL,
        notes         TEXT,
        FOREIGN KEY(department_id) REFERENCES departments(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS incoming_lines (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        doc_id       INTEGER NOT NULL,
        item_name      TEXT NOT NULL,
        item_name_key  TEXT NOT NULL,
        item_code_key     TEXT,
        item_code_display TEXT,
        qty          REAL NOT NULL CHECK(qty > 0),
        unit         TEXT NOT NULL,
        equipment    TEXT,
        equipment_no TEXT,
        driver       TEXT,
        line_date    INTEGER NOT NULL,
        notes        TEXT,
        FOREIGN KEY(doc_id) REFERENCES incoming_docs(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS outgoing_docs (
        id            INTEGER PRIMARY KEY AUTOINCREMENT,
        doc_no        INTEGER,
        department_id INTEGER NOT NULL,
        created_at    INTEGER NOT NULL,
        receiver      TEXT,
        address       TEXT,
        work_supervisor TEXT,
        notes         TEXT,
        FOREIGN KEY(department_id) REFERENCES departments(id) ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS outgoing_lines (
        id           INTEGER PRIMARY KEY AUTOINCREMENT,
        doc_id       INTEGER NOT NULL,
        item_name      TEXT NOT NULL,
        item_name_key  TEXT NOT NULL,
        item_code_key     TEXT,
        item_code_display TEXT,
        qty          REAL NOT NULL CHECK(qty > 0),
        unit         TEXT NOT NULL,
        equipment    TEXT,
        equipment_no TEXT,
        driver       TEXT,
        line_date    INTEGER NOT NULL,
        notes        TEXT,
        FOREIGN KEY(doc_id) REFERENCES outgoing_docs(id) ON DELETE CASCADE
      )
    ''');

    await db.execute('CREATE INDEX IF NOT EXISTS idx_in_lines_doc ON incoming_lines(doc_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_out_lines_doc ON outgoing_lines(doc_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_in_lines_code_key ON incoming_lines(item_code_key)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_in_lines_name_key ON incoming_lines(item_name_key)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_out_lines_code_key ON outgoing_lines(item_code_key)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_out_lines_name_key ON outgoing_lines(item_name_key)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_in_docs_dept ON incoming_docs(department_id)');
    await db.execute('CREATE INDEX IF NOT EXISTS idx_out_docs_dept ON outgoing_docs(department_id)');

    // ترقيم متسلسل لكل قسم (Incoming/Outgoing) حسب doc_no.
    // يسمح بـ NULL للوصولات الفارغة (Draft) قبل إضافة أول مادة.
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_in_docs_dept_docno ON incoming_docs(department_id, doc_no)'
    );
    await db.execute(
      'CREATE UNIQUE INDEX IF NOT EXISTS idx_out_docs_dept_docno ON outgoing_docs(department_id, doc_no)'
    );

    // ==============
    // Views
    // ==============

    // movements_view: اتحاد الوارد والصادر لكل مشروع
    await db.execute('''
      CREATE VIEW IF NOT EXISTS movements_view AS
      SELECT
        'incoming' AS movement_type,
        d.id       AS department_id,
        d.name     AS department_name,
        il.id      AS line_id,
        idoc.id    AS doc_id,
        il.item_name AS item_name,
        il.item_name_key AS item_name_key,
        il.item_code_display AS item_code,
        il.item_code_key     AS item_code_key,
        il.qty       AS qty,
        il.unit      AS unit,
        il.equipment AS equipment,
        il.equipment_no AS equipment_no,
        il.driver    AS driver,
        il.line_date AS line_date,
        NULL         AS receiver,
        NULL         AS address,
        il.notes     AS notes
      FROM incoming_lines il
      JOIN incoming_docs idoc ON idoc.id = il.doc_id
      JOIN departments d ON d.id = idoc.department_id

      UNION ALL

      SELECT
        'outgoing' AS movement_type,
        d.id       AS department_id,
        d.name     AS department_name,
        ol.id      AS line_id,
        odoc.id    AS doc_id,
        ol.item_name AS item_name,
        ol.item_name_key AS item_name_key,
        ol.item_code_display AS item_code,
        ol.item_code_key     AS item_code_key,
        ol.qty       AS qty,
        ol.unit      AS unit,
        ol.equipment AS equipment,
        ol.equipment_no AS equipment_no,
        ol.driver    AS driver,
        ol.line_date AS line_date,
        odoc.receiver AS receiver,
        odoc.address  AS address,
        ol.notes     AS notes
      FROM outgoing_lines ol
      JOIN outgoing_docs odoc ON odoc.id = ol.doc_id
      JOIN departments d ON d.id = odoc.department_id
    ''');

    // stock_view: رصيد لكل مشروع + بيانات آخر حركة
    await db.execute(_stockViewSql);

    ;

    // Seed: department أول حتى التطبيق يشتغل مباشرة (اختياري)
    // لا نضيف شيء اجباري هنا.
  }

  void _assertVacuumIntoSafePath(String path) {
    // VACUUM INTO لا يدعم bind parameters، لذلك نمنع الرموز التي تكسر SQL.
    if (path.contains("'") || path.contains('"') || path.contains(';') || path.contains('\n') || path.contains('\r')) {
      throw ArgumentError('مسار النسخة الاحتياطية يحتوي على رموز غير مسموحة.');
    }
  }

  String _sqlEscape(String s) => s.replaceAll("'", "''");

  static Object? _singleValue(List<Map<String, Object?>> rows) {
    if (rows.isEmpty) return null;
    final first = rows.first;
    if (first.isEmpty) return null;
    return first.values.first;
  }
}

class AutoBackupConfig {
  const AutoBackupConfig({
    required this.enabled,
    required this.folder,
    required this.everyHours,
  });

  final bool enabled;
  final String? folder;
  final int everyHours;
}
