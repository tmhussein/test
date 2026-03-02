// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:taam_warehouse/core/l10n/app_locale_controller.dart';
import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/theme/app_theme.dart';
import 'package:taam_warehouse/core/theme/app_theme_controller.dart';
import 'package:taam_warehouse/core/widgets/app_background.dart';
import 'package:taam_warehouse/core/widgets/app_shell.dart';
import 'package:taam_warehouse/database/database_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await DatabaseService.instance.init();
  runApp(const TaamApp());
}

class TaamApp extends StatefulWidget {
  const TaamApp({super.key});

  @override
  State<TaamApp> createState() => _TaamAppState();
}

class _TaamAppState extends State<TaamApp> {
  final AppThemeController _theme = AppThemeController();
  final AppLocaleController _locale = AppLocaleController();

  @override
  void initState() {
    super.initState();
    _theme.init();
    _locale.init();
  }

  @override
  void dispose() {
    _theme.dispose();
    _locale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // ✅ يمنع ThemeData.lerp (ويمنع خطأ TextStyle inherit أثناء تبديل الثيمات)
    // MaterialApp يبقى ثابت، والثيم الحقيقي نطبقه داخل builder بواسطة Theme(...)
    return AppThemeScope(
      controller: _theme,
      child: AppLocaleScope(
        controller: _locale,
        child: AnimatedBuilder(
          animation: _locale,
          builder: (context, _) {
            return MaterialApp(
              debugShowCheckedModeBanner: false,
              locale: _locale.locale,
              supportedLocales: AppLocalizations.supportedLocales,
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              onGenerateTitle: (ctx) => ctx.l10n.appTitle,
              // ثيم ثابت كأساس فقط
              theme: ThemeData(
                useMaterial3: true,
                fontFamily: 'NotoKufiArabic',
              ),
              builder: (context, child) {
                return AnimatedBuilder(
                  animation: _theme,
                  builder: (context, _) {
                    final palette = _theme.palette;
                    final themeData = AppTheme.build(
                      palette: palette,
                      brightness: _theme.brightness,
                    );

                    return Theme(
                      data: themeData,
                      child: AppBackground(
                        palette: palette,
                        child: child ?? const SizedBox.shrink(),
                      ),
                    );
                  },
                );
              },
              home: const AppShell(),
            );
          },
        ),
      ),
    );
  }
}
