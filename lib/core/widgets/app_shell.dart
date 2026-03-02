// lib/core/widgets/app_shell.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_locale_controller.dart';
import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/theme/theme_picker_dialog.dart';
import 'package:taam_warehouse/core/widgets/app_shell_scope.dart';
import 'package:taam_warehouse/features/backup/presentation/backup_screen.dart';
import 'package:taam_warehouse/features/dashboard/presentation/dashboard_screen.dart';
import 'package:taam_warehouse/features/departments/presentation/departments_screen.dart';
import 'package:taam_warehouse/features/incoming/presentation/incoming_screen.dart';
import 'package:taam_warehouse/features/movements/presentation/movements_screen.dart';
import 'package:taam_warehouse/features/outgoing/presentation/outgoing_screen.dart';
import 'package:taam_warehouse/features/stock/presentation/stock_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _index = 0;

  Widget _buildSidebar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = context.l10n;
    final localeCtrl = AppLocaleScope.of(context);
    final dir = Directionality.of(context);
    final isRtl = dir == TextDirection.rtl;

    final items = <_SidebarItem>[
      _SidebarItem(index: 0, label: l10n.navDashboard, icon: Icons.dashboard_rounded),
      _SidebarItem(index: 1, label: l10n.navIncoming, icon: Icons.input_rounded),
      _SidebarItem(index: 2, label: l10n.navOutgoing, icon: Icons.output_rounded),
      _SidebarItem(index: 3, label: l10n.navStock, icon: Icons.warehouse_rounded),
      _SidebarItem(index: 4, label: l10n.navMovements, icon: Icons.sync_alt_rounded),
      _SidebarItem(index: 5, label: l10n.navDepartments, icon: Icons.account_tree_rounded),
      _SidebarItem(index: 6, label: l10n.navBackup, icon: Icons.backup_rounded),
    ];

    return Container(
      width: 268,
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(
          left: isRtl
              ? BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                  width: 1,
                )
              : BorderSide.none,
          right: !isRtl
              ? BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                  width: 1,
                )
              : BorderSide.none,
        ),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest.withValues(alpha: 0.5),
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      child: Image.asset(
                        'assets/images/taam_logo.png',
                        height: 44,
                        width: 44,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.appTitle,
                          style: TextStyle(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'TAAM Warehouse',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                height: 1,
                color: scheme.outlineVariant.withValues(alpha: 0.55),
              ),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                itemCount: items.length,
                separatorBuilder: (_, __) => const SizedBox(height: 8),
                itemBuilder: (context, i) {
                  final it = items[i];
                  final selected = _index == it.index;
                  return _SidebarTile(
                    label: it.label,
                    icon: it.icon,
                    selected: selected,
                    onTap: () => _setIndex(it.index),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: _SidebarTile(
                label: l10n.actionChangeTheme,
                icon: Icons.color_lens_rounded,
                selected: false,
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (_) => const ThemePickerDialog(),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
              child: _SidebarTile(
                label:
                    localeCtrl.isEnglish ? l10n.actionSwitchToArabic : l10n.actionSwitchToEnglish,
                icon: Icons.language_rounded,
                selected: false,
                onTap: () => localeCtrl.toggle(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    switch (_index) {
      case 0:
        return const DashboardScreen();
      case 1:
        return const IncomingScreen();
      case 2:
        return const OutgoingScreen();
      case 3:
        return const StockScreen();
      case 4:
        return const MovementsScreen();
      case 5:
        return const DepartmentsScreen();
      case 6:
        return const BackupScreen();
      default:
        return const DashboardScreen();
    }
  }

  void _setIndex(int v) {
    if (v == _index) return;
    setState(() => _index = v);
  }

  @override
  Widget build(BuildContext context) {
    final dir = Directionality.of(context);

    return Directionality(
      textDirection: dir,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isNarrow = constraints.maxWidth < 760;

          if (isNarrow) {
            return Scaffold(
              appBar: AppBar(
                title: Text(context.l10n.appTitle),
              ),
              drawer: Drawer(
                child: _buildSidebar(context),
              ),
              body: AppShellScope(
                index: _index,
                setIndex: (v) {
                  _setIndex(v);
                  // أغلق الدراور بعد اختيار صفحة.
                  if (Navigator.of(context).canPop()) Navigator.of(context).pop();
                },
                child: _buildBody(),
              ),
            );
          }

          return Scaffold(
            body: AppShellScope(
              index: _index,
              setIndex: _setIndex,
              child: Row(
                children: [
                  _buildSidebar(context),
                  Expanded(child: _buildBody()),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SidebarItem {
  final int index;
  final String label;
  final IconData icon;

  const _SidebarItem({
    required this.index,
    required this.label,
    required this.icon,
  });
}

class _SidebarTile extends StatelessWidget {
  const _SidebarTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dir = Directionality.of(context);

    final bg = selected ? scheme.primaryContainer : scheme.surface;
    final fg = selected ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;

    final borderColor = selected
        ? scheme.primary.withValues(alpha: 0.35)
        : scheme.outlineVariant.withValues(alpha: 0.35);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: scheme.shadow.withValues(alpha: 0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: Row(
            children: [
              Icon(icon, color: fg, size: 22),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              if (selected)
                Icon(
                  dir == TextDirection.rtl
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
                  color: fg.withValues(alpha: 0.85),
                  size: 20,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
