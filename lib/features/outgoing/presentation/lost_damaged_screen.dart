// lib/features/outgoing/presentation/lost_damaged_screen.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/widgets/action_text_button.dart';

import 'package:taam_warehouse/core/widgets/doc_list_card.dart';
import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';
import 'package:taam_warehouse/features/outgoing/data/outgoing_dao.dart';
import 'package:taam_warehouse/features/outgoing/presentation/outgoing_doc_dialog.dart';

class LostDamagedScreen extends StatefulWidget {
  const LostDamagedScreen({super.key});

  @override
  State<LostDamagedScreen> createState() => _LostDamagedScreenState();
}

class _LostDamagedScreenState extends State<LostDamagedScreen> {
  final _depts = DepartmentsDao();
  final _dao = OutgoingDao();

  bool _loading = true;
  String _q = '';
  int? _deptId;
  String _deptName = 'تالف/مفقود';
  List<OutgoingDocRow> _docs = const [];
  Map<int, DocItemsPreview> _previews = const {};

  int _page = 0;
  int _pageSize = 50;
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    setState(() => _loading = true);
    final dep = await _depts.getLostDamaged();
    if (!mounted) return;
    setState(() {
      _deptId = dep?.id;
      _deptName = dep?.name ?? 'تالف/مفقود';
    });
    await _load();
  }

  Future<void> _load() async {
  final id = _deptId;
  if (id == null) {
    setState(() {
      _docs = const [];
      _previews = const {};
      _total = 0;
      _page = 0;
      _loading = false;
    });
    return;
  }

  setState(() => _loading = true);

  final total = await _dao.countDocsByDepartment(
    id,
    includeTemporary: true,
    search: _q,
  );
  final maxPage = total == 0 ? 0 : ((total - 1) ~/ _pageSize);
  final safePage = _page > maxPage ? maxPage : _page;

  final docs = await _dao.listDocsByDepartmentPaged(
    id,
    includeTemporary: true,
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
    _total = total;
    _page = safePage;
    _docs = docs;
    _previews = previews;
    _loading = false;
  });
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
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: canPrev
                  ? () async {
                      setState(() => _page -= 1);
                      await _load();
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
              await _load();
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
                      await _load();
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
    final id = _deptId;
    if (id == null) return;
    final docId = await _dao.createDoc(departmentId: id, temporary: false);
    await _load();
    await _openDoc(docId);
  }

  Future<void> _openDoc(int docId) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => OutgoingDocDialog(docId: docId),
    );
    await _load();
  }

  Future<void> _deleteDoc(int docId) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonConfirmDeleteTitle),
        content: Text(context.l10n.outgoingDeleteDocQuestion),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.actionClose)),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(context.l10n.actionDelete)),
        ],
      ),
    );
    if (ok != true) return;
    await _dao.deleteDoc(docId);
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
                      labelText: context.l10n.lostDamagedSearchHint(_deptName),
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (v) async {
                      _q = v;
                      await _load();
                    },
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _deptId == null ? null : _createDoc,
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.lostDamagedNewDoc),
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
                            context.l10n.lostDamagedDeptMissing,
                            style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w800),
                            textAlign: TextAlign.center,
                          ),
                        )
                      : _docs.isEmpty
                          ? Center(child: Text(context.l10n.lostDamagedNoDocs, style: TextStyle(color: scheme.onSurfaceVariant)))
                          : ListView.separated(
                              itemCount: _docs.length,
                              separatorBuilder: (_, __) => const Divider(height: 1),
                              itemBuilder: (_, i) {
                                final r = _docs[i];
                                final d = r.doc;
                                return DocListCard(
                                  leadingIcon: Icons.report_gmailerrorred_rounded,
                                  title: context.l10n.lostDamagedDocTitle(d.id),
                                  subtitle: (d.notes == null || d.notes!.trim().isEmpty) ? null : d.notes,
                                  chips: [
                                    DocMetaChip(label: fmtDate(d.createdAt), icon: Icons.calendar_month_rounded),
                                    if (d.receiver != null && d.receiver!.trim().isNotEmpty)
                                      DocMetaChip(label: d.receiver!.trim(), icon: Icons.person_rounded),
                                  ],
                                  bottom: _itemsPreview(d.id),
                                  trailing: ActionTextButton.delete(
                                    onPressed: () => _deleteDoc(d.id),
                                  ),
                                  onTap: () => _openDoc(d.id),
                                );
                              },
                            ),
            ),
            const SizedBox(height: 12),
            if (_deptId != null) _paginationBar(),
          ],
        ),
      ),
    );
  }
}
