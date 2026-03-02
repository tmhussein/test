// lib/core/theme/app_decor_theme.dart
import 'package:flutter/material.dart';

@immutable
class AppDecorTheme extends ThemeExtension<AppDecorTheme> {
  const AppDecorTheme({
    required this.bgA,
    required this.bgB,
    required this.glassFill,
    required this.glassFillStrong,
    required this.border,
    required this.shadow,
    required this.railFill,
  });

  final Color bgA;
  final Color bgB;

  /// زجاج خفيف للبطاقات والأسطح.
  final Color glassFill;

  /// زجاج أقوى (للحوارات واللوحات).
  final Color glassFillStrong;

  /// حدود ناعمة.
  final Color border;

  /// ظل عام.
  final Color shadow;

  /// خلفية السايدبار.
  final Color railFill;

  static AppDecorTheme of(BuildContext context) {
    final ext = Theme.of(context).extension<AppDecorTheme>();
    if (ext == null) {
      // fallback آمن
      return const AppDecorTheme(
        bgA: Color(0xFF120728),
        bgB: Color(0xFF2B0F6B),
        glassFill: Color(0x1AFFFFFF),
        glassFillStrong: Color(0x22FFFFFF),
        border: Color(0x1FFFFFFF),
        shadow: Color(0x33000000),
        railFill: Color(0x22000000),
      );
    }
    return ext;
  }

  @override
  AppDecorTheme copyWith({
    Color? bgA,
    Color? bgB,
    Color? glassFill,
    Color? glassFillStrong,
    Color? border,
    Color? shadow,
    Color? railFill,
  }) {
    return AppDecorTheme(
      bgA: bgA ?? this.bgA,
      bgB: bgB ?? this.bgB,
      glassFill: glassFill ?? this.glassFill,
      glassFillStrong: glassFillStrong ?? this.glassFillStrong,
      border: border ?? this.border,
      shadow: shadow ?? this.shadow,
      railFill: railFill ?? this.railFill,
    );
  }

  @override
  AppDecorTheme lerp(ThemeExtension<AppDecorTheme>? other, double t) {
    if (other is! AppDecorTheme) return this;
    return AppDecorTheme(
      bgA: Color.lerp(bgA, other.bgA, t) ?? bgA,
      bgB: Color.lerp(bgB, other.bgB, t) ?? bgB,
      glassFill: Color.lerp(glassFill, other.glassFill, t) ?? glassFill,
      glassFillStrong:
          Color.lerp(glassFillStrong, other.glassFillStrong, t) ?? glassFillStrong,
      border: Color.lerp(border, other.border, t) ?? border,
      shadow: Color.lerp(shadow, other.shadow, t) ?? shadow,
      railFill: Color.lerp(railFill, other.railFill, t) ?? railFill,
    );
  }
}
