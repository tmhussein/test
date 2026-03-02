// lib/features/movements/presentation/movements_screen.dart
import 'package:flutter/material.dart';

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:taam_warehouse/core/l10n/app_localizations.dart';

import 'package:taam_warehouse/core/data/settings_dao.dart';
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/core/widgets/excel_table.dart';
import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/core/utils/file_open.dart';
import 'package:taam_warehouse/features/departments/data/department.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';
import 'package:taam_warehouse/features/incoming/presentation/incoming_screen.dart';
import 'package:taam_warehouse/features/movements/data/movements_dao.dart';
import 'package:taam_warehouse/features/movements/presentation/pdf/movements_report_pdf.dart';
import 'package:taam_warehouse/features/movements/presentation/excel/movements_report_excel.dart';
import 'package:taam_warehouse/features/outgoing/presentation/outgoing_screen.dart';

class MovementsScreen extends StatefulWidget {
  const MovementsScreen({super.key});

  @override
  State<MovementsScreen> createState() => _MovementsScreenState();
}

class _MovementsScreenState extends State<MovementsScreen> {
  final _dao = MovementsDao();
  final _deptDao = DepartmentsDao();
  final _settings = SettingsDao();

  bool _loading = true;

  List<Department> _depts = const [];
  int? _deptId;

  String _movementType = 'all'; // all | incoming | outgoing

  int? _dateFromMs;
  int? _dateToMs;

  String _q = '';
  int _page = 0;
  int _pageSize = 50;
  int _total = 0;
  List<MovementRow> _rows = const [];

  late final VoidCallback _dbListener;

