// lib/features/stock/presentation/stock_screen.dart
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/core/data/settings_dao.dart';
import 'package:taam_warehouse/core/widgets/excel_table.dart';
import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/features/departments/data/department.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';
import 'package:taam_warehouse/features/stock/data/stock_dao.dart';
import 'package:taam_warehouse/features/stock/presentation/excel/stock_report_excel.dart';
import 'package:taam_warehouse/features/stock/presentation/pdf/stock_report_pdf.dart';
import 'package:taam_warehouse/core/utils/file_open.dart';

class StockScreen extends StatefulWidget {
  const StockScreen({super.key, this.initialOnlyOutOfStock = false});

  final bool initialOnlyOutOfStock;

  @override
  State<StockScreen> createState() => _StockScreenState();
}


enum _StockPrintChoice {
  pdf,
  excel,
}

class _StockScreenState extends State<StockScreen> {
  final _dao = StockDao();
  final _deptDao = DepartmentsDao();
  final _settings = SettingsDao();

  bool _loading = true;

  List<Department> _depts = const [];
  int? _deptId;

  String _q = '';
  bool _onlyOut = false;

  int _page = 0;
  int _pageSize = 50;
  int _total = 0;
  List<StockRow> _rows = const [];

  late final VoidCallback _dbListener;

  @override
  void initState() {
    super.initState();
    _onlyOut = widget.initialOnlyOutOfStock;

    _dbListener = () {
      if (!mounted) return;
      _load();
    };
    DbChangeNotifier.revision.addListener(_dbListener);

    _init();
  }

  @override
  void dispose() {
    DbChangeNotifier.revision.removeListener(_dbListener);
    super.dispose();
  }

  Future<void> _init() async {
    await _loadDepts();
    await _load();
  }

  Future<void> _loadDepts() async {
    final depts = await _deptDao.getAll();
    final last = await _settings.getInt(SettingsDao.lastSelectedDepartmentIdKey);
    int? selected;
    if (depts.isNotEmpty) {
      selected = depts.any((d) => d.id == last) ? last : depts.first.id;
    }
    setState(() {
      _depts = depts;
      _deptId = selected;
    });
  }

  Future<void> _load() async {
    final deptId = _deptId;
    if (deptId == null) {
      setState(() {
        _loading = false;
        _rows = const [];
        _total = 0;
      });
      return;
    }

    setState(() => _loading = true);

    final total = await _dao.countStock(departmentId: deptId, search: _q, onlyOutOfStock: _onlyOut);
    final maxPage = total == 0 ? 0 : ((total - 1) ~/ _pageSize);
    final safePage = _page > maxPage ? maxPage : _page;

    final rows = await _dao.listStock(
      departmentId: deptId,
      search: _q,
      onlyOutOfStock: _onlyOut,
      limit: _pageSize,
      offset: safePage * _pageSize,
    );

    setState(() {
      _total = total;
      _page = safePage;
      _rows = rows;
      _loading = false;
    });
  }

  Department? get _selectedDept {
    final id = _deptId;
    if (id == null) return null;
    for (final d in _depts) {
      if (d.id == id) return d;
    }
    return null;
  }

