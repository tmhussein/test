// lib/features/departments/presentation/departments_screen.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';

import 'package:taam_warehouse/core/data/db_change_notifier.dart';

import 'package:taam_warehouse/core/widgets/action_text_button.dart';

import 'package:taam_warehouse/features/departments/data/department.dart';
import 'package:taam_warehouse/features/departments/data/departments_dao.dart';

class DepartmentsScreen extends StatefulWidget {
  const DepartmentsScreen({super.key});

  @override
  State<DepartmentsScreen> createState() => _DepartmentsScreenState();
}

class _DepartmentsScreenState extends State<DepartmentsScreen> {
  final _dao = DepartmentsDao();
  bool _loading = true;
  List<Department> _items = const [];
  String _q = '';

  late final VoidCallback _dbListener;

  @override
  void initState() {
    super.initState();

    _dbListener = () {
      if (!mounted) return;
      _load();
    };
    DbChangeNotifier.revision.addListener(_dbListener);

    _load();
  }

  @override
  void dispose() {
    DbChangeNotifier.revision.removeListener(_dbListener);
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final all = await _dao.getAll();
    setState(() {
      _items = all;
      _loading = false;
    });
  }

  List<Department> get _filtered {
    final s = _q.trim();
    if (s.isEmpty) return _items;
    return _items.where((e) => e.name.contains(s)).toList();
  }

  Future<void> _create() async {
    final name = await _nameDialog(context, title: context.l10n.departmentsAddDialogTitle);
    if (name == null) return;
    await _dao.create(name);
    await _load();
  }

  Future<void> _edit(Department d) async {
    final name = await _nameDialog(context, title: context.l10n.departmentsEditDialogTitle, initial: d.name);
    if (name == null) return;
    await _dao.update(d.id, name);
    await _load();
  }

  Future<void> _delete(Department d) async {
    if (d.name.trim() == 'تالف/مفقود') {
      _snack(context.l10n.departmentsFixedCannotDelete);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(context.l10n.commonConfirmDeleteTitle),
        content: Text(context.l10n.departmentDeleteQuestion(d.name)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(context.l10n.actionClose)),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.actionDelete),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await _dao.delete(d.id);
      await _load();
    } catch (e) {
      _snack(context.l10n.departmentsDeleteFailed(e.toString()));
    }
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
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
                      labelText: context.l10n.departmentsSearchHint,
                      prefixIcon: const Icon(Icons.search),
                    ),
                    onChanged: (v) => setState(() => _q = v),
                  ),
                ),
                const SizedBox(width: 12),
                FilledButton.icon(
                  onPressed: _create,
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.departmentsAdd),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _filtered.isEmpty
                      ? Center(
                          child: Text(
                            context.l10n.departmentsNoProjects,
                            style: TextStyle(color: scheme.onSurfaceVariant),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _filtered.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (_, i) {
                            final d = _filtered[i];
                            final fixed = d.name.trim() == 'تالف/مفقود';
                            return ListTile(
                              leading: Icon(fixed ? Icons.lock : Icons.apartment_rounded),
                              title: Text(d.name, style: const TextStyle(fontWeight: FontWeight.w800)),
                              subtitle: Text('ID: ${d.id}'),
                              trailing: Wrap(
                                spacing: 8,
                                children: [
                                  ActionTextButton.edit(
                                    onPressed: fixed ? null : () => _edit(d),
                                  ),
                                  ActionTextButton.delete(
                                    onPressed: fixed ? null : () => _delete(d),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

Future<String?> _nameDialog(
  BuildContext context, {
  required String title,
  String? initial,
}) async {
  final c = TextEditingController(text: initial ?? '');

  return showDialog<String?>(
    context: context,
    builder: (_) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: c,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.departmentsNameLabel),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.actionClose)),
        FilledButton(
          onPressed: () {
            final v = c.text.trim();
            if (v.isEmpty) return;
            Navigator.pop(context, v);
          },
          child: Text(context.l10n.actionSave),
        ),
      ],
    ),
  );
}