  @override
  void initState() {
    super.initState();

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

    final total = await _dao.countMovements(
      departmentId: deptId,
      search: _q,
      movementType: _movementType,
      dateFromMs: _dateFromMs,
      dateToMs: _dateToMs,
    );
    final maxPage = total == 0 ? 0 : ((total - 1) ~/ _pageSize);
    final safePage = _page > maxPage ? maxPage : _page;

    final rows = await _dao.listMovements(
      departmentId: deptId,
      search: _q,
      movementType: _movementType,
      dateFromMs: _dateFromMs,
      dateToMs: _dateToMs,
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

  Future<void> _savePdf() async {
    final dept = _selectedDept;
    if (dept == null) return;

    final rows = await _dao.listAllForReport(
      departmentId: dept.id,
      search: _q,
      movementType: _movementType,
      dateFromMs: _dateFromMs,
      dateToMs: _dateToMs,
    );

    final bytes = await MovementsReportPdf.build(
      departmentName: dept.name,
      movementType: _movementType,
      dateFromMs: _dateFromMs,
      dateToMs: _dateToMs,
      search: _q,
      rows: rows,
    );

    final safeDept = _safeFileName(dept.name);
    final path = await FilePicker.platform.saveFile(
      dialogTitle: context.l10n.movementsSavePdfDialogTitle,
      fileName: 'movements_${safeDept}_${DateTime.now().millisecondsSinceEpoch}.pdf',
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

  Future<void> _saveExcel() async {
    final dept = _selectedDept;
    if (dept == null) return;

    final rows = await _dao.listAllForReport(
      departmentId: dept.id,
      search: _q,
      movementType: _movementType,
      dateFromMs: _dateFromMs,
      dateToMs: _dateToMs,
    );

    final bytes = MovementsReportExcel.build(
      departmentName: dept.name,
      movementType: _movementType,
      dateFromMs: _dateFromMs,
      dateToMs: _dateToMs,
      search: _q,
      rows: rows,
    );

    final safeDept = _safeFileName(dept.name);
    final path = await FilePicker.platform.saveFile(
      dialogTitle: context.l10n.movementsSaveExcelDialogTitle,
      fileName: 'movements_${safeDept}_${DateTime.now().millisecondsSinceEpoch}.xlsx',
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
  Future<void> _pickFromDate() async {
    final initial = _dateFromMs == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(_dateFromMs!);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final start = DateTime(picked.year, picked.month, picked.day).millisecondsSinceEpoch;
    setState(() {
      _dateFromMs = start;
      // إذا النهاية قبل البداية نرفعها لنهاية نفس اليوم.
      if (_dateToMs != null && _dateToMs! < start) {
        _dateToMs = DateTime(picked.year, picked.month, picked.day, 23, 59, 59, 999).millisecondsSinceEpoch;
      }
      _page = 0;
    });
    await _load();
  }

  Future<void> _pickToDate() async {
    final initial = _dateToMs == null
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(_dateToMs!);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    final end = DateTime(picked.year, picked.month, picked.day, 23, 59, 59, 999).millisecondsSinceEpoch;
    setState(() {
      _dateToMs = end;
      // إذا البداية بعد النهاية ننزلها لبداية نفس اليوم.
      if (_dateFromMs != null && _dateFromMs! > end) {
        _dateFromMs = DateTime(picked.year, picked.month, picked.day).millisecondsSinceEpoch;
      }
      _page = 0;
    });
    await _load();
  }

  Future<void> _clearDateFilter() async {
    if (_dateFromMs == null && _dateToMs == null) return;
    setState(() {
      _dateFromMs = null;
      _dateToMs = null;
      _page = 0;
    });
    await _load();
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
      // عنوان طويل (نوع رقم الوصل / Receipt type/no) كان يظهر صغير جدًا عند الأعمدة الضيقة.
      // رفعنا الحد الأدنى ليبقى مقروءًا حتى بعد حفظ عرض صغير سابقًا.
      // نُصغّر العمود قليلاً (حسب طلبك) بدون تصغير النص.
      ExcelColumn(title: context.l10n.colReceiptTypeNo, initialWidth: 170, minWidth: 150, alignment: Alignment.center, isFixed: true),
      // تكبير عمود اسم المادة.
      ExcelColumn(title: context.l10n.colItemName, initialWidth: 360, minWidth: 240),
      // تكبير عمود كود المادة حتى يبقى عنوانه واضحًا بدون تصغير.
      ExcelColumn(title: context.l10n.colItemCode, initialWidth: 150, minWidth: 120, alignment: Alignment.center),
      ExcelColumn(title: context.l10n.colQty, initialWidth: 110, minWidth: 90, alignment: Alignment.center),
      ExcelColumn(title: context.l10n.colUnit, initialWidth: 130, minWidth: 110, alignment: Alignment.center),
      ExcelColumn(title: context.l10n.colEquipment, initialWidth: 180, minWidth: 140),
      // Equipment No. / رقم المعدة
      ExcelColumn(title: context.l10n.colEquipmentNo, initialWidth: 140, minWidth: 120),
      ExcelColumn(title: context.l10n.colDriver, initialWidth: 140, minWidth: 120),
      // نُصغّر عمود العنوان قليلاً حتى تتوزع بقية الأعمدة بشكل أفضل.
      ExcelColumn(title: context.l10n.colAddress, initialWidth: 190, minWidth: 140),
      // تصغير التاريخ (بدون تصغير عنوان العمود).
      ExcelColumn(title: context.l10n.colDate, initialWidth: 110, minWidth: 90, alignment: Alignment.center, isFixed: true),
      ExcelColumn(title: context.l10n.colNotes, initialWidth: 240, minWidth: 160),
    ];
  }

  List<ExcelRow> _buildRows() {
    String docLabel(MovementRow r) {
      final t = r.movementType;
      if (t == 'incoming') return context.l10n.incomingDocLabel(r.docNo ?? r.docId);
      if (t == 'outgoing') return context.l10n.outgoingDocLabel(r.docNo ?? r.docId);
      return '#${r.docId}';
    }
    return [
      for (int i = 0; i < _rows.length; i++)
        ExcelRow(cells: [
          _cell('${i + 1}', alignment: Alignment.center),
          _cell(docLabel(_rows[i]), alignment: Alignment.center),
          _cell(_rows[i].itemName),
          _cell(_rows[i].itemCode ?? '', alignment: Alignment.center),
          _cell(fmtNum(_rows[i].qty), alignment: Alignment.center),
          _cell(_rows[i].unit, alignment: Alignment.center),
          _cell(_rows[i].equipment ?? ''),
          _cell(_rows[i].equipmentNo ?? ''),
          _cell(_rows[i].driver ?? ''),
          _cell(_rows[i].address ?? ''),
          _cell(fmtDate(_rows[i].lineDate), alignment: Alignment.center),
          _cell(_rows[i].notes ?? ''),
        ]),
    ];
  }

  Future<void> _openReceiptAt(int index) async {
    if (index < 0 || index >= _rows.length) return;
    final r = _rows[index];
    final id = r.docId;

    if (r.movementType == 'incoming') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => IncomingDocScreen(docId: id),
        ),
      );
      return;
    }

    if (r.movementType == 'outgoing') {
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OutgoingDocScreen(docId: id),
        ),
      );
      return;
    }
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
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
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
        title: Text(context.l10n.navMovements),
        actions: [
          topAction(
            label: context.l10n.commonSavePdf,
            icon: Icons.picture_as_pdf_rounded,
            onPressed: _selectedDept == null ? null : _savePdf,
            bg: scheme.errorContainer,
            fg: scheme.onErrorContainer,
          ),
          topAction(
            label: context.l10n.commonSaveExcel,
            icon: Icons.grid_on_rounded,
            onPressed: _selectedDept == null ? null : _saveExcel,
            bg: scheme.secondaryContainer,
            fg: scheme.onSecondaryContainer,
          ),
          topAction(
            label: context.l10n.commonRefresh,
            icon: Icons.refresh_rounded,
            onPressed: _load,
            bg: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
            fg: scheme.onSurfaceVariant,
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Wrap(
              spacing: 12,
              runSpacing: 12,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                SizedBox(
                  width: 340,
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
                SizedBox(
                  width: 200,
                  child: DropdownButtonFormField<String>(
                    value: _movementType,
                    decoration: InputDecoration(
                      labelText: context.l10n.movementsFilterType,
                      prefixIcon: const Icon(Icons.tune_rounded),
                    ),
                    items: [
                      DropdownMenuItem(value: 'all', child: Text(context.l10n.commonAll)),
                      DropdownMenuItem(value: 'incoming', child: Text(context.l10n.navIncoming)),
                      DropdownMenuItem(value: 'outgoing', child: Text(context.l10n.navOutgoing)),
                    ],
                    onChanged: (v) async {
                      final next = (v == null || v.isEmpty) ? 'all' : v;
                      if (next == _movementType) return;
                      setState(() {
                        _movementType = next;
                        _page = 0;
                      });
                      await _load();
                    },
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: InkWell(
                    onTap: _pickFromDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: context.l10n.movementsDateFrom,
                        prefixIcon: const Icon(Icons.event_available_rounded),
                      ),
                      child: Row(
                        children: [
                          Text(_dateFromMs == null ? '-' : fmtDate(_dateFromMs!)),
                          const Spacer(),
                          const Icon(Icons.edit_calendar_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  width: 260,
                  child: InkWell(
                    onTap: _pickToDate,
                    borderRadius: BorderRadius.circular(12),
                    child: InputDecorator(
                      decoration: InputDecoration(
                        labelText: context.l10n.movementsDateTo,
                        prefixIcon: const Icon(Icons.event_busy_rounded),
                      ),
                      child: Row(
                        children: [
                          Text(_dateToMs == null ? '-' : fmtDate(_dateToMs!)),
                          const Spacer(),
                          const Icon(Icons.edit_calendar_rounded),
                        ],
                      ),
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _clearDateFilter,
                  icon: const Icon(Icons.filter_alt_off_rounded),
                  label: Text(context.l10n.movementsDateClear),
                ),
                SizedBox(
                  width: 280,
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
                          onRowTap: (i) async => _openReceiptAt(i),
                          // حتى عناوين الأعمدة الطويلة تظهر كاملة (بسطرين) بدون تصغير.
                          headerHeight: 66,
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
