// lib/features/outgoing/presentation/temporary_outgoing_screen.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';

import 'package:taam_warehouse/core/widgets/action_text_button.dart';

import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/core/widgets/doc_list_card.dart';
import 'package:taam_warehouse/features/departments/data/department.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_models.dart';
import 'package:taam_warehouse/features/outgoing/presentation/outgoing_doc_dialog.dart';

class TemporaryOutgoingScreen extends StatefulWidget {
  const TemporaryOutgoingScreen({super.key});

  @override
  State<TemporaryOutgoingScreen> createState() => _TemporaryOutgoingScreenState();
}

class _TemporaryOutgoingScreenState extends State<TemporaryOutgoingScreen> {
  final _dao = OutgoingDao();
  final _deptDao = DepartmentsDao();

  bool _loading = true;
  List<Department> _depts = const [];
  String _q = '';
  List<OutgoingDocRow> _docs = const [];
  Map<int, DocItemsPreview> _previews = const {};

  int _page = 0;
  int _pageSize = 50;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
  setState(() => _loading = true);

  final depts = await _deptDao.getAll();

  final total = await _dao.countTemporaryOpenDocs(search: _q);
  final maxPage = total == 0 ? 0 : ((total - 1) ~/ _pageSize);
  final safePage = _page > maxPage ? maxPage : _page;

  final docs = await _dao.listTemporaryOpenDocsPaged(
    search: _q,
    limit: _pageSize,
    offset: safePage * _pageSize,
  );

  final previews = await _dao.previewItemsForDocs(
    docs.map((e) => e.doc.id).toList(),
    limitPerDoc: 3,
  );

  if (!mounted) return;
  setState(() {
    _depts = depts.where((d) => d.name.trim() != 'تالف/مفقود').toList();
    _total = total;
    _page = safePage;
    _docs = docs;
    _previews = previews;
    _loading = false;
  });
}


  Future<void> _loadDocs() => _load();




