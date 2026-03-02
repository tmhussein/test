// lib/core/widgets/app_shell_scope.dart
import 'package:flutter/widgets.dart';

/// Scope بسيط لتمكين شاشات داخل AppShell من تغيير تبويب السايدبار
/// بدون Navigator (حتى يبقى المؤشر على نفس القسم في الشريط الجانبي).
class AppShellScope extends InheritedWidget {
  const AppShellScope({
    super.key,
    required this.index,
    required this.setIndex,
    required super.child,
  });

  final int index;
  final void Function(int index) setIndex;

  static AppShellScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppShellScope>();
    assert(scope != null, 'AppShellScope غير موجود في الشجرة.');
    return scope!;
  }

  @override
  bool updateShouldNotify(AppShellScope oldWidget) {
    return index != oldWidget.index;
  }
}
