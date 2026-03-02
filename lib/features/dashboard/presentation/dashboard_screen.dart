// lib/features/dashboard/presentation/dashboard_screen.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/widgets/app_shell_scope.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  void _go(int index) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppShellScope>();
    if (scope == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('تعذر فتح القسم: AppShell غير موجود.')),
      );
      return;
    }
    scope.setIndex(index);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final isEn = Localizations.localeOf(context).languageCode.toLowerCase() == 'en';
    final poweredBy = isEn
        ? 'Powered by TAAM IT DEPARTMENT'
        : 'Powered by TAAM IT DEPARTMENT';

    // ملاحظة مهمة:
    // لا نستخدم LayoutBuilder داخل IntrinsicHeight لأن ذلك يسبب:
    // "LayoutBuilder does not support returning intrinsic dimensions".
    // لذلك نحسب عرض البلاطات اعتماداً على عرض الشاشة مع مراعاة maxWidth.
    final screenW = MediaQuery.sizeOf(context).width;
    final contentW = (screenW - 32).clamp(0.0, 1100.0);
    final tileW = contentW >= 1000
        ? 220.0
        : (contentW >= 760
            ? 240.0
            : (contentW >= 520 ? 240.0 : 280.0));

    final tiles = <_DashTileData>[
      _DashTileData(
        label: l10n.navOutgoing,
        icon: Icons.output_rounded,
        index: 2,
      ),
      _DashTileData(
        label: l10n.navIncoming,
        icon: Icons.input_rounded,
        index: 1,
      ),
      _DashTileData(
        label: l10n.navStock,
        icon: Icons.warehouse_rounded,
        index: 3,
      ),
      _DashTileData(
        label: l10n.navDepartments,
        icon: Icons.account_tree_rounded,
        index: 5,
      ),
      _DashTileData(
        label: l10n.navMovements,
        icon: Icons.sync_alt_rounded,
        index: 4,
      ),
    ];

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, viewport) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: viewport.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 1100),
                        child: Column(
                          mainAxisSize: MainAxisSize.max,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 18),

                            // Logo in the center with large size
                            Center(
                              child: ClipRect(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Image.asset(
                                    'assets/images/taam_logo.png',
                                    height: 220,
                                    width: 220,
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 10),
                            Center(
                              child: ClipRect(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    l10n.appTitle,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 22,
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            const SizedBox(height: 28),
                            Wrap(
                              alignment: WrapAlignment.center,
                              runAlignment: WrapAlignment.center,
                              spacing: 16,
                              runSpacing: 16,
                              children: [
                                for (final t in tiles)
                                  SizedBox(
                                    width: tileW,
                                    child: _DashTile(
                                      label: t.label,
                                      icon: t.icon,
                                      onTap: () => _go(t.index),
                                    ),
                                  ),
                              ],
                            ),

                            const Spacer(),

                            const SizedBox(height: 18),
                            Center(
                              child: ClipRect(
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    poweredBy,
                                    style: TextStyle(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 18,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _DashTileData {
  final String label;
  final IconData icon;
  final int index;

  const _DashTileData({
    required this.label,
    required this.icon,
    required this.index,
  });
}

class _DashTile extends StatelessWidget {
  const _DashTile({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 58,
                width: 58,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.55)),
                ),
                child: Icon(icon, size: 30, color: scheme.onSurface),
              ),
              const SizedBox(height: 12),
              ClipRect(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w900,
                      fontSize: 16,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
