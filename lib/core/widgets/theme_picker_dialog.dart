// lib/core/widgets/theme_picker_dialog.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/theme/app_palettes.dart';
import 'package:taam_warehouse/core/theme/app_theme_controller.dart';
import 'package:taam_warehouse/core/theme/app_decor_theme.dart';

class ThemePickerDialog extends StatelessWidget {
  const ThemePickerDialog({super.key});

  static Future<void> open(BuildContext context) async {
    await showDialog<void>(
      context: context,
      builder: (_) => const ThemePickerDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = AppThemeController.instance;
    final decor = AppDecorTheme.of(context);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        backgroundColor: decor.glassFillStrong,
        title: const Text('تخصيص الثيم'),
        content: AnimatedBuilder(
          animation: ctrl,
          builder: (context, _) {
            final pal = ctrl.palette;
            return SizedBox(
              width: 520,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile.adaptive(
                      value: ctrl.isDark,
                      onChanged: (v) => ctrl.setDark(v),
                      title: const Text('الوضع الداكن'),
                      subtitle: const Text('تبديل بين داكن/فاتح مع نفس ستايل الخلفية'),
                    ),
                    const SizedBox(height: 14),
                    Text('الألوان',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.w900)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        for (final p in AppPalettes.all)
                          _PaletteTile(
                            palette: p,
                            selected: p.id == pal.id,
                            onTap: () => ctrl.setPalette(p),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }
}

class _PaletteTile extends StatelessWidget {
  const _PaletteTile({
    required this.palette,
    required this.selected,
    required this.onTap,
  });

  final AppPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final decor = AppDecorTheme.of(context);
    final scheme = Theme.of(context).colorScheme;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        width: 150,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: decor.glassFill,
          border: Border.all(
            color: selected ? scheme.primary : decor.border,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _Dot(color: palette.accent),
                const SizedBox(width: 6),
                _Dot(color: palette.accent2),
                const Spacer(),
                if (selected)
                  Icon(Icons.check_circle_rounded, color: scheme.primary, size: 18),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(colors: [palette.bgA, palette.bgB]),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              palette.nameAr,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
          ],
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 12,
      height: 12,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: 10,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}
