// lib/core/theme/app_palettes.dart
import 'package:flutter/material.dart';

class AppPalette {
  final String id;
  final String nameAr;
  final String nameEn;
  final Color seed;
  final List<Color> background;
  final Color glow1;
  final Color glow2;

  /// إذا false: نستخدم خلفية عادية بدون تدرج/Glows (ثيم النظام الأصلي).
  final bool fancyBackground;

  const AppPalette({
    required this.id,
    required this.nameAr,
    required this.nameEn,
    required this.seed,
    required this.background,
    required this.glow1,
    required this.glow2,
    this.fancyBackground = true,
  });
}

class AppPalettes {
  /// ✅ الثيم الافتراضي الأصلي للنظام (Seed Teal)
  static const classic = AppPalette(
    id: 'classic',
    nameAr: 'الافتراضي',
    nameEn: 'Classic',
    seed: Color(0xFF0F766E),
    // قيم احتياطية (لن تُستخدم عندما fancyBackground=false)
    background: [Color(0xFFF8FAFC), Color(0xFFF8FAFC)],
    glow1: Color(0x00000000),
    glow2: Color(0x00000000),
    fancyBackground: false,
  );

  static const purple = AppPalette(
    id: 'purple',
    nameAr: 'بنفسجي',
    nameEn: 'Purple',
    seed: Color(0xFF7C3AED),
    background: [
      Color(0xFF120A2A),
      Color(0xFF2B0B4B),
    ],
    glow1: Color(0xFFCE1BFF),
    glow2: Color(0xFF4D2BFF),
  );

  static const blue = AppPalette(
    id: 'blue',
    nameAr: 'أزرق',
    nameEn: 'Blue',
    seed: Color(0xFF2563EB),
    background: [
      Color(0xFF070B2A),
      Color(0xFF0B2B52),
    ],
    glow1: Color(0xFF2BD4FF),
    glow2: Color(0xFF2563EB),
  );

  static const teal = AppPalette(
    id: 'teal',
    nameAr: 'تركواز',
    nameEn: 'Teal',
    seed: Color(0xFF14B8A6),
    background: [
      Color(0xFF061F1D),
      Color(0xFF063A3A),
    ],
    glow1: Color(0xFF22C55E),
    glow2: Color(0xFF14B8A6),
  );

  static const amber = AppPalette(
    id: 'amber',
    nameAr: 'ذهبي',
    nameEn: 'Amber',
    seed: Color(0xFFF59E0B),
    background: [
      Color(0xFF241100),
      Color(0xFF3A1B00),
    ],
    glow1: Color(0xFFFF4D6D),
    glow2: Color(0xFFF59E0B),
  );

  /// ترتيب القوائم: الافتراضي أولاً.
  static const all = <AppPalette>[classic, purple, blue, teal, amber];

  static AppPalette byId(String? id) {
    final x = (id ?? '').trim().toLowerCase();
    for (final p in all) {
      if (p.id == x) return p;
    }
    return classic;
  }
}