Widget _paginationBar() {
  final totalPages = _total == 0 ? 1 : ((_total + _pageSize - 1) ~/ _pageSize);
  final currentPage = _total == 0 ? 0 : _page + 1;
  final canPrev = _page > 0;
  final canNext = (_page + 1) < totalPages;

  return Directionality(
    textDirection: TextDirection.ltr,
    child: Row(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: canPrev
                  ? () async {
                      setState(() => _page -= 1);
                      await _loadDocs();
                    }
                  : null,
              icon: const Icon(Icons.arrow_back),
              label: Text(context.l10n.commonPrevious),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          'صفحة $currentPage / $totalPages  —  الإجمالي: $_total',
          style: const TextStyle(fontWeight: FontWeight.w800),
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
              await _loadDocs();
            },
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton.tonalIcon(
              onPressed: canNext
                  ? () async {
                      setState(() => _page += 1);
                      await _loadDocs();
                    }
                  : null,
              icon: const Icon(Icons.arrow_forward),
              label: Text(context.l10n.commonNext),
            ),
          ),
        ),
      ],
    ),
  );
}

  Widget _itemsPreview(int docId) {
    final p = _previews[docId];
    if (p == null || p.items.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final more = (p.totalDistinct - p.items.length);

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final name in p.items)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.28),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.22)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.inventory_2_rounded, size: 14, color: scheme.primary),
                const SizedBox(width: 6),
                Text(
                  name,
                  style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w800, fontSize: 12),
                ),
              ],
            ),
          ),
        if (more > 0)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: scheme.onSurfaceVariant.withValues(alpha: 0.22)),
            ),
            child: Text(
              '+$more أخرى',
              style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w800, fontSize: 12),
            ),
          ),
      ],
    );
  }

  Future<void> _createDoc() async {
    if (_depts.isEmpty) return;

    final res = await showDialog<_CreateTempOutgoingDocResult>(
      context: context,
      builder: (_) => _CreateTempOutgoingDocDialog(depts: _depts),
    );
    if (res == null) return;

    final newId = await _dao.createDoc(
      departmentId: res.departmentId,
      temporary: true,
      receiver: res.receiver,
      notes: res.notes,
    );

    await _load();
    await _openDoc(newId);
  }

  Future<void> _openDoc(int docId) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OutgoingDocDialog(docId: docId),
    );
    await _load();
  }

  Future<void> _deleteDoc(OutgoingDoc doc) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonConfirmDeleteTitle),
        content: Text(context.l10n.tempOutgoingDeleteDocQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.actionClose)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.actionDelete)),
        ],
      ),
    );
    if (ok != true) return;
    await _dao.deleteDoc(doc.id);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: InputDecoration(
                      labelText: context.l10n.tempOutgoingSearchHint,
                      prefixIcon: Icon(Icons.search),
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
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _createDoc,
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.tempOutgoingNewDoc),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _docs.isEmpty
                      ? Center(child: Text(context.l10n.tempOutgoingNoDocs, style: TextStyle(color: scheme.onSurfaceVariant)))
                      : ListView.separated(
                          itemCount: _docs.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final r = _docs[i];
                            final d = r.doc;
                            return DocListCard(
                              leadingIcon: Icons.timelapse_rounded,
                              title: 'وصل مؤقت #${r.doc.id}',
                              subtitle: (d.notes == null || d.notes!.trim().isEmpty) ? null : d.notes,
                              chips: [
                                DocMetaChip(label: r.departmentName, icon: Icons.apartment_rounded),
                                DocMetaChip(label: fmtDate(d.createdAt), icon: Icons.calendar_month_rounded),
                                if (d.receiver != null && d.receiver!.trim().isNotEmpty)
                                  DocMetaChip(label: d.receiver!.trim(), icon: Icons.person_rounded),
                              ],
                              bottom: _itemsPreview(r.doc.id),
                              trailing: Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  ActionTextButton(
                                    label: 'إغلاق',
                                    color: const Color(0xFF16A34A),
                                    icon: Icons.task_alt_rounded,
                                    onPressed: () => _closeTemp(r, moveToLostDamaged: false),
                                  ),
                                  ActionTextButton(
                                    label: 'تالف/مفقود',
                                    color: const Color(0xFFF59E0B),
                                    icon: Icons.warning_amber_rounded,
                                    onPressed: () => _closeTemp(r, moveToLostDamaged: true),
                                  ),
                                  ActionTextButton.delete(
                                    onPressed: () => _deleteDoc(d),
                                  ),
                                ],
                              ),
                              onTap: () => _openDoc(r.doc.id),
                            );
                          },
                        ),
            ),
            const SizedBox(height: 12),
            _paginationBar(),
          ],
        ),
      ),
    );
  }

  Future<void> _closeTemp(
    OutgoingDocRow row, {
    required bool moveToLostDamaged,
  }) async {
    final actionLabel = moveToLostDamaged ? 'تحويل لتالف/مفقود' : 'إغلاق وتحويل المتبقي لدائمي';
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(actionLabel),
        content: Text(context.l10n.tempOutgoingCloseQuestion(row.doc.id)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.actionClose),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.commonConfirm),
          ),
        ],
      ),
    );

    if (ok != true) return;

    try {
      setState(() => _loading = true);
      await _dao.closeTemporaryDoc(
        row.doc.id,
        moveRemainingToLostDamaged: moveToLostDamaged,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.tempOutgoingClosedSuccess(row.doc.id))),
      );

      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.closeFailed(e.toString()))),
      );
      setState(() => _loading = false);
    }
  }

}

class _CreateTempOutgoingDocResult {
  final int departmentId;
  final String? receiver;
  final String? notes;

  const _CreateTempOutgoingDocResult({required this.departmentId, this.receiver, this.notes});
}

class _CreateTempOutgoingDocDialog extends StatefulWidget {
  const _CreateTempOutgoingDocDialog({required this.depts});
  final List<Department> depts;

  @override
  State<_CreateTempOutgoingDocDialog> createState() => _CreateTempOutgoingDocDialogState();
}

class _CreateTempOutgoingDocDialogState extends State<_CreateTempOutgoingDocDialog> {
  late int _deptId;
  final _receiverCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _deptId = widget.depts.first.id;
  }

  @override
  void dispose() {
    _receiverCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _save() {
    Navigator.pop(
      context,
      _CreateTempOutgoingDocResult(
        departmentId: _deptId,
        receiver: _receiverCtrl.text.trim().isEmpty ? null : _receiverCtrl.text.trim(),
        notes: _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.tempOutgoingNewDocDialogTitle),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<int>(
              value: _deptId,
              items: widget.depts.map((d) => DropdownMenuItem<int>(value: d.id, child: Text(d.name))).toList(),
              onChanged: (v) {
                if (v == null) return;
                setState(() => _deptId = v);
              },
              decoration: InputDecoration(
                labelText: context.l10n.commonProject,
                prefixIcon: Icon(Icons.apartment_rounded),
              ),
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
                labelText: '${context.l10n.colNotes} ${context.l10n.commonOptional}',
                prefixIcon: Icon(Icons.note_alt_outlined),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.actionClose)),
        FilledButton(onPressed: _save, child: Text(context.l10n.commonCreate)),
      ],
    );
  }
}