// lib/core/theme/app_theme_controller.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/data/settings_dao.dart';
import 'package:taam_warehouse/core/theme/app_palettes.dart';

class AppThemeController extends ChangeNotifier {
  static const String kPaletteIndexKey = 'theme_palette_index_v1';
  static const String kDarkKey = 'theme_is_dark_v1';

  final SettingsDao _dao = SettingsDao();

  /// ✅ الافتراضي: ثيم النظام الأصلي (classic) + وضع فاتح
  int _paletteIndex = 0;
  Brightness _brightness = Brightness.light;
  bool _loaded = false;

  bool get loaded => _loaded;
  int get paletteIndex => _paletteIndex;
  Brightness get brightness => _brightness;
  bool get isDark => _brightness == Brightness.dark;
  AppPalette get palette => AppPalettes.all[_paletteIndex.clamp(0, AppPalettes.all.length - 1)];

  Future<void> init() async {
    try {
      final savedIndex = await _dao.getInt(kPaletteIndexKey);
      final savedDark = await _dao.getInt(kDarkKey);

      if (savedIndex != null) {
        _paletteIndex = savedIndex.clamp(0, AppPalettes.all.length - 1);
      }

      if (savedDark != null) {
        _brightness = (savedDark == 1) ? Brightness.dark : Brightness.light;
      }

      _loaded = true;
      notifyListeners();
    } catch (_) {
      _loaded = true;
      notifyListeners();
    }
  }

  Future<void> setPaletteIndex(int v) async {
    final next = v.clamp(0, AppPalettes.all.length - 1);
    if (next == _paletteIndex) return;
    _paletteIndex = next;
    notifyListeners();
    await _dao.setInt(kPaletteIndexKey, _paletteIndex);
  }

  Future<void> setDark(bool v) async {
    final next = v ? Brightness.dark : Brightness.light;
    if (next == _brightness) return;
    _brightness = next;
    notifyListeners();
    await _dao.setInt(kDarkKey, v ? 1 : 0);
  }
}

class AppThemeScope extends InheritedNotifier<AppThemeController> {
  const AppThemeScope({
    super.key,
    required AppThemeController controller,
    required Widget child,
  }) : super(notifier: controller, child: child);

  static AppThemeController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppThemeScope>();
    assert(scope != null, 'AppThemeScope غير موجود في الشجرة.');
    return scope!.notifier!;
  }
}
