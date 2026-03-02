// lib/core/l10n/app_locale_controller.dart
import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/data/settings_dao.dart';

class AppLocaleController extends ChangeNotifier {
  static const String kLocaleCodeKey = 'app_locale_code_v1';

  final SettingsDao _dao = SettingsDao();

  Locale _locale = const Locale('ar');
  bool _loaded = false;

  bool get loaded => _loaded;
  Locale get locale => _locale;

  bool get isEnglish => _locale.languageCode.toLowerCase() == 'en';

  Future<void> init() async {
    try {
      final saved = await _dao.getString(kLocaleCodeKey);
      final code = (saved ?? 'ar').toLowerCase().trim();
      _locale = (code == 'en') ? const Locale('en') : const Locale('ar');
    } catch (_) {
      _locale = const Locale('ar');
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> setLocale(Locale locale) async {
    final code = locale.languageCode.toLowerCase();
    final next = (code == 'en') ? const Locale('en') : const Locale('ar');
    if (next.languageCode == _locale.languageCode) return;

    _locale = next;
    notifyListeners();
    await _dao.setString(kLocaleCodeKey, _locale.languageCode);
  }

  Future<void> toggle() async {
    await setLocale(isEnglish ? const Locale('ar') : const Locale('en'));
  }
}

class AppLocaleScope extends InheritedNotifier<AppLocaleController> {
  const AppLocaleScope({
    super.key,
    required AppLocaleController controller,
    required Widget child,
  }) : super(notifier: controller, child: child);

  static AppLocaleController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppLocaleScope>();
    assert(scope != null, 'AppLocaleScope غير موجود في الشجرة.');
    return scope!.notifier!;
  }
}
