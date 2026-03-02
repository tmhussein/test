// lib/features/backup/presentation/backup_screen.dart
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;

import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/widgets/action_text_button.dart';
import 'package:taam_warehouse/database/database_service.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  bool _loading = true;

  // النسخ اليدوي (آمن)
  String? _safeFolder;
  List<File> _safeFiles = const [];

  // النسخ التلقائي (منفصل)
  bool _autoEnabled = false;
  String? _autoFolder;
  int _autoEveryHours = 6;
  List<File> _autoFiles = const [];

  // النسخ التلقائي #2 (منفصل)
  bool _auto2Enabled = false;
  String? _auto2Folder;
  int _auto2EveryHours = 12;
  List<File> _auto2Files = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final svc = DatabaseService.instance;

    // مجلد النسخ اليدوي
    final safe = (await svc.db.query(
      'settings',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: const [DatabaseService.backupFolderKey],
      limit: 1,
    ));
    _safeFolder = safe.isEmpty ? null : (safe.first['value'] as String?);
    _safeFolder ??= await svc.loadBackupFolderHint();

    // إعدادات النسخ التلقائي
    final cfg = await svc.loadAutoBackupConfig();
    _autoEnabled = cfg.enabled;
    _autoEveryHours = cfg.everyHours;
    _autoFolder = cfg.folder ?? await svc.loadAutoBackupFolderHint();

    // إعدادات النسخ التلقائي #2
    final cfg2 = await svc.loadAutoBackup2Config();
    _auto2Enabled = cfg2.enabled;
    _auto2EveryHours = cfg2.everyHours;
    _auto2Folder = cfg2.folder ?? await svc.loadAutoBackup2FolderHint();

    await _loadFiles();

    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _loadFiles() async {
    _safeFiles = await _listDbFiles(_safeFolder);
    _autoFiles = await _listDbFiles(_autoFolder);
    _auto2Files = await _listDbFiles(_auto2Folder);
  }

  Future<List<File>> _listDbFiles(String? folder) async {
    final f = folder?.trim();
    if (f == null || f.isEmpty) return const [];
    final dir = Directory(f);
    if (!await dir.exists()) return const [];

    final list = dir
        .listSync()
        .whereType<File>()
        .where((x) => x.path.toLowerCase().endsWith('.db'))
        .toList()
      ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));

    return list;
  }

  // =========================
  // Safe (manual) backup
  // =========================

  Future<void> _chooseSafeFolder() async {
    final selected = await FilePicker.platform.getDirectoryPath();
    if (selected == null || selected.trim().isEmpty) return;

    final svc = DatabaseService.instance;

    await svc.db.rawInsert(
      'INSERT OR REPLACE INTO settings(key, value) VALUES(?, ?)',
      [DatabaseService.backupFolderKey, selected],
    );
    await svc.saveBackupFolderHint(selected);

    _safeFolder = selected;
    await _loadFiles();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _createSafeBackup() async {
    final folder = _safeFolder?.trim();
    if (folder == null || folder.isEmpty) {
      await _chooseSafeFolder();
      return;
    }

    await DatabaseService.instance.createSafeBackupInFolder(folder);

    await _loadFiles();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.backupSafeCreatedSnack)),
    );
  }

  // =========================
  // Auto backup (separate)
  // =========================

  Future<void> _chooseAutoFolder() async {
    final selected = await FilePicker.platform.getDirectoryPath();
    if (selected == null || selected.trim().isEmpty) return;

    _autoFolder = selected;
    await DatabaseService.instance.saveAutoBackupFolderHint(selected);

    await _loadFiles();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _saveAutoConfig() async {
    final svc = DatabaseService.instance;

    await svc.saveAutoBackupConfig(
      enabled: _autoEnabled,
      folder: _autoFolder,
      everyHours: _autoEveryHours,
    );

    await _loadFiles();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.backupAutoSettingsSavedSnack)),
    );
  }

  Future<void> _runAutoBackupNow() async {
    final folder = _autoFolder?.trim();
    if (folder == null || folder.isEmpty) {
      await _chooseAutoFolder();
      return;
    }

    await DatabaseService.instance.createSafeBackupInFolder(folder, isAuto: true);

    await _loadFiles();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.backupAutoRunSnack)),
    );
  }

  // =========================
  // Auto backup #2 (separate)
  // =========================

  Future<void> _chooseAuto2Folder() async {
    final selected = await FilePicker.platform.getDirectoryPath();
    if (selected == null || selected.trim().isEmpty) return;

    _auto2Folder = selected;
    await DatabaseService.instance.saveAutoBackup2FolderHint(selected);

    await _loadFiles();
    if (!mounted) return;
    setState(() {});
  }

  Future<void> _saveAuto2Config() async {
    final svc = DatabaseService.instance;

    await svc.saveAutoBackup2Config(
      enabled: _auto2Enabled,
      folder: _auto2Folder,
      everyHours: _auto2EveryHours,
    );

    await _loadFiles();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.backupAutoSettingsSavedSnack)),
    );
  }

  Future<void> _runAuto2BackupNow() async {
    final folder = _auto2Folder?.trim();
    if (folder == null || folder.isEmpty) {
      await _chooseAuto2Folder();
      return;
    }

    await DatabaseService.instance.createSafeBackupInFolder(folder, isAuto: true, autoSlot: 2);

    await _loadFiles();
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.backupAutoRunSnack)),
    );
  }

  // =========================
  // Restore / delete
  // =========================

  Future<void> _pickAndRestoreBackup() async {
    final picked = await FilePicker.platform.pickFiles(
      dialogTitle: context.l10n.backupPickFileDialogTitle,
      type: FileType.custom,
      allowedExtensions: const ['db'],
    );

    if (picked == null || picked.files.isEmpty) return;
    final path = picked.files.single.path;
    if (path == null || path.trim().isEmpty) return;

    final file = File(path);
    if (!await file.exists()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.backupFileNotAccessibleSnack)),
      );
      return;
    }

    await _restoreBackup(file);
  }

  Future<void> _restoreBackup(File file) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.backupRestoreDialogTitle),
        content: Text(context.l10n.backupRestoreConfirm(file.path)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.actionClose),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.commonContinue),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await DatabaseService.instance.restoreFromBackup(file.path);

    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.backupRestoredTitle),
        content: Text(context.l10n.backupRestoredMsg),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.commonOk),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteBackup(File file) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.backupDeleteTitle),
        content: Text(context.l10n.backupDeleteQuestion(file.path)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.actionClose),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.actionDelete),
          ),
        ],
      ),
    );

    if (ok != true) return;

    await file.delete();
    await _loadFiles();
    if (!mounted) return;
    setState(() {});
  }

  // =========================
  // UI
  // =========================

  @override
  Widget build(BuildContext context) {
    final svc = DatabaseService.instance;

    String _fmtDt(DateTime? dt) => dt == null ? '-' : dt.toString();

    return Directionality(
      textDirection: Directionality.of(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.backupTitle),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.l10n.commonRefresh),
              ),
            ),
          ],
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(12),
                children: [
                  // =========================
                  // Manual safe backups (actions + list)
                  // =========================
                  _buildSafeBackupsCard(),
                  const SizedBox(height: 12),

                  // =========================
                  // Auto backup config card
                  // =========================
                  _buildAutoBackupCard(
                    title: context.l10n.backupAutoSeparate1,
                    folderLabel: context.l10n.backupAutoFolder1,
                    enabled: _autoEnabled,
                    onEnabledChanged: (v) => setState(() => _autoEnabled = v),
                    folder: _autoFolder,
                    onPickFolder: _chooseAutoFolder,
                    everyHours: _autoEveryHours,
                    onEveryHoursChanged: (v) => setState(() => _autoEveryHours = v),
                    onSave: _saveAutoConfig,
                    onRunNow: _runAutoBackupNow,
                    statusText: context.l10n.backupAutoStatus(
                      _fmtDt(svc.autoBackupLastRunAt),
                      _fmtDt(svc.autoBackupNextRunAt),
                    ),
                    lastError: svc.autoBackupLastError,
                  ),
                  const SizedBox(height: 12),

                  _buildAutoBackupCard(
                    title: context.l10n.backupAutoSeparate2,
                    folderLabel: context.l10n.backupAutoFolder2,
                    enabled: _auto2Enabled,
                    onEnabledChanged: (v) => setState(() => _auto2Enabled = v),
                    folder: _auto2Folder,
                    onPickFolder: _chooseAuto2Folder,
                    everyHours: _auto2EveryHours,
                    onEveryHoursChanged: (v) => setState(() => _auto2EveryHours = v),
                    onSave: _saveAuto2Config,
                    onRunNow: _runAuto2BackupNow,
                    statusText: context.l10n.backupAutoStatus(
                      _fmtDt(svc.autoBackup2LastRunAt),
                      _fmtDt(svc.autoBackup2NextRunAt),
                    ),
                    lastError: svc.autoBackup2LastError,
                  ),
                  const SizedBox(height: 12),

                  // =========================
                  // Auto backups list
                  // =========================
                  _buildFilesSection(
                    title: context.l10n.backupAutoCopiesTitle1,
                    files: _autoFiles,
                  ),

                  const SizedBox(height: 12),

                  _buildFilesSection(
                    title: context.l10n.backupAutoCopiesTitle2,
                    files: _auto2Files,
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildAutoBackupCard({
    required String title,
    required String folderLabel,
    required bool enabled,
    required ValueChanged<bool> onEnabledChanged,
    required String? folder,
    required VoidCallback onPickFolder,
    required int everyHours,
    required ValueChanged<int> onEveryHoursChanged,
    required VoidCallback onSave,
    required VoidCallback onRunNow,
    required String statusText,
    required String? lastError,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.schedule, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                Switch(
                  value: enabled,
                  onChanged: onEnabledChanged,
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: onPickFolder,
                  icon: const Icon(Icons.folder_open),
                  label: Text(folderLabel),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              folder == null || folder.trim().isEmpty
                  ? context.l10n.backupNoAutoFolder
                  : folder,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(context.l10n.backupEveryHours),
                const SizedBox(width: 8),
                SizedBox(
                  width: 120,
                  child: DropdownButtonFormField<int>(
                    value: everyHours,
                    items: const [
                      1,
                      2,
                      3,
                      4,
                      6,
                      8,
                      12,
                      24,
                    ]
                        .map(
                          (h) => DropdownMenuItem(
                            value: h,
                            child: Text('$h'),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      onEveryHoursChanged(v);
                    },
                  ),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: onSave,
                  icon: const Icon(Icons.save),
                  label: Text(context.l10n.actionSave),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: onRunNow,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(context.l10n.backupRunNow),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              statusText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            if ((lastError ?? '').trim().isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                context.l10n.backupAutoLastError(lastError ?? ''),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSafeBackupsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.security, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    context.l10n.backupManualSafe,
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                FilledButton.icon(
                  onPressed: _pickAndRestoreBackup,
                  icon: const Icon(Icons.restore_page),
                  label: Text(context.l10n.backupRestoreFromFile),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _chooseSafeFolder,
                  icon: const Icon(Icons.folder_open),
                  label: Text(context.l10n.backupChooseFolder),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _createSafeBackup,
                  icon: const Icon(Icons.backup),
                  label: Text(context.l10n.backupCreate),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _safeFolder == null || _safeFolder!.trim().isEmpty
                  ? context.l10n.backupNoManualFolder
                  : _safeFolder!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),
            if (_safeFiles.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(context.l10n.backupNoManualBackups),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _safeFiles.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final f = _safeFiles[i];
                  final stat = f.statSync();
                  return Card(
                    child: ListTile(
                      title: Text(p.basename(f.path)),
                      subtitle: Text(
                        '${stat.modified}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          ActionTextButton(
                            label: context.l10n.backupRestore,
                            color: const Color(0xFF7C3AED),
                            icon: Icons.restore,
                            onPressed: () => _restoreBackup(f),
                          ),
                          ActionTextButton.delete(
                            onPressed: () => _deleteBackup(f),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildFilesSection({
    required String title,
    required List<File> files,
  }) {
    if (files.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Text('${title}: ${context.l10n.backupNoBackups}'),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: files.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, i) {
                final f = files[i];
                final stat = f.statSync();
                return Card(
                  child: ListTile(
                    title: Text(p.basename(f.path)),
                    subtitle: Text(
                      '${stat.modified}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        ActionTextButton(
                          label: context.l10n.backupRestore,
                          color: const Color(0xFF7C3AED),
                          icon: Icons.restore,
                          onPressed: () => _restoreBackup(f),
                        ),
                        ActionTextButton.delete(
                          onPressed: () => _deleteBackup(f),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
