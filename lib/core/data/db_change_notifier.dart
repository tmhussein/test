// lib/core/data/db_change_notifier.dart
import 'dart:async';

import 'package:flutter/foundation.dart';

/// مُنبّه بسيط لتغيّرات قاعدة البيانات داخل التطبيق.
///
/// أي عملية كتابة (Insert/Update/Delete) ينبغي أن تستدعي [bump] لكي تستطيع
/// الشاشات إعادة تحميل بياناتها تلقائيًا بدون الحاجة لزر (تحديث).
class DbChangeNotifier {
  DbChangeNotifier._();

  /// رقم مراجعة (Revision) يزداد كلما حدث تغيير في قاعدة البيانات.
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static Timer? _debounce;
  static int _pending = 0;

  /// إشعار بتغيير قاعدة البيانات.
  ///
  /// - افتراضيًا: يتم دمج النداءات المتقاربة خلال نافذة قصيرة لتقليل عدد
  ///   rebuilds أثناء الاستيراد/العمليات الدُفعية.
  /// - إذا احتجت إشعارًا فوريًا بدون دمج: استخدم bump(coalesce: false).
  static void bump({bool coalesce = true}) {
    if (!coalesce) {
      revision.value = revision.value + 1;
      return;
    }

    _pending++;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 50), () {
      final add = _pending;
      _pending = 0;
      if (add <= 0) return;
      revision.value = revision.value + add;
    });
  }
}
