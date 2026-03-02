// lib/features/outgoing/presentation/outgoing_screen.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/data/settings_dao.dart';
import 'package:taam_warehouse/core/data/db_change_notifier.dart';
import 'package:taam_warehouse/core/widgets/excel_table.dart';
import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/core/widgets/action_text_button.dart';
import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/features/departments/data/department.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_models.dart';


enum _DocAction { open, delete }

class OutgoingScreen extends StatefulWidget {
  const OutgoingScreen({super.key});

  @override
  State<OutgoingScreen> createState() => _OutgoingScreenState();
}

class _OutgoingScreenState extends State<OutgoingScreen> {
  final _dao = OutgoingDao();
  final _deptDao = DepartmentsDao();
  final _settings = SettingsDao();

  final ScrollController _docsScroll = ScrollController();

  bool _rebuiltForScrollAttach = false;

  bool _loading = true;
  String _q = '';

  List<Department> _depts = const [];
  int? _deptId;

  int _page = 0;
  int _pageSize = 20;
  int _total = 0;

  List<OutgoingDoc> _docs = const [];
  Map<int, OutgoingDocItemsPreview> _preview = const {};
  Map<int, int> _lineCounts = const {};

  late final VoidCallback _dbListener;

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
      builder: (_) => _CreateOutgoingDocDialog(depts: depts, initialDeptId: initial),
    );
    if (res == null) return;

    await _settings.setInt(SettingsDao.lastSelectedDepartmentIdKey, res.departmentId);

    final previewNo = await _dao.peekNextDocNo(res.departmentId);
    final id = await _dao.createDoc(
      departmentId: res.departmentId,
      address: res.address,
      workSupervisor: res.workSupervisor,
      notes: res.notes,
    );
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
        builder: (_) => OutgoingDocScreen(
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

  Future<void> _deleteDoc(OutgoingDoc doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonConfirmDeleteTitle),
        content: Text(context.l10n.outgoingDeleteDocQuestion),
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
    const double wAddress = 220;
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

    DataRow rowFor(OutgoingDoc d, {required int index}) {
      final open = () => _openDocById(d.id, docNo: d.docNo);
      final cnt = _lineCounts[d.id] ?? 0;
      final prev = _preview[d.id]?.items ?? const <String>[];
      final items = prev.where((e) => e.trim().isNotEmpty).toList(growable: false);
      final itemsText = items.isEmpty ? '—' : items.join(l10n.listSeparator);
      final address = (d.address == null || d.address!.trim().isEmpty) ? '—' : d.address!.trim();

      return DataRow(
        cells: [
          DataCell(cellText(index.toString(), width: wIndex), onTap: open),
          DataCell(cellText(l10n.outgoingDocLabel(d.docNo ?? d.id), width: wReceipt, weight: FontWeight.w900), onTap: open),
          DataCell(cellText(fmtDate(d.createdAt), width: wDate), onTap: open),
          DataCell(cellText(d.departmentName, width: wProject, align: TextAlign.start), onTap: open),
          DataCell(cellText(address, width: wAddress, align: TextAlign.start), onTap: open),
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
                    DataColumn(
                      label: headerText(
                        context.l10n.colAddress,
                        width: wAddress,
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
        title: Text(context.l10n.navOutgoing),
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
                      labelText: context.l10n.outgoingSearchHint,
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
  final String? address;
  final String? workSupervisor;
  final String? notes;

  /// قيم ثابتة تُطبق تلقائيًا على سطور المواد (مع إمكانية تعديلها لكل مادة)
  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final int? headerDateMs;

  const _CreateDocResult({
    required this.departmentId,
    this.address,
    this.workSupervisor,
    this.notes,
    this.equipment,
    this.equipmentNo,
    this.driver,
    this.headerDateMs,
  });
}

class _CreateOutgoingDocDialog extends StatefulWidget {
  const _CreateOutgoingDocDialog({required this.depts, required this.initialDeptId});

  final List<Department> depts;
  final int? initialDeptId;

  @override
  State<_CreateOutgoingDocDialog> createState() => _CreateOutgoingDocDialogState();
}

class _CreateOutgoingDocDialogState extends State<_CreateOutgoingDocDialog> {
  int? _deptId;

  final _address = TextEditingController();
  final _workSupervisor = TextEditingController();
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
    _address.dispose();
    _workSupervisor.dispose();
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
      title: Text(context.l10n.outgoingNewDocTitle),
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
              controller: _address,
              decoration: InputDecoration(
                labelText: context.l10n.outgoingAddressOptional,
                prefixIcon: Icon(Icons.location_on_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _workSupervisor,
              decoration: InputDecoration(
                labelText: context.l10n.outgoingWorkSupervisorOptional,
                prefixIcon: Icon(Icons.supervisor_account_rounded),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _notes,
              decoration: InputDecoration(
                labelText: context.l10n.fieldNotesOptional,
                prefixIcon: Icon(Icons.notes_rounded),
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
                      address: _address.text.trim().isEmpty ? null : _address.text.trim(),
                      workSupervisor: _workSupervisor.text.trim().isEmpty ? null : _workSupervisor.text.trim(),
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


class OutgoingDocScreen extends StatefulWidget {
  const OutgoingDocScreen({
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
  State<OutgoingDocScreen> createState() => _OutgoingDocScreenState();
}

class _OutgoingDocScreenState extends State<OutgoingDocScreen> {
  final _dao = OutgoingDao();

  bool _loading = true;

  OutgoingDoc? _doc;

  int _page = 0;
  int _pageSize = 50;
  int _total = 0;
  List<OutgoingLine> _lines = const [];

  bool _didAutoOpen = false;

  String? _defaultEquipment;
  String? _defaultEquipmentNo;
  String? _defaultDriver;
  int _defaultDateMs = DateTime.now().millisecondsSinceEpoch;


  @override
  void initState() {
    super.initState();
    _defaultEquipment = widget.defaultEquipment;
    _defaultEquipmentNo = widget.defaultEquipmentNo;
    _defaultDriver = widget.defaultDriver;
    if (widget.defaultDateMs != null) _defaultDateMs = widget.defaultDateMs!;
    _load();
  }

  Future<void> _showError(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonAlertTitle),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonOk),
          ),
        ],
      ),
    );
  }

  Future<void> _load() async {
    setState(() => _loading = true);

    final doc = await _dao.getDocById(widget.docId);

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
      _doc = doc;
      _total = total;
      _page = safePage;
      _lines = rows;
      _loading = false;
    });


    // تذكّر حقول الوصل لنفس الوصل فقط: عند فتح الوصل مرة ثانية نأخذها من آخر مادة.
    if (rows.isNotEmpty) {
      final latest = rows.first;
      final eq = (latest.equipment ?? '').trim();
      final eqNo = (latest.equipmentNo ?? '').trim();
      final dr = (latest.driver ?? '').trim();
      if (eq.isNotEmpty) _defaultEquipment = eq;
      if (eqNo.isNotEmpty) _defaultEquipmentNo = eqNo;
      if (dr.isNotEmpty) _defaultDriver = dr;
      _defaultDateMs = latest.lineDate;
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
        title: 'إضافة مادة للصادر',
        docId: widget.docId,
        defaultEquipment: _defaultEquipment,
        defaultEquipmentNo: _defaultEquipmentNo,
        defaultDriver: _defaultDriver,
        defaultDateMs: _defaultDateMs,
        onDefaultsChanged: (d) {
          _defaultEquipment = d.equipment;
          _defaultEquipmentNo = d.equipmentNo;
          _defaultDriver = d.driver;
          _defaultDateMs = d.lineDate;
        },
      ),
    );
    if (res == null) return;

    try {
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
      await _load();
    } on ArgumentError catch (e) {
      await _showError(e.message?.toString() ?? e.toString());
    } catch (e) {
      await _showError(e.toString());
    }
  }

  Future<void> _edit(OutgoingLine l) async {
    final res = await showDialog<_LineResult>(
      context: context,
      builder: (_) => _LineDialog(
        title: 'تعديل مادة',
        docId: widget.docId,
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

    try {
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
    } on ArgumentError catch (e) {
      await _showError(e.message?.toString() ?? e.toString());
    } catch (e) {
      await _showError(e.toString());
    }
  }

  Future<void> _delete(OutgoingLine l) async {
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
    final doc = _doc;
    final address = (doc?.address == null || doc!.address!.trim().isEmpty) ? null : doc.address!.trim();
    final docNotes = (doc?.notes == null || doc!.notes!.trim().isEmpty) ? null : doc.notes!.trim();
    final workSupervisor = (doc?.workSupervisor == null || doc!.workSupervisor!.trim().isEmpty)
        ? null
        : doc.workSupervisor!.trim();

    Widget metaCard() {
      if (address == null && workSupervisor == null && docNotes == null) return const SizedBox.shrink();

      final scheme = Theme.of(context).colorScheme;

      Widget metaRow({
        required IconData icon,
        required String label,
        required String value,
        bool boldValue = false,
      }) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: scheme.onSurfaceVariant),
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
                      text: '$label: ',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    TextSpan(
                      text: value,
                      style: TextStyle(
                        fontWeight: boldValue ? FontWeight.w900 : FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      }

      return Card(
        elevation: 1,
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (address != null)
                metaRow(
                  icon: Icons.location_on_rounded,
                  label: l10n.colAddress,
                  value: address,
                  boldValue: true,
                ),
              if (address != null && workSupervisor != null) const SizedBox(height: 10),
              if (workSupervisor != null)
                metaRow(
                  icon: Icons.supervisor_account_rounded,
                  label: l10n.colWorkSupervisor,
                  value: workSupervisor,
                  boldValue: true,
                ),
              if (workSupervisor != null && docNotes != null) const SizedBox(height: 10),
              if (address != null && docNotes != null && workSupervisor == null) const SizedBox(height: 10),
              if (docNotes != null)
                metaRow(
                  icon: Icons.notes_rounded,
                  label: l10n.colNotes,
                  value: docNotes,
                ),
            ],
          ),
        ),
      );
    }

    return WillPopScope(
      onWillPop: () async {
        await _dao.deleteDocIfEmpty(widget.docId);
        return true;
      },
      child: Directionality(
        textDirection: Directionality.of(context),
        child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.outgoingDocTitle(_doc?.docNo ?? widget.docNo ?? widget.docId)),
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
                label: Text(l10n.commonRefresh),
              ),
            ),
            const SizedBox(width: 8),
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.commonAddItem),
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
                if (address != null || docNotes != null) const SizedBox(height: 10),
              ],
              Expanded(
                child: _loading
                    ? const Center(child: CircularProgressIndicator())
                    : ExcelTable(
                        storageKey: 'outgoing_doc_${widget.docId}',
                        columns: _columns(l10n),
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

class _LineDialog extends StatefulWidget {
  const _LineDialog({
    required this.title,
    required this.docId,
    this.initial,
    this.defaultEquipment,
    this.defaultEquipmentNo,
    this.defaultDriver,
    this.defaultDateMs,
    this.onDefaultsChanged,
  });

  final String title;
  final int docId;
  final _LineResult? initial;

  final String? defaultEquipment;
  final String? defaultEquipmentNo;
  final String? defaultDriver;
  final int? defaultDateMs;
  final void Function(_LineResult defaults)? onDefaultsChanged;

  @override
  State<_LineDialog> createState() => _LineDialogState();
}

class _LineDialogState extends State<_LineDialog> {
  final _items = ItemsDao();
  final _outgoingDao = OutgoingDao();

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

  bool _saving = false;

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

      if ((widget.defaultEquipment ?? '').trim().isNotEmpty) {
        _equipment.text = widget.defaultEquipment!.trim();
      }
      if ((widget.defaultEquipmentNo ?? '').trim().isNotEmpty) {
        _equipmentNo.text = widget.defaultEquipmentNo!.trim();
      }
      if ((widget.defaultDriver ?? '').trim().isNotEmpty) {
        _driver.text = widget.defaultDriver!.trim();
      }
      _date = DateTime.fromMillisecondsSinceEpoch(
        widget.defaultDateMs ?? DateTime.now().millisecondsSinceEpoch,
      );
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
    // الصادر: الاقتراحات فقط من المواد الموجودة في الوارد.
    final list = await _items.suggestFromIncomingOnly(s, limit: 12);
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

  String _fmtQtyLocal(double v) {
    final isInt = (v - v.round()).abs() < 0.000001;
    return isInt ? v.round().toString() : v.toStringAsFixed(2);
  }

  Future<void> _showStockError(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonAlertTitle),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(context.l10n.commonOk),
          ),
        ],
      ),
    );
  }

  Future<void> _trySave() async {
    final r = _buildResult();
    if (r == null) return;

    setState(() => _saving = true);
    try {
      final isEdit = widget.initial != null;
      final entered = r.qty;

      if (!isEdit) {
        final available = await _outgoingDao.availableQtyForDoc(
          widget.docId,
          itemName: r.itemName,
          unit: r.unit,
          itemCode: r.itemCode,
        );

        if (entered > available) {
          final l = context.l10n.languageCode;
          final msg = (l == 'en')
              ? 'Requested quantity (${_fmtQtyLocal(entered)}) is greater than available stock (${_fmtQtyLocal(available)}). Please adjust the quantity.'
              : 'الكمية المطلوبة (${_fmtQtyLocal(entered)}) أكبر من الكمية الموجودة بالمخزن (${_fmtQtyLocal(available)}). عدّل الكمية.';
          await _showStockError(msg);
          return;
        }
      } else {
        final oldQty = widget.initial!.qty;
        final maxAllowed = await _outgoingDao.maxAllowedQtyForDocEdit(
          widget.docId,
          itemName: r.itemName,
          unit: r.unit,
          itemCode: r.itemCode,
          oldQty: oldQty,
        );

        if (entered > maxAllowed) {
          final l = context.l10n.languageCode;
          final msg = (l == 'en')
              ? 'Requested quantity (${_fmtQtyLocal(entered)}) exceeds the allowed amount (${_fmtQtyLocal(maxAllowed)}) after accounting for the current line. Please adjust the quantity.'
              : 'الكمية المطلوبة (${_fmtQtyLocal(entered)}) أكبر من الحد المسموح (${_fmtQtyLocal(maxAllowed)}) بعد احتساب السطر الحالي. عدّل الكمية.';
          await _showStockError(msg);
          return;
        }
      }

      if (!mounted) return;
      if (widget.initial == null) {
        widget.onDefaultsChanged?.call(r);
      }
      Navigator.pop(context, r);
    } finally {
      if (!mounted) return;
      setState(() => _saving = false);
    }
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
                    readOnly: true,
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
          onPressed: (canSave && !_saving) ? _trySave : null,
          child: Text(context.l10n.actionSave),
        ),
      ],
    );
  }
}
