// lib/core/theme/theme_picker_dialog.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/theme/app_palettes.dart';
import 'package:taam_warehouse/core/theme/app_theme_controller.dart';
import 'package:taam_warehouse/core/widgets/action_text_button.dart';

class ThemePickerDialog extends StatelessWidget {
  const ThemePickerDialog({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppThemeScope.of(context);
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(context.l10n.themeCustomizeTitle),
      content: SizedBox(
        width: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.themeChooseColor,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Text(context.l10n.themeDarkMode),
                    const SizedBox(width: 8),
                    Switch(
                      value: c.isDark,
                      onChanged: (v) => c.setDark(v),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (int i = 0; i < AppPalettes.all.length; i++)
                  _PaletteTile(
                    palette: AppPalettes.all[i],
                    selected: c.paletteIndex == i,
                    onTap: () => c.setPaletteIndex(i),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        ActionTextButton(
          label: context.l10n.actionClose,
          color: scheme.primary,
          icon: Icons.close,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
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
    final scheme = Theme.of(context).colorScheme;
    final border = selected ? scheme.primary : scheme.outlineVariant;

    final isClassic = !palette.fancyBackground;
    final isAr = Localizations.localeOf(context).languageCode.toLowerCase() == 'ar';
    final name = isAr ? palette.nameAr : palette.nameEn;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 190,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: border, width: selected ? 2 : 1),
          color: isClassic ? scheme.surface : null,
          gradient: isClassic
              ? null
              : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: palette.background,
                ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: palette.seed,
                boxShadow: isClassic
                    ? null
                    : [
                        BoxShadow(
                          blurRadius: 18,
                          spreadRadius: 1,
                          color: palette.glow1.withValues(alpha: 0.35),
                        ),
                      ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  color: isClassic ? scheme.onSurface : Colors.white,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            if (selected)
              Icon(
                Icons.check_circle,
                color: isClassic ? scheme.primary : Colors.white,
              ),
          ],
        ),
      ),
    );
  }
}
