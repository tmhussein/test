// lib/core/theme/app_theme.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/theme/app_palettes.dart';

class AppTheme {
  static ThemeData build({
    required AppPalette palette,
    required Brightness brightness,
  }) {
    // ✅ الثيم الافتراضي (نصممه بشكل ثابت وما يسبب اختلاف inherit)
    // يبقى "كلاسيك" (بدون خلفية شفافة/Glass) حتى لا يتغير شكل النظام الأصلي بشكل عنيف.
    if (palette.id == AppPalettes.classic.id) {
      final base = ThemeData(
        useMaterial3: true,
        brightness: brightness,
        colorScheme: ColorScheme.fromSeed(
          seedColor: palette.seed,
          brightness: brightness,
        ),
        fontFamily: 'NotoKufiArabic',
        visualDensity: VisualDensity.standard,
      );

      final scheme = base.colorScheme;

      TextStyle t({
        Color? color,
        double? fontSize,
        FontWeight? fontWeight,
      }) =>
          TextStyle(
            inherit: true,
            color: color,
            fontSize: fontSize,
            fontWeight: fontWeight,
          );

      return base.copyWith(
        scaffoldBackgroundColor: scheme.surface,
        canvasColor: scheme.surface,

        // توحيد الـ textTheme لتثبيت inherit وتفادي أي اختلافات داخلية
        textTheme: base.textTheme.apply(fontFamily: 'NotoKufiArabic'),

        appBarTheme: AppBarTheme(
          centerTitle: false,
          backgroundColor: scheme.surface,
          foregroundColor: scheme.onSurface,
          elevation: 0,
          titleTextStyle: t(
            color: scheme.onSurface,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
          iconTheme: IconThemeData(color: scheme.onSurface),
        ),

        cardTheme: CardThemeData(
          elevation: 2,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),

        dialogTheme: DialogThemeData(
          backgroundColor: scheme.surface,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          titleTextStyle: t(
            color: scheme.onSurface,
            fontWeight: FontWeight.w900,
            fontSize: 18,
          ),
          contentTextStyle: t(
            color: scheme.onSurface,
            fontWeight: FontWeight.w600,
          ),
        ),

        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        ),

        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: scheme.primary,
            foregroundColor: scheme.onPrimary,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            textStyle: const TextStyle(
              inherit: true,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),

        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: scheme.onSurface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            textStyle: const TextStyle(
              inherit: true,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
            side: BorderSide(color: scheme.outlineVariant),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),

        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: scheme.primary,
            textStyle: const TextStyle(
              inherit: true,
              fontWeight: FontWeight.w900,
              fontSize: 15,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),

        dividerTheme: DividerThemeData(
          color: scheme.outlineVariant,
          thickness: 1,
          space: 1,
        ),

        navigationRailTheme: NavigationRailThemeData(
          backgroundColor: scheme.surface,
          indicatorColor: scheme.secondaryContainer,
          selectedIconTheme: IconThemeData(color: scheme.onSurface, size: 22),
          unselectedIconTheme: IconThemeData(
            color: scheme.onSurface.withValues(alpha: 0.65),
            size: 22,
          ),
          selectedLabelTextStyle: t(
            color: scheme.onSurface,
            fontWeight: FontWeight.w900,
            fontSize: 13,
          ),
          unselectedLabelTextStyle: t(
            color: scheme.onSurface.withValues(alpha: 0.65),
            fontWeight: FontWeight.w800,
            fontSize: 12,
          ),
          elevation: 0,
        ),

        dataTableTheme: DataTableThemeData(
          headingTextStyle: t(
            color: scheme.onSurface,
            fontWeight: FontWeight.w900,
          ),
          dataTextStyle: t(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
          headingRowColor: WidgetStatePropertyAll(
            scheme.surfaceContainerHighest.withValues(alpha: 0.55),
          ),
          dividerThickness: 0.6,
        ),
      );
    }

    // ✅ ثيم PrimeWeb (Glass + خلفية متدرجة)
    final scheme = ColorScheme.fromSeed(
      seedColor: palette.seed,
      brightness: brightness,
    );

    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      fontFamily: 'NotoKufiArabic',
      visualDensity: VisualDensity.standard,
    );

    final isDark = brightness == Brightness.dark;

    final glassSurface =
        isDark ? scheme.surface.withValues(alpha: 0.18) : scheme.surface.withValues(alpha: 0.86);
    final glassSurface2 =
        isDark ? scheme.surface.withValues(alpha: 0.24) : scheme.surface.withValues(alpha: 0.92);
    final glassBorder = isDark
        ? scheme.onSurface.withValues(alpha: 0.14)
        : scheme.onSurface.withValues(alpha: 0.10);

    final rounded12 = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(14),
      side: BorderSide(color: glassBorder),
    );

    TextStyle tt({
      Color? color,
      double? fontSize,
      FontWeight? fontWeight,
    }) =>
        TextStyle(
          inherit: true,
          color: color,
          fontSize: fontSize,
          fontWeight: fontWeight,
        );

    return base.copyWith(
      scaffoldBackgroundColor: Colors.transparent,
      canvasColor: Colors.transparent,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: tt(
          color: scheme.onSurface,
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
        iconTheme: IconThemeData(color: scheme.onSurface),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: glassSurface,
        shape: rounded12,
        margin: const EdgeInsets.all(0),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: glassSurface2,
        shape: rounded12,
        titleTextStyle: tt(
          color: scheme.onSurface,
          fontWeight: FontWeight.w900,
          fontSize: 18,
        ),
        contentTextStyle: tt(
          color: scheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: glassSurface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: glassBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: glassBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(color: scheme.primary, width: 1.4),
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        labelStyle: tt(color: scheme.onSurface.withValues(alpha: 0.85)),
        hintStyle: tt(color: scheme.onSurface.withValues(alpha: 0.55)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(inherit: true, fontWeight: FontWeight.w900, fontSize: 15),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: scheme.onSurface,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          textStyle: const TextStyle(inherit: true, fontWeight: FontWeight.w900, fontSize: 15),
          side: BorderSide(color: glassBorder),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(inherit: true, fontWeight: FontWeight.w900, fontSize: 15),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: scheme.onSurface.withValues(alpha: isDark ? 0.12 : 0.10),
        thickness: 1,
        space: 1,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: glassSurface,
        indicatorColor: scheme.primary.withValues(alpha: isDark ? 0.25 : 0.18),
        selectedIconTheme: IconThemeData(color: scheme.onSurface, size: 22),
        unselectedIconTheme:
            IconThemeData(color: scheme.onSurface.withValues(alpha: 0.75), size: 22),
        selectedLabelTextStyle: tt(
          color: scheme.onSurface,
          fontWeight: FontWeight.w900,
          fontSize: 13,
        ),
        unselectedLabelTextStyle: tt(
          color: scheme.onSurface.withValues(alpha: 0.75),
          fontWeight: FontWeight.w800,
          fontSize: 12,
        ),
        elevation: 0,
      ),
      dataTableTheme: DataTableThemeData(
        headingTextStyle: tt(color: scheme.onSurface, fontWeight: FontWeight.w900),
        dataTextStyle: tt(color: scheme.onSurface, fontWeight: FontWeight.w700),
        headingRowColor: WidgetStatePropertyAll(
          scheme.surfaceContainerHighest.withValues(alpha: isDark ? 0.25 : 0.35),
        ),
        dividerThickness: 0.6,
      ),
    );
  }
}
