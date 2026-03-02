// lib/features/outgoing/presentation/outgoing_doc_dialog.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';

import 'package:taam_warehouse/core/widgets/action_text_button.dart';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:taam_warehouse/features/outgoing/presentation/pdf/outgoing_receipt_pdf.dart';
import 'package:taam_warehouse/core/utils/file_open.dart';

import 'package:taam_warehouse/core/widgets/excel_table.dart';
import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/features/departments/data/department.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_models.dart';
import 'package:taam_warehouse/features/outgoing/presentation/outgoing_line_form_dialog.dart';
import 'package:taam_warehouse/core/data/settings_dao.dart';
import 'dart:convert';

class OutgoingDocDialog extends StatefulWidget {
  const OutgoingDocDialog({super.key, required this.docId, this.allowTemporaryReceipts = true});

  final bool allowTemporaryReceipts;

  final int docId;

  @override
  State<OutgoingDocDialog> createState() => _OutgoingDocDialogState();
}

class _OutgoingDocDialogState extends State<OutgoingDocDialog> {
  final _dao = OutgoingDao();
  final _items = ItemsDao();
  final _deptDao = DepartmentsDao();

  bool _loading = true;
  OutgoingDocRow? _doc;
  List<Department> _depts = const [];
  List<OutgoingLine> _lines = const [];

  int? _deptId;
  bool _temporary = false;
  String _status = 'open';

  final _receiverCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  static const String _kLastOutgoingHeaderDefaultsKey = 'last_outgoing_header_defaults_v1';

  final _settings = SettingsDao();

