// lib/features/incoming/presentation/incoming_screen.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/data/settings_dao.dart';
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/core/widgets/excel_table.dart';
import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/core/widgets/action_text_button.dart';
import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/features/departments/data/department.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';
import 'package:taam_warehouse/features/incoming/data/incoming_dao.dart';
import 'package:taam_warehouse/features/incoming/data/incoming_models.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';

enum _DocAction { open, delete }

class IncomingScreen extends StatefulWidget {
  const IncomingScreen({super.key});

  @override
  State<IncomingScreen> createState() => _IncomingScreenState();
}

class _IncomingScreenState extends State<IncomingScreen> {
  final _dao = IncomingDao();
  final _deptDao = DepartmentsDao();
  final _settings = SettingsDao();

  final ScrollController _docsScroll = ScrollController();

  late final VoidCallback _dbListener;

  bool _rebuiltForScrollAttach = false;

  bool _loading = true;
  String _q = '';

  List<Department> _depts = const [];
  int? _deptId;

  int _page = 0;
  int _pageSize = 20;
  int _total = 0;

  List<IncomingDoc> _docs = const [];
  Map<int, IncomingDocItemsPreview> _preview = const {};
  Map<int, int> _lineCounts = const {};

  @override
  void initState() {
    super.initState();
    _init();

    _dbListener = () {
      if (!mounted) return;
      _load();
    };
    DbChangeNotifier.revision.addListener(_dbListener);

    // يحتاج الـ Scrollbar إلى ScrollPosition قبل ما يشتغل الـ thumb.
    // أول إطار عادةً يكون hasClients=false، فنعيد بناء الودجت مرة واحدة بعد
    // Attach حتى نمنع تحذيرات/استثناءات الـ Scrollbar.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_rebuiltForScrollAttach) return;
      setState(() => _rebuiltForScrollAttach = true);
    });
  }

  @override
  void dispose() {
    DbChangeNotifier.revision.removeListener(_dbListener);
    _docsScroll.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final depts = await _deptDao.getAll();
      final last = await _settings.getInt(SettingsDao.lastSelectedDepartmentIdKey);
      final initial = (depts.isNotEmpty && last != null && depts.any((d) => d.id == last))
          ? last
          : (depts.isNotEmpty ? depts.first.id : null);

      if (!mounted) return;
      setState(() {
        _depts = depts;
        _deptId = initial;
      });
    } catch (_) {
      // تجاهل
    }

    await _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final total = await _dao.countDocs(search: _q, departmentId: _deptId);
    final maxPage = total == 0 ? 0 : ((total - 1) ~/ _pageSize);
    final safePage = _page > maxPage ? maxPage : _page;

    final docs = await _dao.listDocs(
      search: _q,
      departmentId: _deptId,
      limit: _pageSize,
      offset: safePage * _pageSize,
    );

    final preview = await _dao.previewItemsForDocs(docs.map((e) => e.id).toList());

    final counts = await _dao.countLinesForDocs(docs.map((e) => e.id).toList());

    setState(() {
      _total = total;
      _page = safePage;
      _docs = docs;
      _preview = preview;
      _lineCounts = counts;
      _loading = false;
    });
  }

  Future<void> _createDoc() async {
    final depts = await _deptDao.getAll();
    if (depts.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.commonAddProjectFirst)),
      );
      return;
    }

    final last = await _settings.getInt(SettingsDao.lastSelectedDepartmentIdKey);
    final initial = depts.any((d) => d.id == last) ? last : depts.first.id;

    final res = await showDialog<_CreateDocResult>(
      context: context,
      builder: (_) => _CreateIncomingDocDialog(depts: depts, initialDeptId: initial),
    );
    if (res == null) return;

    await _settings.setInt(SettingsDao.lastSelectedDepartmentIdKey, res.departmentId);

    final previewNo = await _dao.peekNextDocNo(res.departmentId);
    final id = await _dao.createDoc(departmentId: res.departmentId, notes: res.notes);
    await _openDocById(
      id,
      docNo: previewNo,
      autoOpenAdd: true,
      defaultEquipment: res.equipment,
      defaultEquipmentNo: res.equipmentNo,
      defaultDriver: res.driver,
      defaultDateMs: res.headerDateMs,
    );
  }

  Future<void> _openDocById(
    int docId, {
    int? docNo,
    bool autoOpenAdd = false,
    String? defaultEquipment,
    String? defaultEquipmentNo,
    String? defaultDriver,
    int? defaultDateMs,
  }) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => IncomingDocScreen(
          docId: docId,
          docNo: docNo,
          autoOpenAdd: autoOpenAdd,
          defaultEquipment: defaultEquipment,
          defaultEquipmentNo: defaultEquipmentNo,
          defaultDriver: defaultDriver,
          defaultDateMs: defaultDateMs,
        ),
      ),
    );
    await _load();
  }

  Future<void> _deleteDoc(IncomingDoc doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonConfirmDeleteTitle),
        content: Text(context.l10n.incomingDeleteDocQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.commonDelete)),
        ],
      ),
    );
    if (ok != true) return;
    await _dao.deleteDoc(doc.id);
    await _load();
  }

  Widget _paginationBar() {
    final l10n = context.l10n;
    final totalPages = _total == 0 ? 1 : ((_total + _pageSize - 1) ~/ _pageSize);
    final currentPage = _total == 0 ? 0 : _page + 1;
    final canPrev = _page > 0;
    final canNext = (_page + 1) < totalPages;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          Text('${l10n.commonTotal}: $_total'),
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
            label: Text(l10n.commonPrevious),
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
            label: Text(l10n.commonNext),
          ),
        ],
      ),
    );
  }

  Widget _docsTable() {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final minW = (MediaQuery.of(context).size.width - 28).clamp(0, double.infinity).toDouble();

    const double wIndex = 48;
    const double wReceipt = 120;
    const double wDate = 110;
    const double wProject = 220;
    const double wItemsCount = 90;
    const double wLastItems = 320;
    const double wActions = 120;

    Widget cellText(
      String text, {
      double width = 140,
      TextAlign align = TextAlign.center,
      FontWeight weight = FontWeight.w800,
    }) {
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: SizedBox(
            width: width,
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
              style: TextStyle(fontWeight: weight, fontSize: 13),
            ),
          ),
        ),
      );
    }


    Widget headerText(
      String text, {
      required double width,
      TextAlign align = TextAlign.center,
    }) {
      return ClipRect(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.center,
          child: SizedBox(
            width: width,
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: align,
            ),
          ),
        ),
      );
    }

    DataRow rowFor(IncomingDoc d, {required int index}) {
      final open = () => _openDocById(d.id, docNo: d.docNo);
      final cnt = _lineCounts[d.id] ?? 0;
      final prev = _preview[d.id]?.items ?? const <String>[];
      final items = prev.where((e) => e.trim().isNotEmpty).toList(growable: false);
      final itemsText = items.isEmpty ? '—' : items.join(l10n.listSeparator);

      return DataRow(
        cells: [
          DataCell(cellText(index.toString(), width: wIndex), onTap: open),
          DataCell(cellText(l10n.incomingDocLabel(d.docNo ?? d.id), width: wReceipt, weight: FontWeight.w900), onTap: open),
          DataCell(cellText(fmtDate(d.createdAt), width: wDate), onTap: open),
          DataCell(cellText(d.departmentName, width: wProject, align: TextAlign.start), onTap: open),
          DataCell(cellText(cnt.toString(), width: wItemsCount), onTap: open),
          DataCell(
            Tooltip(
              message: itemsText == '—' ? '' : itemsText,
              child: cellText(itemsText, width: wLastItems, align: TextAlign.start),
            ),
            onTap: open,
          ),
          DataCell(
            SizedBox(
              width: wActions,
              child: Center(
                child: PopupMenuButton<_DocAction>(
                tooltip: l10n.commonActions,
                icon: const Icon(Icons.more_horiz_rounded),
                itemBuilder: (context) => [
                  PopupMenuItem(
                    value: _DocAction.open,
                    child: Row(
                      children: [
                        Icon(Icons.open_in_new_rounded, size: 18),
                        SizedBox(width: 8),
                        Text(l10n.commonOpen),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: _DocAction.delete,
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline_rounded, size: 18),
                        SizedBox(width: 8),
                        Text(l10n.commonDelete),
                      ],
                    ),
                  ),
                ],
                onSelected: (a) {
                  switch (a) {
                    case _DocAction.open:
                      open();
                      break;
                    case _DocAction.delete:
                      _deleteDoc(d);
                      break;
                  }
                },
              ),
              ),
            ),
          ),
        ],
      );
    }

    return Directionality(
      textDirection: Directionality.of(context),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        clipBehavior: Clip.antiAlias,
        child: Scrollbar(
          controller: _docsScroll,
          thumbVisibility: _docsScroll.hasClients,
          child: SingleChildScrollView(
            controller: _docsScroll,
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: ConstrainedBox(
                constraints: BoxConstraints(minWidth: minW),
                child: DataTable(
                  showCheckboxColumn: false,
                  columnSpacing: 14,
                  headingRowColor: WidgetStatePropertyAll(
                    scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  ),
                  headingTextStyle: TextStyle(
                    fontWeight: FontWeight.w900,
                    color: scheme.onSurface,
                  ),
                  dataRowMinHeight: 52,
                  dataRowMaxHeight: 56,
                  columns: [
                    DataColumn(label: headerText('#', width: wIndex)),
                    DataColumn(label: headerText(context.l10n.colReceipt, width: wReceipt)),
                    DataColumn(label: headerText(context.l10n.colDate, width: wDate)),
                    DataColumn(
                      label: headerText(
                        context.l10n.colProject,
                        width: wProject,
                        align: TextAlign.start,
                      ),
                    ),
                    DataColumn(label: headerText(context.l10n.colItemsCount, width: wItemsCount)),
                    DataColumn(
                      label: headerText(
                        context.l10n.colLastItems,
                        width: wLastItems,
                        align: TextAlign.start,
                      ),
                    ),
                    DataColumn(label: headerText(context.l10n.commonActions, width: wActions)),
                  ],
                  rows: [
                    for (int i = 0; i < _docs.length; i++) rowFor(_docs[i], index: i + 1),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.navIncoming),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: TextButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(context.l10n.commonRefresh),
            ),
          ),
          const SizedBox(width: 6),
          FilledButton.icon(
            onPressed: _createDoc,
            icon: const Icon(Icons.add_rounded),
            label: Text(context.l10n.commonReceiptNew),
          ),
          const SizedBox(width: 10),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      labelText: context.l10n.incomingSearchHint,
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
                SizedBox(
                  width: 240,
                  child: DropdownButtonFormField<int?>(
                    value: _deptId,
                    decoration: InputDecoration(
                      labelText: context.l10n.commonProject,
                      prefixIcon: Icon(Icons.apartment_rounded),
                    ),
                    items: [
                      DropdownMenuItem<int?>(value: null, child: Text(context.l10n.commonAll)),
                      for (final d in _depts)
                        DropdownMenuItem<int?>(value: d.id, child: Text(d.name)),
                    ],
                    onChanged: _depts.isEmpty
                        ? null
                        : (v) async {
                            setState(() {
                              _deptId = v;
                              _page = 0;
                            });
                            if (v != null) {
                              await _settings.setInt(SettingsDao.lastSelectedDepartmentIdKey, v);
                            }
                            await _load();
                          },
                  ),
                ),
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
                      DropdownMenuItem(value: 10, child: Text('10')),
                      DropdownMenuItem(value: 20, child: Text('20')),
                      DropdownMenuItem(value: 50, child: Text('50')),
                    ],
                    onChanged: (v) async {
                      final next = v ?? 20;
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
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _docsTable(),
            ),
            const SizedBox(height: 10),
            _paginationBar(),
          ],
        ),
      ),
    );
  }
}

