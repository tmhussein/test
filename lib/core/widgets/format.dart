// lib/core/widgets/format.dart
import 'package:intl/intl.dart';

final _dateFmt = DateFormat('yyyy/MM/dd');

String fmtDate(int ms) {
  return _dateFmt.format(DateTime.fromMillisecondsSinceEpoch(ms));
}

/// تنسيق رقم للعرض (مع فواصل آلاف) ويخفي .0 تلقائيًا.
String fmtNum(num v) {
  final f = NumberFormat('#,##0.###');
  return f.format(v);
}

/// تنسيق رقم مناسب لحقول الإدخال (بدون فواصل آلاف)
/// - إذا كان الرقم صحيحًا (مثل 5.0) يرجع "5"
/// - إذا كان فيه كسور يرجعها بدون أصفار زائدة (مثل 5.25)
String fmtPlainNum(num v) {
  // رقم صحيح؟ (حتى لو كان double)
  final asInt = v.round();
  if ((v - asInt).abs() < 1e-9) return asInt.toString();

  // بدون فواصل آلاف وبدون أصفار زائدة في النهاية.
  final f = NumberFormat('0.#########');
  return f.format(v);
}