  // حقول ثابتة على مستوى الوصل (تتطبق تلقائيًا على المواد الجديدة).
  final _hdrEquipmentCtrl = TextEditingController();
  final _hdrEquipmentNoCtrl = TextEditingController();
  final _hdrDriverCtrl = TextEditingController();
  int _hdrDateMs = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _receiverCtrl.dispose();
    _notesCtrl.dispose();
    _hdrEquipmentCtrl.dispose();
    _hdrEquipmentNoCtrl.dispose();
    _hdrDriverCtrl.dispose();
    super.dispose();
  }

  // ملاحظة: حقول السايق/المعدة/رقم المعدة/التاريخ تُدخل عند إنشاء الوصل
  // وتُطبّق تلقائيًا على المواد الجديدة. لا نعرضها هنا لتقليل الازدحام.

  Future<void> _load() async {
    setState(() => _loading = true);

    final row = await _dao.getDocRowById(widget.docId);
    final depts = await _deptDao.getAll();
    final lines = await _dao.listLines(widget.docId);

    setState(() {
      _doc = row;
      _depts = depts;
      _lines = lines;

      if (row != null) {
        _deptId = row.doc.departmentId;
        _temporary = row.doc.docType == 'temporary';
        _status = row.doc.status;
        _receiverCtrl.text = row.doc.receiver ?? '';
        _notesCtrl.text = row.doc.notes ?? '';
      }

      _loading = false;
    });

    // تحميل القيم المحفوظة آخر مرة (لتبقى ثابتة حتى بعد الخروج والرجوع).
    await _loadSavedHeaderDefaults();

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
  }

  Future<void> _loadSavedHeaderDefaults() async {
    try {
      final s = await _settings.getString(_kLastOutgoingHeaderDefaultsKey);
      if (s == null || s.trim().isEmpty) return;
      final m = jsonDecode(s) as Map<String, dynamic>;
      final eq = (m['equipment'] as String?)?.trim();
      final eqNo = (m['equipmentNo'] as String?)?.trim();
      final dr = (m['driver'] as String?)?.trim();
      final date = m['dateMs'];

      if (_hdrEquipmentCtrl.text.trim().isEmpty && (eq ?? '').isNotEmpty) {
        _hdrEquipmentCtrl.text = eq!;
      }
      if (_hdrEquipmentNoCtrl.text.trim().isEmpty && (eqNo ?? '').isNotEmpty) {
        _hdrEquipmentNoCtrl.text = eqNo!;
      }
      if (_hdrDriverCtrl.text.trim().isEmpty && (dr ?? '').isNotEmpty) {
        _hdrDriverCtrl.text = dr!;
      }
      if (_hdrDateMs == 0 && date is int) {
        _hdrDateMs = date;
      }
    } catch (_) {
      // تجاهل أي خطأ parsing لضمان عدم تعطّل الشاشة.
    }
  }

  Future<void> _saveHeaderDefaultsToSettings() async {
    final payload = <String, dynamic>{
      'equipment': _hdrEquipmentCtrl.text.trim(),
      'equipmentNo': _hdrEquipmentNoCtrl.text.trim(),
      'driver': _hdrDriverCtrl.text.trim(),
      'dateMs': _hdrDateMs == 0 ? DateTime.now().millisecondsSinceEpoch : _hdrDateMs,
    };
    await _settings.setString(_kLastOutgoingHeaderDefaultsKey, jsonEncode(payload));
  }

  Future<void> _saveHeader() async {
    if (_deptId == null) return;

    await _dao.updateDoc(
      widget.docId,
      departmentId: _deptId,
      temporary: _temporary,
      receiver: _receiverCtrl.text.trim().isEmpty ? null : _receiverCtrl.text.trim(),
      notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
    );

    await _load();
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

Future<void> _addLine() async {
    final res = await showDialog<OutgoingLineFormResult>(
      context: context,
      builder: (_) => OutgoingLineFormDialog(
        docId: widget.docId,
        itemsDao: _items,
        title: 'إضافة مادة صادر',
        defaultEquipment: _hdrEquipmentCtrl.text.trim().isEmpty ? null : _hdrEquipmentCtrl.text.trim(),
        defaultEquipmentNo: _hdrEquipmentNoCtrl.text.trim().isEmpty ? null : _hdrEquipmentNoCtrl.text.trim(),
        defaultDriver: _hdrDriverCtrl.text.trim().isEmpty ? null : _hdrDriverCtrl.text.trim(),
        defaultDateMs: _hdrDateMs == 0 ? DateTime.now().millisecondsSinceEpoch : _hdrDateMs,
      ),
    );
    if (res == null) return;

    try {
      await _dao.addLine(
        widget.docId,
        itemName: res.itemName,
        qty: res.qty,
        unit: res.unit,
        itemCode: res.itemCode,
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

      await _saveHeaderDefaultsToSettings();

      await _load();
    } on ArgumentError catch (e) {
      await _showError(e.message?.toString() ?? e.toString());
    } catch (e) {
      await _showError(e.toString());
    }
}

  Future<void> _editLine(OutgoingLine line) async {
    final res = await showDialog<OutgoingLineFormResult>(
      context: context,
      builder: (_) => OutgoingLineFormDialog(
        docId: widget.docId,
        itemsDao: _items,
        title: 'تعديل مادة الصادر',
        initialItemName: line.itemName,
        initialItemCode: line.itemCode,
        initialQty: line.qty,
        initialUnit: line.unit,
        initialEquipment: line.equipment,
        initialEquipmentNo: line.equipmentNo,
        initialDriver: line.driver,
        initialDateMs: line.lineDate,
        initialNotes: line.notes,
      ),
    );
    if (res == null) return;

    final lineId = line.id;
    if (lineId == null) {
      await _showError('تعذر تعديل المادة لأن المعرّف غير موجود.');
      return;
    }

    try {
      await _dao.updateLine(
        lineId,
        itemName: res.itemName,
        qty: res.qty,
        unit: res.unit,
        itemCode: res.itemCode,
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

  Future<void> _deleteLine(OutgoingLine line) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonConfirmDeleteTitle),
        content: Text(context.l10n.commonDeleteLineQuestion(line.itemName)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.actionClose)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.actionDelete)),
        ],
      ),
    );
    if (ok != true) return;
    await _dao.deleteLine(line.id);
    await _load();
  }

  Future<void> _returnQty(OutgoingLine line) async {
    if (!_temporary || _status != 'open') return;

    final res = await showDialog<double>(
      context: context,
      builder: (_) => _ReturnQtyDialog(line: line),
    );
    if (res == null) return;

    await _dao.returnQty(line.id, res);
    await _load();
  }

  Future<void> _closeTemporaryDoc({required bool moveToLostDamaged}) async {
    if (!_temporary || _status != 'open') return;

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.tempOutgoingCloseTitle),
        content: Text(
          moveToLostDamaged
              ? context.l10n.tempOutgoingCloseMsgLost
              : context.l10n.tempOutgoingCloseMsgSameDept,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.actionClose)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.commonConfirm)),
        ],
      ),
    );
    if (ok != true) return;

    await _dao.closeTemporaryDoc(widget.docId, moveRemainingToLostDamaged: moveToLostDamaged);
    await _load();
  }


  Future<void> _exportPdf() async {
    if (_doc == null) return;

    try {
      final doc = _doc!.doc;
      if (doc.isTemporary && !widget.allowTemporaryReceipts) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.tempOutgoingOnlySnack)),
        );
        return;
      }


      final projectName = _doc!.departmentName;
      final receiver = _receiverCtrl.text.trim();

      final bytes = await OutgoingReceiptPdf.buildBytes(
        docId: doc.id,
        createdAtMs: doc.createdAt,
        projectName: projectName,
        receiverName: receiver,
        isTemporary: doc.isTemporary,
        lines: _lines,
        workSupervisorName: doc.workSupervisor,

        receiptNotes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      );

      final path = await FilePicker.platform.saveFile(
        dialogTitle: context.l10n.stockSavePdf,
        fileName: 'outgoing_${doc.id}.pdf',
        type: FileType.custom,
        allowedExtensions: const ['pdf'],
      );

      if (path == null || path.trim().isEmpty) return;

      final file = File(path);
      await file.writeAsBytes(bytes, flush: true);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${context.l10n.pdfExported} ${file.path}'),
          action: SnackBarAction(
            label: context.l10n.commonOpen,
            onPressed: () async {
              try {
                await openFileWithDefaultApp(file.path);
              } catch (_) {}
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${context.l10n.pdfExportFailed} $e')),
      );
    }
  }


  List<ExcelColumn> _buildColumns() {
    final base = <ExcelColumn>[
      const ExcelColumn(title: '#', initialWidth: 56, minWidth: 50, alignment: Alignment.center),
      const ExcelColumn(title: 'اسم المادة', initialWidth: 260, minWidth: 180),
      const ExcelColumn(title: 'الكود', initialWidth: 130, minWidth: 110, alignment: Alignment.center),
      const ExcelColumn(
        title: 'الكمية',
        initialWidth: 110,
        compactInitialWidth: 90,
        minWidth: 78,
        alignment: Alignment.center,
        isNumeric: true,
      ),
      const ExcelColumn(
        title: 'الوحدة',
        initialWidth: 110,
        compactInitialWidth: 90,
        minWidth: 78,
        alignment: Alignment.center,
        isFixed: true,
      ),
      const ExcelColumn(title: 'المعدة', initialWidth: 180, minWidth: 140),
      const ExcelColumn(title: 'رقم المعدة', initialWidth: 140, minWidth: 120, alignment: Alignment.center),
      const ExcelColumn(title: 'السايق', initialWidth: 140, minWidth: 120),
      const ExcelColumn(
        title: 'التاريخ',
        initialWidth: 130,
        compactInitialWidth: 112,
        minWidth: 100,
        alignment: Alignment.center,
        isFixed: true,
      ),
      const ExcelColumn(title: 'ملاحظات', initialWidth: 300, minWidth: 200),
    ];

    if (_temporary) {
      base.addAll([
        const ExcelColumn(
          title: 'المُرجع',
          initialWidth: 110,
          compactInitialWidth: 90,
          minWidth: 78,
          alignment: Alignment.center,
          isNumeric: true,
          isFixed: true,
        ),
        const ExcelColumn(
          title: 'المتبقي',
          initialWidth: 110,
          compactInitialWidth: 90,
          minWidth: 78,
          alignment: Alignment.center,
          isNumeric: true,
          isFixed: true,
        ),
      ]);
    }

    base.add(const ExcelColumn(title: 'إجراءات', initialWidth: 170, minWidth: 150, alignment: Alignment.center));
    return base;
  }

  List<ExcelRow> _buildRows() {
    return [
      for (int i = 0; i < _lines.length; i++)
        _buildRow(i + 1, _lines[i]),
    ];
  }

  ExcelRow _buildRow(int index, OutgoingLine l) {
    final returned = l.returnedQty;
    final remaining = l.remainingNotReturned;

    final actions = Wrap(
      spacing: 8,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        if (_temporary && _status == 'open')
          ActionTextButton(
            label: 'إرجاع',
            color: const Color(0xFF0F766E),
            icon: Icons.keyboard_return_rounded,
            onPressed: () => _returnQty(l),
          ),
        ActionTextButton.edit(onPressed: () => _editLine(l)),
        ActionTextButton.delete(onPressed: () => _deleteLine(l)),
      ],
    );

    final cells = <Widget>[
      Text(index.toString()),
      Text(l.itemName, maxLines: 1, overflow: TextOverflow.ellipsis),
      Text((l.itemCode ?? '').trim().isEmpty ? '-' : l.itemCode!.trim()),
      Text(fmtNum(l.qty)),
      Text(l.unit),
      Text((l.equipment ?? '').trim().isEmpty ? '-' : l.equipment!.trim(), maxLines: 1, overflow: TextOverflow.ellipsis),
      Text((l.equipmentNo ?? '').trim().isEmpty ? '-' : l.equipmentNo!.trim()),
      Text((l.driver ?? '').trim().isEmpty ? '-' : l.driver!.trim(), maxLines: 1, overflow: TextOverflow.ellipsis),
      Text(fmtDate(l.lineDate)),
      Text((l.notes ?? '').trim().isEmpty ? '-' : l.notes!.trim(), maxLines: 1, overflow: TextOverflow.ellipsis),
    ];

    if (_temporary) {
      cells.addAll([
        Text(fmtNum(returned)),
        Text(fmtNum(remaining)),
      ]);
    }

    cells.add(actions);
    return ExcelRow(cells: cells);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog.fullscreen(
      child: Directionality(
        textDirection: Directionality.of(context),
        child: Scaffold(
          appBar: AppBar(
            title: Text(context.l10n.outgoingDocTitle(widget.docId)),

            leadingWidth: 120,
            leading: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Center(
                child: ActionTextButton.back(
                  onPressed: () => Navigator.pop(context),
                ),
              ),
            ),

            actions: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ActionTextButton.save(
                  onPressed: () async {
                    await _saveHeader();
                    if (!mounted) return;
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(context.l10n.commonSaved)));
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ActionTextButton.pdf(
                  onPressed: _exportPdf,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: ActionTextButton.close(
                  onPressed: () => Navigator.pop(context),
                ),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: DropdownButtonFormField<int>(
                                      value: _deptId,
                                      items: _depts
                                          .where((d) => d.name.trim().isNotEmpty)
                                          .map((d) => DropdownMenuItem<int>(value: d.id, child: Text(d.name)))
                                          .toList(),
                                      onChanged: (v) => setState(() => _deptId = v),
                                      decoration: InputDecoration(
                                        labelText: context.l10n.commonProject,
                                        prefixIcon: Icon(Icons.apartment_rounded),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                      decoration: BoxDecoration(
                                        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            _temporary ? Icons.timelapse_rounded : Icons.verified_rounded,
                                            size: 18,
                                            color: scheme.onSurface,
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            _temporary ? 'مؤقت' : 'دائمي',
                                            style: const TextStyle(fontWeight: FontWeight.w900),
                                          ),
                                          const SizedBox(width: 10),
                                          if (_temporary)
                                            Text(
                                              'الحالة: ${_status == 'open' ? 'مفتوح' : 'مغلق'}',
                                              style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
                                            ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _receiverCtrl,
                                decoration: InputDecoration(
                                  labelText: '${context.l10n.colReceiver} ${context.l10n.commonOptional}',
                                  prefixIcon: Icon(Icons.person_outline_rounded),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: _notesCtrl,
                                maxLines: 2,
                                decoration: InputDecoration(
                                  labelText: context.l10n.outgoingReceiptNotesLabel,
                                  prefixIcon: Icon(Icons.note_alt_outlined),
                                ),
                              ),
                              const SizedBox(height: 10),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'تاريخ الإنشاء: ${_doc == null ? '-' : fmtDate(_doc!.doc.createdAt)}',
                                  style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w600),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          FilledButton.icon(
                            onPressed: _addLine,
                            icon: const Icon(Icons.add),
                            label: Text(context.l10n.outgoingAddItem),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'عدد الأمادة: ${_lines.length}',
                            style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
                          ),
                          const Spacer(),
                          if (_temporary)
                            Text(
                              _status == 'open' ? 'مؤقت مفتوح' : 'مؤقت مغلق',
                              style: TextStyle(
                                color: _status == 'open' ? scheme.primary : scheme.onSurfaceVariant,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, c) {
                            return ExcelTable(
                              storageKey: 'outgoing_doc_lines_table',
                              columns: _buildColumns(),
                              rows: _buildRows(),
                              minTableWidth: c.maxWidth,
                              emptyText: 'لا توجد أمادة',
                            );
                          },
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

class _ReturnQtyDialog extends StatefulWidget {
  const _ReturnQtyDialog({required this.line});
  final OutgoingLine line;

  @override
  State<_ReturnQtyDialog> createState() => _ReturnQtyDialogState();
}

class _ReturnQtyDialogState extends State<_ReturnQtyDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final v = double.tryParse(_ctrl.text.trim()) ?? 0;
    if (v <= 0) return;
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final max = widget.line.remainingNotReturned;
    return AlertDialog(
      title: Text(context.l10n.returnTitle),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('${context.l10n.returnItemLabel} ${widget.line.itemName}'),
            const SizedBox(height: 8),
            Text('${context.l10n.returnAvailableLabel} ${fmtNum(max)} ${widget.line.unit}'),
            const SizedBox(height: 12),
            TextField(
              controller: _ctrl,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: context.l10n.returnQtyLabel,
                prefixIcon: Icon(Icons.keyboard_return_rounded),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.actionClose)),
        FilledButton(onPressed: _save, child: Text(context.l10n.actionSave)),
      ],
    );
  }
}