class _CreateDocResult {
  final int departmentId;
  final String? notes;

  /// قيم ثابتة تُطبق تلقائيًا على سطور المواد (مع إمكانية تعديلها لكل مادة)
  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final int? headerDateMs;

  const _CreateDocResult({
    required this.departmentId,
    this.notes,
    this.equipment,
    this.equipmentNo,
    this.driver,
    this.headerDateMs,
  });
}

class _CreateIncomingDocDialog extends StatefulWidget {
  const _CreateIncomingDocDialog({required this.depts, required this.initialDeptId});

  final List<Department> depts;
  final int? initialDeptId;

  @override
  State<_CreateIncomingDocDialog> createState() => _CreateIncomingDocDialogState();
}

class _CreateIncomingDocDialogState extends State<_CreateIncomingDocDialog> {
  int? _deptId;

  final _notes = TextEditingController();
  final _hdrEquipment = TextEditingController();
  final _hdrEquipmentNo = TextEditingController();
  final _hdrDriver = TextEditingController();
  int _hdrDateMs = DateTime.now().millisecondsSinceEpoch;


  @override
  void initState() {
    super.initState();
    _deptId = widget.initialDeptId ?? (widget.depts.isEmpty ? null : widget.depts.first.id);
  }

  @override
  void dispose() {
    _notes.dispose();
    _hdrEquipment.dispose();
    _hdrEquipmentNo.dispose();
    _hdrDriver.dispose();
    super.dispose();
  }

  
  Future<void> _pickHeaderDate() async {
    final initial = DateTime.fromMillisecondsSinceEpoch(_hdrDateMs);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _hdrDateMs = DateTime(picked.year, picked.month, picked.day).millisecondsSinceEpoch;
    });
  }

  String _fmtDate(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}/$mm/$dd';
  }

