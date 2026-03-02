// lib/features/outgoing/presentation/outgoing_line_form_dialog.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:flutter_typeahead/flutter_typeahead.dart';

import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/features/items/data/items_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_dao.dart';

class OutgoingLineFormResult {
  final String itemName;
  final String? itemCode;
  final double qty;
  final String unit;
  final String? equipment;
  final String? equipmentNo;
  final String? driver;
  final int lineDate;
  final String? notes;

  const OutgoingLineFormResult({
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

class OutgoingLineFormDialog extends StatefulWidget {
  const OutgoingLineFormDialog({
    super.key,
    required this.docId,
    required this.itemsDao,
    required this.title,
    this.initialItemName,
    this.initialItemCode,
    this.initialQty,
    this.initialUnit,
    this.initialEquipment,
    this.initialEquipmentNo,
    this.initialDriver,
    this.initialDateMs,
    this.initialNotes,

    this.defaultEquipment,
    this.defaultEquipmentNo,
    this.defaultDriver,
    this.defaultDateMs,
  });

  final int docId;
  final ItemsDao itemsDao;
  final String title;

  final String? initialItemName;
  final String? initialItemCode;
  final double? initialQty;
  final String? initialUnit;
  final String? initialEquipment;
  final String? initialEquipmentNo;
  final String? initialDriver;
  final int? initialDateMs;
  final String? initialNotes;

  // Defaults تُستخدم فقط عند الإضافة (وليس عند التعديل).
  final String? defaultEquipment;
  final String? defaultEquipmentNo;
  final String? defaultDriver;
  final int? defaultDateMs;

  @override
  State<OutgoingLineFormDialog> createState() => _OutgoingLineFormDialogState();
}

class _OutgoingLineFormDialogState extends State<OutgoingLineFormDialog> {
  late final TextEditingController _itemCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _unitCtrl;
  late final TextEditingController _equipmentCtrl;
  late final TextEditingController _equipmentNoCtrl;
  late final TextEditingController _driverCtrl;
  late final TextEditingController _notesCtrl;

  final _outgoingDao = OutgoingDao();

  final _qtyFocus = FocusNode();
  final _codeFocus = FocusNode();
  final _unitFocus = FocusNode();
  final _equipmentFocus = FocusNode();
  final _equipmentNoFocus = FocusNode();
  final _driverFocus = FocusNode();
  final _notesFocus = FocusNode();

  late int _dateMs;

  @override
  void initState() {
    super.initState();
    _itemCtrl = TextEditingController(text: widget.initialItemName ?? '');
    _codeCtrl = TextEditingController(text: widget.initialItemCode ?? '');
    _qtyCtrl = TextEditingController(text: widget.initialQty == null ? '' : (widget.initialQty!).toString());
    _unitCtrl = TextEditingController(text: widget.initialUnit ?? '');

    final isEdit = widget.initialItemName != null;
    final eq = isEdit ? widget.initialEquipment : (widget.defaultEquipment ?? widget.initialEquipment);
    final eqNo = isEdit ? widget.initialEquipmentNo : (widget.defaultEquipmentNo ?? widget.initialEquipmentNo);
    final drv = isEdit ? widget.initialDriver : (widget.defaultDriver ?? widget.initialDriver);

    _equipmentCtrl = TextEditingController(text: (eq ?? '').trim());
    _equipmentNoCtrl = TextEditingController(text: (eqNo ?? '').trim());
    _driverCtrl = TextEditingController(text: (drv ?? '').trim());
    _notesCtrl = TextEditingController(text: widget.initialNotes ?? '');

    final defaultDate = widget.defaultDateMs;
    _dateMs = widget.initialDateMs ?? (defaultDate != null && defaultDate > 0 ? defaultDate : DateTime.now().millisecondsSinceEpoch);
  }

  @override
  void dispose() {
    _itemCtrl.dispose();
    _codeCtrl.dispose();
    _qtyCtrl.dispose();
    _unitCtrl.dispose();
    _equipmentCtrl.dispose();
    _equipmentNoCtrl.dispose();
    _driverCtrl.dispose();
    _notesCtrl.dispose();
    _qtyFocus.dispose();
    _codeFocus.dispose();
    _unitFocus.dispose();
    _equipmentFocus.dispose();
    _equipmentNoFocus.dispose();
    _driverFocus.dispose();
    _notesFocus.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final initial = DateTime.fromMillisecondsSinceEpoch(_dateMs);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _dateMs = DateTime(picked.year, picked.month, picked.day).millisecondsSinceEpoch;
    });
  }

  void _showErr(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  String _fmtQtyLocal(double v) {
    final isInt = (v - v.round()).abs() < 0.000001;
    return isInt ? v.round().toString() : v.toStringAsFixed(2);
  }

  Future<void> _save() async {
    final name = _itemCtrl.text.trim();
    final code = _codeCtrl.text.trim().isEmpty ? null : _codeCtrl.text.trim();
    final unitRaw = _unitCtrl.text.trim();
    final qty = double.tryParse(_qtyCtrl.text.trim()) ?? 0;
    final equipment = _equipmentCtrl.text.trim().isEmpty ? null : _equipmentCtrl.text.trim();
    final equipmentNo = _equipmentNoCtrl.text.trim().isEmpty ? null : _equipmentNoCtrl.text.trim();
    final driver = _driverCtrl.text.trim().isEmpty ? null : _driverCtrl.text.trim();
    final notes = _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim();

    if (name.isEmpty) {
      _showErr('رجاءً أدخل اسم المادة');
      return;
    }
    if (qty <= 0) {
      _showErr('رجاءً أدخل كمية صحيحة');
      return;
    }

    // وحدة الصادر يجب أن تتطابق مع الوارد.
    // إذا لأي سبب كانت فارغة نخليها '-' حتى ما نكسر الإدخال.
    final unit = unitRaw.isEmpty ? '-' : unitRaw;

    // منع السالب: فحص قبل إغلاق النافذة حتى يقدر المستخدم يعدّل الكمية فورًا.
    final available = await _outgoingDao.availableQtyForDoc(
      widget.docId,
      itemName: name,
      unit: unit,
      itemCode: code,
    );
    if (qty > available) {
      final l = context.l10n.languageCode;
      final msg = (l == 'en')
          ? 'Requested quantity (${_fmtQtyLocal(qty)}) is greater than available stock (${_fmtQtyLocal(available)}).'
          : 'الكمية المطلوبة (${_fmtQtyLocal(qty)}) أكبر من الكمية الموجودة بالمخزن (${_fmtQtyLocal(available)}).';
      _showErr(msg);
      return;
    }

    Navigator.pop(
      context,
      OutgoingLineFormResult(
        itemName: name,
        itemCode: code,
        qty: qty,
        unit: unit,
        equipment: equipment,
        equipmentNo: equipmentNo,
        driver: driver,
        lineDate: _dateMs,
        notes: notes,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 560,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TypeAheadField<String>(
              controller: _itemCtrl,
              // الصادر: الاقتراحات فقط من المواد الموجودة في الوارد.
              suggestionsCallback: (pattern) => widget.itemsDao.suggestFromIncomingOnly(pattern, limit: 4),
              itemBuilder: (context, s) => ListTile(title: Text(s)),
              onSelected: (s) {
                _itemCtrl.text = s;
              },
              emptyBuilder: (context) => const SizedBox.shrink(),
              builder: (context, controller, focusNode) {
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  textInputAction: TextInputAction.next,
                  onSubmitted: (_) => FocusScope.of(context).requestFocus(_codeFocus),
                  decoration: InputDecoration(
                    labelText: context.l10n.colItemName,
                    prefixIcon: Icon(Icons.inventory_2_outlined),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeCtrl,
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
                    controller: _qtyCtrl,
                    focusNode: _qtyFocus,
                    textInputAction: TextInputAction.next,
                    onSubmitted: (_) => FocusScope.of(context).requestFocus(_unitFocus),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: context.l10n.colQty,
                      prefixIcon: Icon(Icons.numbers_rounded),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _unitCtrl,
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
                    controller: _equipmentCtrl,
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
                    controller: _equipmentNoCtrl,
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
                    controller: _driverCtrl,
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
                        child: Row(
                          children: [
                            Text(fmtDate(_dateMs)),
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
            const SizedBox(height: 10),
            TextField(
              controller: _notesCtrl,
              focusNode: _notesFocus,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              maxLines: 2,
              decoration: InputDecoration(
                labelText: '${context.l10n.colNotes} ${context.l10n.commonOptional}',
                prefixIcon: Icon(Icons.note_alt_outlined),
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
