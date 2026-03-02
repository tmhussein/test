// lib/core/theme/app_theme_styles.dart
import 'package:flutter/material.dart';

/// نمط الثيم (شكل الواجهات) منفصل عن الألوان (AppPalette).
///
/// - Classic: واجهة صلبة بدون زجاج/خلفية متدرجة.
/// - Glass: زجاج + خلفية متدرجة (إذا كان الباليت يدعم).
/// - Soft: خلفية متدرجة مع زجاج أخف/أسطح أكثر امتلاءً.
class AppThemeStyle {
  const AppThemeStyle({
    required this.id,
    required this.nameAr,
    required this.descriptionAr,
    required this.showBackground,
    required this.useGlassSurfaces,
    required this.surfaceOpacityLight,
    required this.surfaceOpacityDark,
  });

  final String id;
  final String nameAr;
  final String descriptionAr;

  /// هل نعرض خلفية متدرجة/Glow (إذا كان AppPalette.fancyBackground == true)؟
  final bool showBackground;

  /// هل نعتمد أسطح زجاجية (شفافية)؟
  final bool useGlassSurfaces;

  /// شفافية الأسطح في الوضع الفاتح (للزجاج/Soft).
  final double surfaceOpacityLight;

  /// شفافية الأسطح في الوضع الداكن (للزجاج/Soft).
  final double surfaceOpacityDark;

  double surfaceOpacity(Brightness b) {
    return b == Brightness.dark ? surfaceOpacityDark : surfaceOpacityLight;
  }
}

class AppThemeStyles {
  static const classic = AppThemeStyle(
    id: 'classic',
    nameAr: 'كلاسيك',
    descriptionAr: 'واجهة صلبة وبسيطة',
    showBackground: false,
    useGlassSurfaces: false,
    surfaceOpacityLight: 1.0,
    surfaceOpacityDark: 1.0,
  );

  static const glass = AppThemeStyle(
    id: 'glass',
    nameAr: 'زجاجي',
    descriptionAr: 'زجاج + لمعات وخلفية',
    showBackground: true,
    useGlassSurfaces: true,
    surfaceOpacityLight: 0.16,
    surfaceOpacityDark: 0.18,
  );

  static const soft = AppThemeStyle(
    id: 'soft',
    nameAr: 'ناعم',
    descriptionAr: 'خلفية + أسطح أدفى',
    showBackground: true,
    useGlassSurfaces: true,
    surfaceOpacityLight: 0.38,
    surfaceOpacityDark: 0.32,
  );

  static const List<AppThemeStyle> all = [classic, glass, soft];

  static int clampIndex(int index) {
    if (index < 0) return 0;
    if (index >= all.length) return all.length - 1;
    return index;
  }
}
