## TAAM Warehouse - Fixes Applied

Date: 2026-03-02 16:17

- **lib/features/incoming/data/incoming_dao.dart**: C-01: جعل الوصول لقاعدة البيانات Lazy عبر getter + H-01: التحقق من qty>0 واسم المادة في addLine/updateLine وداخل addManyLines.
- **lib/features/outgoing/data/outgoing_dao.dart**: C-01/H-01: Lazy DB getter + التحقق من qty>0 في addLine/updateLine وداخل addManyLines.
- **lib/features/departments/data/departments_dao.dart**: C-01: Lazy DB getter لتجنب كراش قبل init.
- **lib/database/database_service.dart**: C-02/M-04: توحيد وتعجيل stock_view باستخدام ranked CTE + C-04: منع حذف items المكررة واستبداله بتفريد name_key + C-05: فحص مسار VACUUM INTO + H-04: إعادة init بعد restore + H-05: فحص integrity_check مع foreign_key_check + M-05: حراسة auto backup عند إغلاق DB + إضافة CHECK(qty>0) في جداول السطور للمنصّبات الجديدة.

Date: 2026-03-02 16:40

- **lib/core/widgets/excel_table.dart**: H-03/H-07/L-04: استخدام SettingsDao بدل الوصول المباشر لقاعدة البيانات + Cache لتقليل القراءات + منع تضخم settings (حد 8KB) + تثبيت معرّف العمود بدون الاعتماد على العنوان (لتجنب مشاكل تبديل اللغة).
- **lib/core/data/db_change_notifier.dart**: H-06: إضافة دمج (coalescing) لنداءات bump خلال 50ms لتقليل rebuilds أثناء العمليات الدُفعية.
- **lib/core/widgets/app_shell.dart**: M-02: جعل الشريط الجانبي Responsive (يتحوّل إلى Drawer عند ضيق النافذة).