@override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.incomingNewDocTitle),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              value: _deptId,
              decoration: InputDecoration(
                labelText: context.l10n.commonProject,
                prefixIcon: Icon(Icons.account_tree_rounded),
              ),
              items: [
                for (final d in widget.depts) DropdownMenuItem(value: d.id, child: Text(d.name)),
              ],
              onChanged: (v) => setState(() => _deptId = v),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: InputDecoration(
                labelText: context.l10n.fieldNotesOptional,
                prefixIcon: const Icon(Icons.notes_rounded),
              ),
              maxLines: 2,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hdrEquipment,
                    decoration: InputDecoration(
                      labelText: context.l10n.colEquipment,
                      prefixIcon: const Icon(Icons.construction_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _hdrEquipmentNo,
                    decoration: InputDecoration(
                      labelText: context.l10n.colEquipmentNo,
                      prefixIcon: const Icon(Icons.confirmation_number_rounded),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _hdrDriver,
                    decoration: InputDecoration(
                      labelText: context.l10n.colDriver,
                      prefixIcon: const Icon(Icons.person_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    descendantsAreFocusable: false,
                    child: InkWell(
                      onTap: _pickHeaderDate,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: context.l10n.colDate,
                          prefixIcon: const Icon(Icons.date_range_rounded),
                        ),
                        child: Row(
                          children: [
                            Text(_fmtDate(_hdrDateMs)),
                            const Spacer(),
                            const Icon(Icons.edit_calendar_rounded),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.commonCancel)),
        FilledButton(
          onPressed: _deptId == null
              ? null
              : () async {
                  if (!mounted) return;
                  Navigator.pop(
                    context,
                    _CreateDocResult(
                      departmentId: _deptId!,
                      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
                      equipment: _hdrEquipment.text.trim().isEmpty ? null : _hdrEquipment.text.trim(),
                      equipmentNo: _hdrEquipmentNo.text.trim().isEmpty ? null : _hdrEquipmentNo.text.trim(),
                      driver: _hdrDriver.text.trim().isEmpty ? null : _hdrDriver.text.trim(),
                      headerDateMs: _hdrDateMs,
                    ),
                  );
                },
          child: Text(context.l10n.commonCreate),
        ),
      ],
    );
  }
}


class IncomingDocScreen extends StatefulWidget {
  const IncomingDocScreen({
    super.key,
    required this.docId,
    this.docNo,
    this.autoOpenAdd = false,
    this.defaultEquipment,
    this.defaultEquipmentNo,
    this.defaultDriver,
    this.defaultDateMs,
  });

  final int docId;
  final int? docNo;
  final bool autoOpenAdd;

  final String? defaultEquipment;
  final String? defaultEquipmentNo;
  final String? defaultDriver;
  final int? defaultDateMs;

  @override
  State<IncomingDocScreen> createState() => _IncomingDocScreenState();
}

class _IncomingDocScreenState extends State<IncomingDocScreen> {
  final _dao = IncomingDao();

  // حقول ثابتة على مستوى الوصل (تتطبق تلقائيًا على المواد الجديدة).
  final _hdrEquipmentCtrl = TextEditingController();
  final _hdrEquipmentNoCtrl = TextEditingController();
  final _hdrDriverCtrl = TextEditingController();
  int _hdrDateMs = 0;

  bool _loading = true;

  String? _docNotes;

  int _page = 0;
  int _pageSize = 50;
  int _total = 0;
  List<IncomingLine> _lines = const [];

  bool _didAutoOpen = false;

  String? _defaultEquipment;
  String? _defaultEquipmentNo;
  String? _defaultDriver;
  int _defaultDateMs = DateTime.now().millisecondsSinceEpoch;


  int? _docNo;

  @override
  void initState() {
    super.initState();
    if ((widget.defaultEquipment ?? '').trim().isNotEmpty) _hdrEquipmentCtrl.text = widget.defaultEquipment!.trim();
    if ((widget.defaultEquipmentNo ?? '').trim().isNotEmpty) _hdrEquipmentNoCtrl.text = widget.defaultEquipmentNo!.trim();
    if ((widget.defaultDriver ?? '').trim().isNotEmpty) _hdrDriverCtrl.text = widget.defaultDriver!.trim();
    if (widget.defaultDateMs != null) _hdrDateMs = widget.defaultDateMs!;
    _docNo = widget.docNo;
    _load();
  }

  @override
  void dispose() {
    _hdrEquipmentCtrl.dispose();
    _hdrEquipmentNoCtrl.dispose();
    _hdrDriverCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickHeaderDate() async {
    final initial = _hdrDateMs == 0
        ? DateTime.now()
        : DateTime.fromMillisecondsSinceEpoch(_hdrDateMs);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _hdrDateMs = DateTime(picked.year, picked.month, picked.day).millisecondsSinceEpoch;
    });
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    // اجلب رقم الوصل الفعلي (doc_no) إن وجد.
    final docNo = await _dao.getDocNo(widget.docId);
    final notes = await _dao.getDocNotes(widget.docId);

    final total = await _dao.countLines(widget.docId);
    final maxPage = total == 0 ? 0 : ((total - 1) ~/ _pageSize);
    final safePage = _page > maxPage ? maxPage : _page;

    final rows = await _dao.listLines(
      widget.docId,
      limit: _pageSize,
      offset: safePage * _pageSize,
    );

    if (!mounted) return;
    setState(() {
      _docNo = docNo ?? _docNo;
      _docNotes = (notes == null || notes.trim().isEmpty) ? null : notes.trim();
      _total = total;
      _page = safePage;
      _lines = rows;
      _loading = false;
    });


    // تذكّر حقول الوصل لنفس الوصل فقط: عند فتح الوصل مرة ثانية نأخذها من آخر مادة.
    if (rows.isNotEmpty) {
      final latest = rows.first;
      if (_hdrEquipmentCtrl.text.trim().isEmpty && (latest.equipment ?? '').trim().isNotEmpty) {
        _hdrEquipmentCtrl.text = latest.equipment!.trim();
      }
      if (_hdrEquipmentNoCtrl.text.trim().isEmpty && (latest.equipmentNo ?? '').trim().isNotEmpty) {
        _hdrEquipmentNoCtrl.text = latest.equipmentNo!.trim();
      }
      if (_hdrDriverCtrl.text.trim().isEmpty && (latest.driver ?? '').trim().isNotEmpty) {
        _hdrDriverCtrl.text = latest.driver!.trim();
      }
      if (_hdrDateMs == 0) {
        _hdrDateMs = latest.lineDate;
      }
    }

    // تهيئة القيم الثابتة من آخر سطر (إذا كانت الحقول الخارجية فارغة).
    if (_lines.isNotEmpty) {
      final latest = _lines.first;
      if (_hdrEquipmentCtrl.text.trim().isEmpty && (latest.equipment ?? '').trim().isNotEmpty) {
        _hdrEquipmentCtrl.text = latest.equipment!.trim();
      }
      if (_hdrEquipmentNoCtrl.text.trim().isEmpty && (latest.equipmentNo ?? '').trim().isNotEmpty) {
        _hdrEquipmentNoCtrl.text = latest.equipmentNo!.trim();
      }
      if (_hdrDriverCtrl.text.trim().isEmpty && (latest.driver ?? '').trim().isNotEmpty) {
        _hdrDriverCtrl.text = latest.driver!.trim();
      }
      if (_hdrDateMs == 0) {
        _hdrDateMs = latest.lineDate;
      }
    }

    if (widget.autoOpenAdd && !_didAutoOpen) {
      _didAutoOpen = true;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        await _add();
      });
    }
  }

  Future<void> _add() async {
    final res = await showDialog<_LineResult>(
      context: context,
      builder: (_) => _LineDialog(
        title: 'إضافة مادة للوارد',
        defaults: _LineDefaults(
          equipment: _hdrEquipmentCtrl.text.trim().isEmpty ? null : _hdrEquipmentCtrl.text.trim(),
          equipmentNo: _hdrEquipmentNoCtrl.text.trim().isEmpty ? null : _hdrEquipmentNoCtrl.text.trim(),
          driver: _hdrDriverCtrl.text.trim().isEmpty ? null : _hdrDriverCtrl.text.trim(),
          lineDateMs: _hdrDateMs == 0 ? DateTime.now().millisecondsSinceEpoch : _hdrDateMs,
        ),
      ),
    );
    if (res == null) return;

    await _dao.addLine(
      widget.docId,
      itemName: res.itemName,
      itemCode: res.itemCode,
      qty: res.qty,
      unit: res.unit,
      equipment: res.equipment,
      equipmentNo: res.equipmentNo,
      driver: res.driver,
      lineDate: res.lineDate,
      notes: res.notes,
    );

    // ثبّت الحقول الخارجية حسب آخر إدخال.
    if ((res.equipment ?? '').trim().isNotEmpty) {
      _hdrEquipmentCtrl.text = res.equipment!.trim();
    }
    if ((res.equipmentNo ?? '').trim().isNotEmpty) {
      _hdrEquipmentNoCtrl.text = res.equipmentNo!.trim();
    }
    if ((res.driver ?? '').trim().isNotEmpty) {
      _hdrDriverCtrl.text = res.driver!.trim();
    }
    _hdrDateMs = res.lineDate;


    await _load();
  }

  Future<void> _edit(IncomingLine l) async {
    final res = await showDialog<_LineResult>(
      context: context,
      builder: (_) => _LineDialog(
        title: 'تعديل مادة',
        initial: _LineResult(
          itemName: l.itemName,
          itemCode: l.itemCode,
          qty: l.qty,
          unit: l.unit,
          equipment: l.equipment,
          equipmentNo: l.equipmentNo,
          driver: l.driver,
          lineDate: l.lineDate,
          notes: l.notes,
        ),
      ),
    );
    if (res == null) return;

    await _dao.updateLine(
      l.id,
      itemName: res.itemName,
      itemCode: res.itemCode,
      qty: res.qty,
      unit: res.unit,
      equipment: res.equipment,
      equipmentNo: res.equipmentNo,
      driver: res.driver,
      lineDate: res.lineDate,
      notes: res.notes,
    );
    await _load();
  }

  Future<void> _delete(IncomingLine l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonConfirmDeleteTitle),
        content: Text(context.l10n.commonDeleteLineQuestion(l.itemName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.commonCancel)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.commonDelete)),
        ],
      ),
    );
    if (ok != true) return;
    await _dao.deleteLine(l.id);
    await _load();
  }

  Future<void> _exit() async {
    // إذا الوصل فارغ (بدون مواد) نحذفه حتى لا يبقى ظاهر بالقوائم.
    await _dao.deleteDocIfEmpty(widget.docId);
    if (!mounted) return;
    Navigator.pop(context);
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

  List<ExcelColumn> _columns(AppLocalizations l10n) {
    return [
      const ExcelColumn(title: '#', initialWidth: 56, minWidth: 50, alignment: Alignment.center, isFixed: true),
      ExcelColumn(title: l10n.colItemName, initialWidth: 260, minWidth: 180),
      ExcelColumn(title: l10n.colItemCode, initialWidth: 120, minWidth: 90, alignment: Alignment.center),
      ExcelColumn(title: l10n.colQty, initialWidth: 110, minWidth: 90, alignment: Alignment.center),
      ExcelColumn(title: l10n.colUnit, initialWidth: 110, minWidth: 90, alignment: Alignment.center),
      ExcelColumn(title: l10n.colEquipment, initialWidth: 180, minWidth: 140),
      ExcelColumn(title: l10n.colEquipmentNo, initialWidth: 140, minWidth: 120),
      ExcelColumn(title: l10n.colDriver, initialWidth: 140, minWidth: 120),
      ExcelColumn(title: l10n.colDate, initialWidth: 140, minWidth: 120, alignment: Alignment.center),
      ExcelColumn(title: l10n.colNotes, initialWidth: 240, minWidth: 160),
      ExcelColumn(title: l10n.commonActions, initialWidth: 120, minWidth: 110, alignment: Alignment.center),
    ];
  }

  List<ExcelRow> _buildRows() {
    return [
      for (int i = 0; i < _lines.length; i++)
        ExcelRow(cells: [
          _cell('${i + 1}', alignment: Alignment.center),
          _cell(_lines[i].itemName),
          _cell(_lines[i].itemCode ?? '', alignment: Alignment.center),
          _cell(fmtNum(_lines[i].qty), alignment: Alignment.center),
          _cell(_lines[i].unit, alignment: Alignment.center),
          _cell(_lines[i].equipment ?? ''),
          _cell(_lines[i].equipmentNo ?? ''),
          _cell(_lines[i].driver ?? ''),
          _cell(fmtDate(_lines[i].lineDate), alignment: Alignment.center),
          _cell(_lines[i].notes ?? ''),
          Align(
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                ClipRect(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ActionTextButton.edit(
                          onPressed: () => _edit(_lines[i]),
                        ),
                        const SizedBox(width: 8),
                        ActionTextButton.delete(
                          onPressed: () => _delete(_lines[i]),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ]),
    ];
  }

  Widget _paginationBar() {
    final l10n = context.l10n;
    final totalPages = _total == 0 ? 1 : ((_total + _pageSize - 1) ~/ _pageSize);
    final currentPage = _total == 0 ? 0 : _page + 1;
    final canPrev = _page > 0;
    final canNext = (_page + 1) < totalPages;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Row(
        children: [
          Text('${l10n.commonTotal}: $_total'),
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
            label: Text(l10n.commonPrevious),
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
            label: Text(l10n.commonNext),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final notes = _docNotes;

    Widget metaCard() {
      if (notes == null) return const SizedBox.shrink();
      final scheme = Theme.of(context).colorScheme;

      return Card(
        elevation: 1,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.notes_rounded, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurface,
                          height: 1.35,
                        ),
                    children: [
                      TextSpan(
                        text: '${l10n.colNotes}: ',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      TextSpan(
                        text: notes,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    // لا نعرض حقول (السايق/المعدة/رقم المعدة/التاريخ) فوق الجدول.
    // يتم إدخالها عند إنشاء الوصل، وتُطبّق تلقائيًا على المواد الجديدة.

    return WillPopScope(
      onWillPop: () async {
        await _dao.deleteDocIfEmpty(widget.docId);
        return true;
      },
      child: Directionality(
        textDirection: Directionality.of(context),
        child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.incomingDocTitle(_docNo ?? widget.docId)),
          automaticallyImplyLeading: false,
          leadingWidth: 120,
          leading: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Center(
              child: ActionTextButton.back(
                onPressed: _exit,
              ),
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: TextButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(context.l10n.commonRefresh),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: Text(context.l10n.commonAddItem),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              if (!_loading) ...[
                metaCard(),
                if (notes != null) const SizedBox(height: 10),
              ],
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ExcelTable(
                        storageKey: 'incoming_doc_${widget.docId}',
                        columns: _columns(context.l10n),
                        rows: _buildRows(),
                      ),
              ),
              const SizedBox(height: 10),
              _paginationBar(),
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: ActionTextButton.finish(
                  onPressed: _exit,
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }
}

class _LineResult {
  final String itemName;
  final String? itemCode;
  final double qty;
  final String unit;
  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final int lineDate;
  final String? notes;

  const _LineResult({
    required this.itemName,
    this.itemCode,
    required this.qty,
    required this.unit,
    this.equipment,
    this.equipmentNo,
    this.driver,
    required this.lineDate,
    this.notes,
  });
}

class _LineDefaults {
  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final int? lineDateMs;

  const _LineDefaults({
    this.equipment,
    this.equipmentNo,
    this.driver,
    this.lineDateMs,
  });
}

class _LineDialog extends StatefulWidget {
  const _LineDialog({required this.title, this.initial, this.defaults});

  final String title;
  final _LineResult? initial;
  final _LineDefaults? defaults;

  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  final _items = ItemsDao();

  final _name = TextEditingController();
  final _code = TextEditingController();
  final _qty = TextEditingController();
  final _unit = TextEditingController();

  final _equipment = TextEditingController();
  final _equipmentNo = TextEditingController();
  final _driver = TextEditingController();
  final _notes = TextEditingController();

  final _nameFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _qtyFocus = FocusNode();
  final _unitFocus = FocusNode();
  final _equipmentFocus = FocusNode();
  final _equipmentNoFocus = FocusNode();
  final _driverFocus = FocusNode();
  final _notesFocus = FocusNode();

  DateTime _date = DateTime.now();

  List<String> _suggestions = const [];
  bool _loadingSuggest = false;

  @override
  void initState() {
    super.initState();
    final i = widget.initial;
    if (i != null) {
      _name.text = i.itemName;
      _code.text = i.itemCode ?? '';
      _qty.text = fmtPlainNum(i.qty);
      _unit.text = i.unit;

      _equipment.text = i.equipment ?? '';
      _equipmentNo.text = i.equipmentNo ?? '';
      _driver.text = i.driver ?? '';
      _notes.text = i.notes ?? '';

      _date = DateTime.fromMillisecondsSinceEpoch(i.lineDate);
    } else {
      _unit.text = 'NOS';

      final d = widget.defaults;
      if (d != null) {
        _equipment.text = (d.equipment ?? '').trim();
        _equipmentNo.text = (d.equipmentNo ?? '').trim();
        _driver.text = (d.driver ?? '').trim();
        if (d.lineDateMs != null && d.lineDateMs! > 0) {
          _date = DateTime.fromMillisecondsSinceEpoch(d.lineDateMs!);
        }
      }
    }
    void bump() {
      if (!mounted) return;
      setState(() {});
    }

    _name.addListener(bump);
    _code.addListener(bump);
    _qty.addListener(bump);
    _unit.addListener(bump);
    _equipment.addListener(bump);
    _equipmentNo.addListener(bump);
    _driver.addListener(bump);
    _notes.addListener(bump);

    // الاستيراد ملغي.
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _qty.dispose();
    _unit.dispose();
    _equipment.dispose();
    _equipmentNo.dispose();
    _driver.dispose();
    _notes.dispose();
    _nameFocus.dispose();
    _codeFocus.dispose();
    _qtyFocus.dispose();
    _unitFocus.dispose();
    _equipmentFocus.dispose();
    _equipmentNoFocus.dispose();
    _driverFocus.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (d == null) return;
    setState(() => _date = DateTime(d.year, d.month, d.day, _date.hour, _date.minute));
  }

  Future<void> _loadSuggest(String q) async {
    final s = q.trim();
    if (s.isEmpty) {
      setState(() => _suggestions = const []);
      return;
    }
    setState(() => _loadingSuggest = true);
    final list = await _items.suggest(s);
    if (!mounted) return;
    setState(() {
      _suggestions = list;
      _loadingSuggest = false;
    });
  }

  _LineResult? _buildResult() {
    final name = _name.text.trim();
    if (name.isEmpty) return null;

    final qty = double.tryParse(_qty.text.trim()) ?? 0;
    final unit = _unit.text.trim();

    if (qty <= 0) return null;
    if (unit.isEmpty) return null;

    final code = _code.text.trim().isEmpty ? null : _code.text.trim();

    return _LineResult(
      itemName: name,
      itemCode: code,
      qty: qty,
      unit: unit,
      equipment: _equipment.text.trim().isEmpty ? null : _equipment.text.trim(),
      equipmentNo: _equipmentNo.text.trim().isEmpty ? null : _equipmentNo.text.trim(),
      driver: _driver.text.trim().isEmpty ? null : _driver.text.trim(),
      lineDate: _date.millisecondsSinceEpoch,
      notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canSave = _buildResult() != null;

    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 720,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              focusNode: _nameFocus,
              textInputAction: TextInputAction.next,
              onSubmitted: (_) => FocusScope.of(context).requestFocus(_codeFocus),
              decoration: InputDecoration(
                labelText: context.l10n.colItemName,
                prefixIcon: const Icon(Icons.inventory_2_rounded),
                suffixIcon: _loadingSuggest ? const Padding(padding: EdgeInsets.all(10), child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))) : null,
              ),
              onChanged: _loadSuggest,
            ),
            if (_suggestions.isNotEmpty) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerRight,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final s in _suggestions.take(8))
                      ActionChip(
                        label: Text(s),
                        onPressed: () {
                          setState(() {
                            _name.text = s;
                            _suggestions = const [];
                            _code.text = '';
                          });
                        },
                      ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    focusNode: _codeFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).requestFocus(_qtyFocus),
                    decoration: InputDecoration(
                      labelText: context.l10n.colItemCode,
                      prefixIcon: Icon(Icons.qr_code_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _qty,
                    focusNode: _qtyFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).requestFocus(_unitFocus),
                    decoration: InputDecoration(
                      labelText: context.l10n.colQty,
                      prefixIcon: Icon(Icons.numbers_rounded),
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _unit,
                    focusNode: _unitFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).requestFocus(_equipmentFocus),
                    decoration: InputDecoration(
                      labelText: context.l10n.colUnit,
                      prefixIcon: Icon(Icons.straighten_rounded),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _equipment,
                    focusNode: _equipmentFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).requestFocus(_equipmentNoFocus),
                    decoration: InputDecoration(
                      labelText: '${context.l10n.colEquipment} ${context.l10n.commonOptional}',
                      prefixIcon: Icon(Icons.construction_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _equipmentNo,
                    focusNode: _equipmentNoFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).requestFocus(_driverFocus),
                    decoration: InputDecoration(
                      labelText: '${context.l10n.colEquipmentNo} ${context.l10n.commonOptional}',
                      prefixIcon: Icon(Icons.confirmation_number_rounded),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _driver,
                    focusNode: _driverFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).requestFocus(_notesFocus),
                    decoration: InputDecoration(
                      labelText: '${context.l10n.colDriver} ${context.l10n.commonOptional}',
                      prefixIcon: Icon(Icons.person_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    descendantsAreFocusable: false,
                    child: InkWell(
                      onTap: _pickDate,
                      borderRadius: BorderRadius.circular(12),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: context.l10n.colDate,
                          prefixIcon: Icon(Icons.date_range_rounded),
                        ),
                        child: Text(fmtDate(_date.millisecondsSinceEpoch)),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              focusNode: _notesFocus,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              decoration: InputDecoration(
                labelText: '${context.l10n.colNotes} ${context.l10n.commonOptional}',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.actionClose)),
        FilledButton(
          onPressed: canSave ? () => Navigator.pop(context, _buildResult()) : null,
          child: Text(context.l10n.actionSave),
        ),
      ],
    );
  }
}