  Future<void> _exportPdf() async {
    final dept = _selectedDept;
    if (dept == null) return;

    final rows = await _dao.listAllForReport(
      departmentId: dept.id,
      search: _q,
      onlyOutOfStock: _onlyOut,
    );

    final bytes = await StockReportPdf.build(departmentName: dept.name, rows: rows);

    final path = await FilePicker.platform.saveFile(
      dialogTitle: context.l10n.stockSavePdfDialogTitle,
      fileName: 'stock_${dept.name}_${DateTime.now().millisecondsSinceEpoch}.pdf',
      type: FileType.custom,
      allowedExtensions: const ['pdf'],
    );
    if (path == null) return;

    final f = File(path);
    await f.writeAsBytes(bytes, flush: true);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.stockReportSaved(path)),
        action: SnackBarAction(
          label: context.l10n.commonOpen,
          onPressed: () async {
            try {
              await openFileWithDefaultApp(path);
            } catch (_) {}
          },
        ),
      ),
    );
  }

  Future<void> _exportExcel() async {
    final dept = _selectedDept;
    if (dept == null) return;

    final rows = await _dao.listAllForReport(
      departmentId: dept.id,
      search: _q,
      onlyOutOfStock: _onlyOut,
    );

    final bytes = StockReportExcel.build(departmentName: dept.name, rows: rows);

    final path = await FilePicker.platform.saveFile(
      dialogTitle: context.l10n.stockSaveExcelDialogTitle,
      fileName: 'stock_${dept.name}_${DateTime.now().millisecondsSinceEpoch}.xlsx',
      type: FileType.custom,
      allowedExtensions: const ['xlsx'],
    );
    if (path == null) return;

    final f = File(path);
    await f.writeAsBytes(bytes, flush: true);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(context.l10n.stockReportSaved(path)),
        action: SnackBarAction(
          label: context.l10n.commonOpen,
          onPressed: () async {
            try {
              await openFileWithDefaultApp(path);
            } catch (_) {}
          },
        ),
      ),
    );
  }

  String _safeFileName(String s) {
    final t = s.trim().isEmpty ? 'report' : s.trim();
    return t.replaceAll(RegExp(r'[\/:*?"<>|]'), '_');
  }

  Future<File> _writeTempFile({
    required List<int> bytes,
    required String ext,
    required String baseName,
  }) async {
    final dir = await Directory.systemTemp.createTemp('taam_print_');
    final name = _safeFileName(baseName);
    final path = '${dir.path}${Platform.pathSeparator}$name.$ext';
    final f = File(path);
    await f.writeAsBytes(bytes, flush: true);
    return f;
  }

  Future<void> _printFile(String path) async {
    if (Platform.isWindows) {
      final escaped = path.replaceAll("'", "''");
      final res = await Process.run(
        'powershell',
        ['-NoProfile', '-Command', "Start-Process -FilePath '$escaped' -Verb Print"],
      );
      if (res.exitCode != 0) {
        final err = (res.stderr ?? '').toString().trim();
        throw Exception(err.isEmpty ? context.l10n.stockPrintFailedFallback : err);
      }
      return;
    }

    // كحل بديل (أنظمة أخرى): افتح الملف بالتطبيق الافتراضي.
    await Process.run('xdg-open', [path]);
  }

  Future<void> _printPdfDirect() async {
    final dept = _selectedDept;
    if (dept == null) return;

    final rows = await _dao.listAllForReport(
      departmentId: dept.id,
      search: _q,
      onlyOutOfStock: _onlyOut,
    );
    final bytes = await StockReportPdf.build(departmentName: dept.name, rows: rows);

    final f = await _writeTempFile(
      bytes: bytes,
      ext: 'pdf',
      baseName: 'stock_${dept.name}_${DateTime.now().millisecondsSinceEpoch}',
    );

    await _printFile(f.path);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.stockPrintPdfSnack)),
    );
  }

  Future<void> _printExcelDirect() async {
    final dept = _selectedDept;
    if (dept == null) return;

    final rows = await _dao.listAllForReport(
      departmentId: dept.id,
      search: _q,
      onlyOutOfStock: _onlyOut,
    );
    final bytes = StockReportExcel.build(departmentName: dept.name, rows: rows);

    final f = await _writeTempFile(
      bytes: bytes,
      ext: 'xlsx',
      baseName: 'stock_${dept.name}_${DateTime.now().millisecondsSinceEpoch}',
    );

    await _printFile(f.path);

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.stockPrintExcelSnack)),
    );
  }

  Future<void> _printDirect() async {
    if (_selectedDept == null) return;

    final choice = await showDialog<_StockPrintChoice>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.stockPrintDialogTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(context.l10n.stockPrintDialogQuestion),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, _StockPrintChoice.pdf),
                  icon: const Icon(Icons.picture_as_pdf_rounded),
                  label: const Text('PDF'),
                ),
                FilledButton.icon(
                  onPressed: () => Navigator.pop(context, _StockPrintChoice.excel),
                  icon: const Icon(Icons.grid_on_rounded),
                  label: const Text('Excel'),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.actionClose),
          ),
        ],
      ),
    );

    if (choice == null) return;

    try {
      if (choice == _StockPrintChoice.pdf) {
        await _printPdfDirect();
      } else {
        await _printExcelDirect();
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.printFailed(e.toString()))));
    }
  }

  Widget _cell(String text, {Alignment alignment = Alignment.centerRight}) {
    return Align(
      alignment: alignment,
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
      ),
    );
  }

  List<ExcelColumn> _columns() {
    return [
      ExcelColumn(title: '#', initialWidth: 56, minWidth: 50, alignment: Alignment.center, isFixed: true),
      ExcelColumn(title: context.l10n.colItemName, initialWidth: 280, minWidth: 180),
      ExcelColumn(title: context.l10n.colItemCode, initialWidth: 120, minWidth: 90, alignment: Alignment.center),
      ExcelColumn(title: context.l10n.colQty, initialWidth: 110, minWidth: 90, alignment: Alignment.center),
      ExcelColumn(title: context.l10n.colUnit, initialWidth: 110, minWidth: 90, alignment: Alignment.center),
      ExcelColumn(title: context.l10n.colEquipment, initialWidth: 180, minWidth: 140),
      ExcelColumn(title: context.l10n.colEquipmentNo, initialWidth: 140, minWidth: 120),
      ExcelColumn(title: context.l10n.colDriver, initialWidth: 140, minWidth: 120),
      ExcelColumn(title: context.l10n.colDate, initialWidth: 140, minWidth: 120, alignment: Alignment.center),
      ExcelColumn(title: context.l10n.colNotes, initialWidth: 240, minWidth: 160),
    ];
  }

  List<ExcelRow> _buildRows() {
    return [
      for (int i = 0; i < _rows.length; i++)
        ExcelRow(cells: [
          _cell('${i + 1}', alignment: Alignment.center),
          _cell(_rows[i].itemName),
          _cell(_rows[i].itemCode ?? '', alignment: Alignment.center),
          _cell(fmtNum(_rows[i].qty), alignment: Alignment.center),
          _cell(_rows[i].unit, alignment: Alignment.center),
          _cell(_rows[i].equipment ?? ''),
          _cell(_rows[i].equipmentNo ?? ''),
          _cell(_rows[i].driver ?? ''),
          _cell(_rows[i].lineDate == null ? '' : fmtDate(_rows[i].lineDate!), alignment: Alignment.center),
          _cell(_rows[i].notes ?? ''),
        ]),
    ];
  }


  Widget _paginationBar() {
    final totalPages = _total == 0 ? 1 : ((_total + _pageSize - 1) ~/ _pageSize);
    final currentPage = _total == 0 ? 0 : _page + 1;
    final canPrev = _page > 0;
    final canNext = (_page + 1) < totalPages;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          Text('${context.l10n.commonTotal}: $_total'),
          const Spacer(),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: canPrev
                ? () async {
                    setState(() => _page--);
                    await _load();
                  }
                : null,
            icon: const Icon(Icons.chevron_left_rounded),
            label: Text(context.l10n.commonPrevious),
          ),
          Text('$currentPage / $totalPages'),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: canNext
                ? () async {
                    setState(() => _page++);
                    await _load();
                  }
                : null,
            icon: const Icon(Icons.chevron_right_rounded),
            label: Text(context.l10n.commonNext),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    Widget topAction({
      required String label,
      required IconData icon,
      required VoidCallback? onPressed,
      required Color bg,
      required Color fg,
    }) {
      final disabled = onPressed == null;
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: SizedBox(
          height: 38,
          child: FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 18),
            label: Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: disabled ? scheme.surfaceContainerHighest.withValues(alpha: 0.35) : bg,
              foregroundColor: disabled ? scheme.onSurfaceVariant.withValues(alpha: 0.55) : fg,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              visualDensity: VisualDensity.compact,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.stockTitle),
        actions: [
          topAction(
            label: context.l10n.stockSavePdf,
            icon: Icons.picture_as_pdf_rounded,
            onPressed: _selectedDept == null ? null : _exportPdf,
            bg: scheme.errorContainer,
            fg: scheme.onErrorContainer,
          ),
          topAction(
            label: context.l10n.stockSaveExcel,
            icon: Icons.grid_on_rounded,
            onPressed: _selectedDept == null ? null : _exportExcel,
            bg: scheme.secondaryContainer,
            fg: scheme.onSecondaryContainer,
          ),
          topAction(
            label: context.l10n.stockPrint,
            icon: Icons.print_rounded,
            onPressed: _selectedDept == null ? null : _printDirect,
            bg: scheme.primaryContainer,
            fg: scheme.onPrimaryContainer,
          ),
          topAction(
            label: context.l10n.commonRefresh,
            icon: Icons.refresh_rounded,
            onPressed: _load,
            bg: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
            fg: scheme.onSurface,
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _deptId,
                    decoration: InputDecoration(
                      labelText: context.l10n.commonProject,
                      prefixIcon: Icon(Icons.account_tree_rounded),
                    ),
                    items: [
                      for (final d in _depts) DropdownMenuItem(value: d.id, child: Text(d.name)),
                    ],
                    onChanged: (v) async {
                      if (v == null || v == _deptId) return;
                      setState(() {
                        _deptId = v;
                        _page = 0;
                      });
                      await _settings.setInt(SettingsDao.lastSelectedDepartmentIdKey, v);
                      await _load();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 170,
                  child: SwitchListTile(
                    value: _onlyOut,
                    onChanged: (v) async {
                      setState(() {
                        _onlyOut = v;
                        _page = 0;
                      });
                      await _load();
                    },
                    title: Text(context.l10n.stockFilterOut),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 260,
                  child: TextField(
                    decoration: InputDecoration(
                      labelText: context.l10n.commonSearch,
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                    onChanged: (v) async {
                      setState(() {
                        _q = v;
                        _page = 0;
                      });
                      await _load();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _deptId == null
                      ? Center(
                          child: Text(
                            context.l10n.commonAddProjectFirst,
                            style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w800),
                          ),
                        )
                      : ExcelTable(
                          columns: _columns(),
                          rows: _buildRows(),
                        ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(child: _paginationBar()),
                const SizedBox(width: 12),
                SizedBox(
                  width: 160,
                  child: DropdownButtonFormField<int>(
                    value: _pageSize,
                    decoration: InputDecoration(
                      labelText: context.l10n.commonPageSize,
                      prefixIcon: Icon(Icons.view_agenda_rounded),
                    ),
                    items: const [
                      DropdownMenuItem(value: 25, child: Text('25')),
                      DropdownMenuItem(value: 50, child: Text('50')),
                      DropdownMenuItem(value: 100, child: Text('100')),
                      DropdownMenuItem(value: 200, child: Text('200')),
                    ],
                    onChanged: (v) async {
                      final next = v ?? 50;
                      if (next == _pageSize) return;
                      setState(() {
                        _pageSize = next;
                        _page = 0;
                      });
                      await _load();
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
