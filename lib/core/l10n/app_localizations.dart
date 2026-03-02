// lib/core/l10n/app_localizations.dart
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Localizations بسيطة داخل المشروع (بدون ARB) حتى نقدر نترجم شوي شوي.
/// - الافتراضي عربي.
/// - إذا مفتاح غير موجود بالإنجليزي يرجع العربي تلقائيًا.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static const supportedLocales = <Locale>[
    Locale('ar'),
    Locale('en'),
  ];

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static AppLocalizations of(BuildContext context) {
    final v = Localizations.of<AppLocalizations>(context, AppLocalizations);
    assert(v != null, 'AppLocalizations غير موجود في الشجرة.');
    return v!;
  }

  String get languageCode {
    final c = locale.languageCode.toLowerCase();
    return (c == 'en') ? 'en' : 'ar';
  }

  String t(String key) {
    final lang = languageCode;
    final m = _strings[key];
    if (m == null) return key;
    return m[lang] ?? m['ar'] ?? key;
  }

  // =========================
  // Helpers (dynamic)
  // =========================

  /// فاصل القوائم (،) بالعربي و (, ) بالإنجليزي.
  String get listSeparator => (languageCode == 'en') ? ', ' : '، ';

  String incomingDocLabel(int id) =>
      (languageCode == 'en') ? 'IN #$id' : 'وارد #$id';

  String outgoingDocLabel(int id) =>
      (languageCode == 'en') ? 'OUT #$id' : 'صادر #$id';

  String incomingDocTitle(int id) =>
      (languageCode == 'en') ? 'Incoming Receipt #$id' : 'وصل وارد #$id';

  String outgoingDocTitle(int id) =>
      (languageCode == 'en') ? 'Outgoing Receipt #$id' : 'وصل صادر #$id';

  
String lostDamagedDocLabel(int id) =>
    (languageCode == 'en') ? 'LD #$id' : 'تالف/مفقود #$id';

String lostDamagedDocTitle(int id) =>
    (languageCode == 'en') ? 'Lost/Damaged Receipt #$id' : 'وصل تالف/مفقود #$id';

String lostDamagedSearchHint(String deptDisplayName) => (languageCode == 'en')
    ? 'Search in $deptDisplayName (note/item/receiver)'
    : 'بحث داخل $deptDisplayName (ملاحظة/مادة/مستلم)';

String stockReportSaved(String path) => (languageCode == 'en')
    ? 'Report saved: $path'
    : 'تم حفظ التقرير: $path';

String printFailed(String err) => (languageCode == 'en')
    ? 'Print failed: $err'
    : 'فشل الطباعة: $err';


String commonDeleteLineQuestion(String itemName) => (languageCode == 'en')
    ? 'Delete: $itemName ?'
    : 'حذف: $itemName ؟';

String departmentDeleteQuestion(String deptName) => (languageCode == 'en')
    ? 'Delete department: "$deptName" ?'
    : 'حذف القسم: "$deptName" ؟';


String tempOutgoingDocTitle(int id) => (languageCode == 'en')
    ? 'Temporary Outgoing Receipt #$id'
    : 'وصل صادر مؤقت #$id';

String tempOutgoingCloseQuestion(int id) => (languageCode == 'en')
    ? 'Are you sure you want to close receipt #$id?'
    : 'هل أنت متأكد من إغلاق الوصل #$id؟';

String tempOutgoingClosedSuccess(int id) => (languageCode == 'en')
    ? 'Receipt #$id closed successfully'
    : 'تم إغلاق الوصل #$id بنجاح';

String closeFailed(String err) => (languageCode == 'en')
    ? 'Close failed: $err'
    : 'فشل الإغلاق: $err';


String backupDeleteQuestion(String path) => (languageCode == 'en')
    ? 'Do you want to delete this backup?\n$path'
    : 'هل تريد حذف هذه النسخة؟\n$path';

String backupRestoreConfirm(String path) => (languageCode == 'en')
    ? 'This will replace the current database with:\n$path\n\nContinue?'
    : 'سيتم استبدال قاعدة البيانات الحالية بالنسخة:\n$path\n\nهل تريد المتابعة؟';

String backupAutoStatus(String lastRun, String nextRun) => (languageCode == 'en')
    ? 'Last run: $lastRun  |  Next: $nextRun'
    : 'آخر تشغيل: $lastRun  |  القادم: $nextRun';

String backupAutoLastError(String err) => (languageCode == 'en')
    ? 'Last error: $err'
    : 'آخر خطأ: $err';

// =========================
  // Common
  // =========================

  String get appTitle => t('app_title');

  // Navigation
  String get navDashboard => t('nav_dashboard');
  String get navIncoming => t('nav_incoming');
  String get navOutgoing => t('nav_outgoing');
  String get navStock => t('nav_stock');
  String get navMovements => t('nav_movements');
  String get navDepartments => t('nav_departments');
  String get navBackup => t('nav_backup');

  // Dashboard
  String get dashboardProjects => t('dashboard_projects');
  String get dashboardIncomingReceipts => t('dashboard_incoming_receipts');
  String get dashboardOutgoingReceipts => t('dashboard_outgoing_receipts');
  String get dashboardStockRows => t('dashboard_stock_rows');
  String get dashboardOverviewTitle => t('dashboard_overview_title');
  String get dashboardLastUpdate => t('dashboard_last_update');
  String get dashboardQuickAccess => t('dashboard_quick_access');
  String get dashboardStatsTitle => t('dashboard_stats_title');
  String get dashboardMovements7Days => t('dashboard_movements_7_days');
  String get dashboardActivityTitle => t('dashboard_activity_title');
  String get dashboardNoActivity => t('dashboard_no_activity');
  String get dashboardStockAlertsTitle => t('dashboard_stock_alerts_title');
  String get dashboardOutOfStock => t('dashboard_out_of_stock');
  String get dashboardNegativeStock => t('dashboard_negative_stock');
  String get dashboardStockAlertsHint => t('dashboard_stock_alerts_hint');
  String get dashboardStockOkHint => t('dashboard_stock_ok_hint');
  String get dashboardNoteSidebar => t('dashboard_note_sidebar');
  // Actions / Buttons
  String get actionChangeTheme => t('action_change_theme');
  // Theme picker
  String get themeCustomizeTitle => t('theme_customize_title');
  String get themeChooseColor => t('theme_choose_color');
  String get themeDarkMode => t('theme_dark_mode');
  String get actionSwitchToEnglish => t('action_switch_to_english');
  String get actionSwitchToArabic => t('action_switch_to_arabic');

  String get actionEdit => t('action_edit');
  String get actionDelete => t('action_delete');
  String get actionView => t('action_view');
  String get actionPrint => t('action_print');
  String get actionSave => t('action_save');
  String get actionClose => t('action_close');
  String get actionBack => t('action_back');
  String get actionPdf => t('action_pdf');

String get commonOptional => t('common_optional');

// Departments
String get departmentsAdd => t('departments_add');
String get departmentsNameLabel => t('departments_name_label');
String get departmentsSearchHint => t('departments_search_hint');
String get departmentsAddDialogTitle => t('departments_add_dialog_title');
String get departmentsEditDialogTitle => t('departments_edit_dialog_title');
String get departmentsNoProjects => t('departments_no_projects');
String get departmentsFixedCannotDelete => t('departments_fixed_cannot_delete');

String departmentsDeleteFailed(String err) => (languageCode == 'en')
    ? 'Delete failed: $err'
    : 'تعذر الحذف: $err';

// Incoming/Outgoing import
String get itemNotFoundInIncoming => t('item_not_found_in_incoming');
String get itemImportedBasicData => t('item_imported_basic_data');
String get importItemDataButton => t('import_item_data_button');

String get commonConfirm => t('common_confirm');
String get commonSaved => t('common_saved');

// Outgoing document
String get outgoingReceiptNotesLabel => t('outgoing_receipt_notes_label');
String get outgoingAddItem => t('outgoing_add_item');
String get tempOutgoingCloseTitle => t('temp_outgoing_close_title');
  String get tempOutgoingCloseMsgLost => t('temp_outgoing_close_msg_lost');
  String get tempOutgoingCloseMsgSameDept => t('temp_outgoing_close_msg_same_dept');
String get tempOutgoingOnlySnack => t('temp_outgoing_only_snack');
String get pdfExported => t('pdf_exported');
String get pdfExportFailed => t('pdf_export_failed');

// Return
String get returnTitle => t('return_title');
String get returnItemLabel => t('return_item_label');
String get returnAvailableLabel => t('return_available_label');
String get returnQtyLabel => t('return_qty_label');
// Temporary outgoing
String get tempOutgoingTitle => t('temp_outgoing_title');
String get tempOutgoingDeleteDocQuestion => t('temp_outgoing_delete_doc_question');
String get tempOutgoingSearchHint => t('temp_outgoing_search_hint');
String get tempOutgoingNewDoc => t('temp_outgoing_new_doc');
String get tempOutgoingNoDocs => t('temp_outgoing_no_docs');
String get tempOutgoingNewDocDialogTitle => t('temp_outgoing_new_doc_dialog_title');

  String get commonRefresh => t('common_refresh');
  String get commonUpdate => t('common_update');
  String get commonSearch => t('common_search');
  String get commonProject => t('common_project');
  String get movementsFilterType => t('movements_filter_type');
  String get movementsDateFrom => t('movements_date_from');
  String get movementsDateTo => t('movements_date_to');
  String get movementsDateClear => t('movements_date_clear');
  String get commonAll => t('common_all');
  String get commonPageSize => t('common_page_size');
  String get commonTotal => t('common_total');
  String get commonPrevious => t('common_previous');
  String get commonNext => t('common_next');
  String get commonActions => t('common_actions');
  String get commonOpen => t('common_open');
  String get commonSavePdf => t('common_save_pdf');
  String get commonSaveExcel => t('common_save_excel');

  // Backup
  String get backupTitle => t('backup_title');
  String get backupManualSafe => t('backup_manual_safe');
  String get backupRestoreFromFile => t('backup_restore_from_file');
  String get backupChooseFolder => t('backup_choose_folder');
  String get backupCreate => t('backup_create');
  String get backupNoManualFolder => t('backup_no_manual_folder');
  String get backupNoManualBackups => t('backup_no_manual_backups');
  String get backupRestore => t('backup_restore');
  String get backupAutoSeparate => t('backup_auto_separate');
  String get backupAutoSeparate1 => t('backup_auto_separate_1');
  String get backupAutoSeparate2 => t('backup_auto_separate_2');
  String get backupAutoFolder => t('backup_auto_folder');
  String get backupAutoFolder1 => t('backup_auto_folder_1');
  String get backupAutoFolder2 => t('backup_auto_folder_2');
  String get backupNoAutoFolder => t('backup_no_auto_folder');
  String get backupEveryHours => t('backup_every_hours');
  String get backupSaveSettings => t('backup_save_settings');
  String get backupRunNow => t('backup_run_now');
  String get backupNoBackups => t('backup_no_backups');
  String get backupAutoCopiesTitle => t('backup_auto_copies_title');
  String get backupAutoCopiesTitle1 => t('backup_auto_copies_title_1');
  String get backupAutoCopiesTitle2 => t('backup_auto_copies_title_2');

String get commonContinue => t('common_continue');

// Backup messages
String get backupSafeCreatedSnack => t('backup_safe_created_snack');
String get backupAutoSettingsSavedSnack => t('backup_auto_settings_saved_snack');
String get backupAutoRunSnack => t('backup_auto_run_snack');
String get backupPickFileDialogTitle => t('backup_pick_file_dialog_title');
String get backupFileNotAccessibleSnack => t('backup_file_not_accessible_snack');
String get backupRestoreDialogTitle => t('backup_restore_dialog_title');

String get backupRestoredTitle => t('backup_restored_title');
String get backupRestoredMsg => t('backup_restored_msg');
String get backupDeleteTitle => t('backup_delete_title');

// Stock filters
String get stockFilterOut => t('stock_filter_out');

  // Stock
  String get stockTitle => t('stock_title');
  String get stockSavePdf => t('stock_save_pdf');
  String get stockSaveExcel => t('stock_save_excel');
  String get stockPrint => t('stock_print');
  String get stockPrintDialogTitle => t('stock_print_dialog_title');
  String get stockPrintDialogQuestion => t('stock_print_dialog_question');
  String get stockSavePdfDialogTitle => t('stock_save_pdf_dialog_title');
  String get stockSaveExcelDialogTitle => t('stock_save_excel_dialog_title');

  // Movements
  String get movementsSavePdfDialogTitle => t('movements_save_pdf_dialog_title');
  String get movementsSaveExcelDialogTitle => t('movements_save_excel_dialog_title');
  String get stockPrintPdfSnack => t('stock_print_pdf_snack');
  String get stockPrintExcelSnack => t('stock_print_excel_snack');
  String get stockPrintFailedFallback => t('stock_print_failed_fallback');

  // Lost/Damaged
  String get lostDamagedTitle => t('lost_damaged_title');
  String get lostDamagedNewDoc => t('lost_damaged_new_doc');
  String get lostDamagedNoDocs => t('lost_damaged_no_docs');
  String get lostDamagedDeptMissing => t('lost_damaged_dept_missing');
  String get commonDelete => t('common_delete');
  String get commonCancel => t('common_cancel');
  String get commonCreate => t('common_create');
  String get commonOk => t('common_ok');

  String get commonConfirmDeleteTitle => t('common_confirm_delete_title');
  String get commonAlertTitle => t('common_alert_title');
  String get commonNoData => t('common_no_data');
  String get commonAddProjectFirst => t('common_add_project_first');

  String get commonAddItem => t('common_add_item');
  String get commonReceiptNew => t('common_receipt_new');

  String get commonAutoApplyHeaderFields => t('common_auto_apply_header_fields');
  String get commonAutoApplyHeaderHint => t('common_auto_apply_header_hint');

  // Fields
  String get fieldNotesOptional => t('field_notes_optional');

  // Columns (shared)
  String get colReceipt => t('col_receipt');
  String get colReceiptTypeNo => t('col_receipt_type_no');
  String get colDate => t('col_date');
  String get colProject => t('col_project');
  String get colItemsCount => t('col_items_count');
  String get colLastItems => t('col_last_items');
  String get colReceiver => t('col_receiver');
  String get colAddress => t('col_address');

  String get colItemName => t('col_item_name');
  String get colItemCode => t('col_item_code');
  String get colQty => t('col_qty');
  String get colUnit => t('col_unit');
  String get colEquipment => t('col_equipment');
  String get colEquipmentNo => t('col_equipment_no');
  String get colDriver => t('col_driver');
  String get colWorkSupervisor => t('col_work_supervisor');

  String get colNotes => t('col_notes');

  // Incoming
  String get incomingNewDocTitle => t('incoming_new_doc_title');
  String get incomingDeleteDocQuestion => t('incoming_delete_doc_question');
  String get incomingSearchHint => t('incoming_search_hint');

  // Outgoing
  String get outgoingNewDocTitle => t('outgoing_new_doc_title');
  String get outgoingDeleteDocQuestion => t('outgoing_delete_doc_question');
  String get outgoingSearchHint => t('outgoing_search_hint');
  String get outgoingReceiverOptional => t('outgoing_receiver_optional');
  String get outgoingAddressOptional => t('outgoing_address_optional');
  String get outgoingWorkSupervisorOptional => t('outgoing_work_supervisor_optional');
  String get outgoingEditDocTitle => t('outgoing_edit_doc_title');

  static const Map<String, Map<String, String>> _strings = {
    // App
    'app_title': {
      'ar': 'مخازن تام',
      'en': 'TAAM Warehouse',
    },

    // Nav
    'nav_dashboard': {
      'ar': 'الرئيسية',
      'en': 'Dashboard',
    },
    'nav_incoming': {
      'ar': 'الوارد',
      'en': 'Incoming',
    },
    'nav_outgoing': {
      'ar': 'الصادر',
      'en': 'Outgoing',
    },
    'nav_stock': {
      'ar': 'المخزن',
      'en': 'Stock',
    },
    'nav_movements': {
      'ar': 'الحركات',
      'en': 'Movements',
    },
    'nav_departments': {
      'ar': 'الأقسام',
      'en': 'Departments',
    },
    'nav_backup': {
      'ar': 'نسخ احتياطي',
      'en': 'Backup',
    },

    // Movements
    'movements_date_from': {
      'ar': 'من تاريخ',
      'en': 'From date',
    },
    'movements_date_to': {
      'ar': 'إلى تاريخ',
      'en': 'To date',
    },
    'movements_date_clear': {
      'ar': 'مسح التاريخ',
      'en': 'Clear dates',
    },

    // Dashboard
    'dashboard_projects': {
      'ar': 'الأقسام',
      'en': 'Departments',
    },
    'dashboard_incoming_receipts': {
      'ar': 'وصولات الوارد',
      'en': 'Incoming receipts',
    },
    'dashboard_outgoing_receipts': {
      'ar': 'وصولات الصادر',
      'en': 'Outgoing receipts',
    },
    'dashboard_stock_rows': {
      'ar': 'صفوف المخزن',
      'en': 'Stock rows',
    },
    'dashboard_overview_title': {
      'ar': 'نظرة عامة',
      'en': 'Overview',
    },
    'dashboard_last_update': {
      'ar': 'آخر تحديث',
      'en': 'Last update',
    },
    'dashboard_quick_access': {
      'ar': 'وصول سريع',
      'en': 'Quick access',
    },
    'dashboard_stats_title': {
      'ar': 'إحصائيات',
      'en': 'Statistics',
    },
    'dashboard_movements_7_days': {
      'ar': 'حركة آخر 7 أيام',
      'en': 'Movements (7 days)',
    },
    'dashboard_activity_title': {
      'ar': 'آخر الحركات',
      'en': 'Recent activity',
    },
    'dashboard_no_activity': {
      'ar': 'لا توجد حركات بعد',
      'en': 'No activity yet',
    },
    'dashboard_stock_alerts_title': {
      'ar': 'تنبيهات المخزن',
      'en': 'Stock alerts',
    },
    'dashboard_out_of_stock': {
      'ar': 'نفاد/صفر',
      'en': 'Out/Zero',
    },
    'dashboard_negative_stock': {
      'ar': 'سالب',
      'en': 'Negative',
    },
    'dashboard_stock_alerts_hint': {
      'ar': 'افتح المخزن لمراجعة الأصناف المنتهية أو السالبة.',
      'en': 'Open Stock to review out/negative items.',
    },
    'dashboard_stock_ok_hint': {
      'ar': 'لا توجد تنبيهات حالياً.',
      'en': 'No alerts right now.',
    },
    'dashboard_note_sidebar': {
      'ar': 'ملاحظة: التنقّل بين الأقسام يتم من السايدبار.',
      'en': 'Note: Use the sidebar to navigate between sections.',
    },

    // Top actions
    'action_change_theme': {
      'ar': 'تغيير الثيم',
      'en': 'Theme',
    },

    // Theme picker dialog
    'theme_customize_title': {
      'ar': 'تخصيص الثيم',
      'en': 'Theme settings',
    },
    'theme_choose_color': {
      'ar': 'اختر لون الثيم',
      'en': 'Choose theme color',
    },
    'theme_dark_mode': {
      'ar': 'مظهر داكن',
      'en': 'Dark mode',
    },
    'action_switch_to_english': {
      'ar': 'English',
      'en': 'English',
    },
    'action_switch_to_arabic': {
      'ar': 'العربية',
      'en': 'Arabic',
    },

    // ActionTextButton (common)
    'action_edit': {
      'ar': 'تعديل',
      'en': 'Edit',
    },
    'action_delete': {
      'ar': 'حذف',
      'en': 'Delete',
    },
    'action_view': {
      'ar': 'عرض',
      'en': 'View',
    },
    'action_print': {
      'ar': 'طباعة',
      'en': 'Print',
    },
    'action_save': {
      'ar': 'حفظ',
      'en': 'Save',
    },
    'action_close': {
      'ar': 'إغلاق',
      'en': 'Close',
    },
    'action_back': {
      'ar': 'رجوع',
      'en': 'Back',
    },
    'action_finish': {
      'ar': 'إنهاء',
      'en': 'Finish',
    },
    'action_pdf': {
      'ar': 'PDF',
      'en': 'PDF',
    },

    // Common
    'common_refresh': {
      'ar': 'تحديث',
      'en': 'Refresh',
    },
    'common_update': {
      'ar': 'تحديث',
      'en': 'Update',
    },
    'common_search': {
      'ar': 'بحث',
      'en': 'Search',
    },
    'common_project': {
      'ar': 'القسم',
      'en': 'Department',
    },
    'movements_filter_type': {
      'ar': 'نوع الحركة',
      'en': 'Type',
    },
    'common_all': {
      'ar': 'الكل',
      'en': 'All',
    },
    'common_page_size': {
      'ar': 'حجم الصفحة',
      'en': 'Page size',
    },
    'common_total': {
      'ar': 'إجمالي',
      'en': 'Total',
    },
    'common_previous': {
      'ar': 'السابق',
      'en': 'Prev',
    },
    'common_next': {
      'ar': 'التالي',
      'en': 'Next',
    },
    'common_actions': {
      'ar': 'إجراءات',
      'en': 'Actions',
    },
    'common_open': {
      'ar': 'فتح',
      'en': 'Open',
    },
    'common_save_pdf': {
      'ar': 'حفظ PDF',
      'en': 'Save PDF',
    },
    'common_save_excel': {
      'ar': 'حفظ Excel',
      'en': 'Save Excel',
    },
    'common_delete': {
      'ar': 'حذف',
      'en': 'Delete',
    },
    'common_cancel': {
      'ar': 'إلغاء',
      'en': 'Cancel',
    },
    'common_create': {
      'ar': 'إنشاء',
      'en': 'Create',
    },
    'common_ok': {
      'ar': 'موافق',
      'en': 'OK',
    },
    'common_confirm_delete_title': {
      'ar': 'تأكيد الحذف',
      'en': 'Confirm delete',
    },
    'common_alert_title': {
      'ar': 'تنبيه',
      'en': 'Alert',
    },
    'common_no_data': {
      'ar': 'لا توجد بيانات',
      'en': 'No data',
    },
    'common_add_project_first': {
      'ar': 'أضف قسم أولًا من صفحة الأقسام.',
      'en': 'Please add a department first from the Departments page.',
    },
    'common_add_item': {
      'ar': 'إضافة مادة',
      'en': 'Add item',
    },
    'common_receipt_new': {
      'ar': 'وصل جديد',
      'en': 'New receipt',
    },

    'common_auto_apply_header_fields': {
      'ar': 'بيانات ثابتة للوصل (تتطبق تلقائيًا على المواد الجديدة)',
      'en': 'Receipt default fields (auto-applied to new items)',
    },
    'common_auto_apply_header_hint': {
      'ar': 'يمكنك تعديل هذه الحقول هنا مرة واحدة، وتبقى داخل نافذة المادة لتعديل مادة واحدة فقط عند الحاجة.',
      'en': 'Edit these once here; item dialog still contains the same fields to adjust a single item when needed.',
    },

    'field_notes_optional': {
      'ar': 'ملاحظات (اختياري)',
      'en': 'Notes (optional)',
    },

    // Columns
    'col_receipt': {
      'ar': 'الوصل',
      'en': 'Receipt',
    },
    'col_receipt_type_no': {
      'ar': 'نوع ورقم الوصل',
      'en': 'Receipt type & no.',
    },
    'col_date': {
      'ar': 'التاريخ',
      'en': 'Date',
    },
    'col_project': {
      'ar': 'القسم',
      'en': 'Department',
    },
    'col_items_count': {
      'ar': 'عدد المواد',
      'en': 'Items',
    },
    'col_last_items': {
      'ar': 'آخر مواد',
      'en': 'Last items',
    },
    'col_receiver': {
      'ar': 'المستلم',
      'en': 'Receiver',
    },
    'col_address': {
      'ar': 'العنوان',
      'en': 'Address',
    },

    'col_item_name': {
      'ar': 'اسم المادة',
      'en': 'Item name',
    },
    'col_item_code': {
      'ar': 'كود المادة',
      'en': 'Item code',
    },
    'col_qty': {
      'ar': 'الكمية',
      'en': 'Qty',
    },
    'col_unit': {
      'ar': 'الوحدات',
      'en': 'Unit',
    },
    'col_equipment': {
      'ar': 'المعدة',
      'en': 'Equipment',
    },
    'col_equipment_no': {
      'ar': 'رقم المعدة',
      'en': 'Equipment No.',
    },
    'col_driver': {
      'ar': 'السائق',
      'en': 'Driver',
    },
    'col_notes': {
      'ar': 'الملاحظات',
      'en': 'Notes',
    },
    'col_work_supervisor': {
      'ar': 'مشرف العمل',
      'en': 'Work Supervisor',
    },


    // Incoming
    'incoming_new_doc_title': {
      'ar': 'وصل وارد جديد',
      'en': 'New incoming receipt',
    },
    'incoming_delete_doc_question': {
      'ar': 'حذف وصل الوارد بالكامل؟',
      'en': 'Delete the entire incoming receipt?',
    },
    'incoming_search_hint': {
      'ar': 'بحث (يدعم: رقم الوصل، اسم القسم، اسم المادة، كود المادة، رقم المعدة، السائق، الملاحظات...)',
      'en': 'Search (receipt no., department, item name, item code, equipment no., driver, notes...)',
    },

    // Outgoing
    'outgoing_new_doc_title': {
      'ar': 'وصل صادر جديد',
      'en': 'New outgoing receipt',
    },
    'outgoing_delete_doc_question': {
      'ar': 'حذف وصل الصادر بالكامل؟',
      'en': 'Delete the entire outgoing receipt?',
    },
    'outgoing_search_hint': {
      'ar': 'بحث (يدعم: رقم الوصل، اسم القسم، اسم المادة، كود المادة، رقم المعدة، السائق، المستلم، الملاحظات...)',
      'en': 'Search (receipt no., department, item name, item code, equipment no., driver, receiver, notes...)',
    },
    'outgoing_receiver_optional': {
      'ar': 'المستلم (اختياري)',
      'en': 'Receiver (optional)',
    },
    'outgoing_address_optional': {
      'ar': 'العنوان (اختياري)',
      'en': 'Address (optional)',
    },

    'outgoing_work_supervisor_optional': {
      'ar': 'مشرف العمل (اختياري)',
      'en': 'Work supervisor (optional)',
    },
    'outgoing_edit_doc_title': {
      'ar': 'تعديل بيانات وصل الصادر',
      'en': 'Edit outgoing receipt',
    },

    // Backup
    'backup_title': {'ar': 'النسخ الاحتياطي', 'en': 'Backup'},
    'backup_manual_safe': {'ar': 'النسخ اليدوي (آمن)', 'en': 'Manual Backup (Safe)'},
    'backup_restore_from_file': {'ar': 'استعادة من ملف', 'en': 'Restore from File'},
    'backup_choose_folder': {'ar': 'مجلد النسخ', 'en': 'Backup Folder'},
    'backup_create': {'ar': 'إنشاء', 'en': 'Create'},
    'backup_no_manual_folder': {'ar': 'لم يتم اختيار مجلد للنسخ اليدوي', 'en': 'No folder selected for manual backups'},
    'backup_no_manual_backups': {'ar': 'لا توجد نسخ يدوية', 'en': 'No manual backups'},
    'backup_restore': {'ar': 'استعادة', 'en': 'Restore'},
    'backup_auto_separate': {'ar': 'النسخ التلقائي (منفصل)', 'en': 'Auto Backup (Separate)'},
    'backup_auto_separate_1': {'ar': 'النسخ التلقائي (منفصل) 1', 'en': 'Auto Backup (Separate) 1'},
    'backup_auto_separate_2': {'ar': 'النسخ التلقائي (منفصل) 2', 'en': 'Auto Backup (Separate) 2'},
    'backup_auto_folder': {'ar': 'مجلد التلقائي', 'en': 'Auto Folder'},
    'backup_auto_folder_1': {'ar': 'مجلد التلقائي 1', 'en': 'Auto Folder 1'},
    'backup_auto_folder_2': {'ar': 'مجلد التلقائي 2', 'en': 'Auto Folder 2'},
    'backup_no_auto_folder': {'ar': 'لم يتم اختيار مجلد للنسخ التلقائي', 'en': 'No folder selected for auto backups'},
    'backup_every_hours': {'ar': 'كل (ساعات):', 'en': 'Every (hours):'},
    'backup_save_settings': {'ar': 'حفظ الإعدادات', 'en': 'Save Settings'},
    'backup_run_now': {'ar': 'تنفيذ نسخة الآن', 'en': 'Run Now'},
    'backup_auto_copies_title': {'ar': 'نسخ تلقائية', 'en': 'Auto Backups'},
    'backup_auto_copies_title_1': {'ar': 'نسخ تلقائية 1', 'en': 'Auto Backups 1'},
    'backup_auto_copies_title_2': {'ar': 'نسخ تلقائية 2', 'en': 'Auto Backups 2'},
    'backup_no_backups': {'ar': 'لا توجد نسخ', 'en': 'No backups'},

    // Stock
    'stock_title': {'ar': 'المخزن', 'en': 'Stock'},
    'stock_save_pdf': {'ar': 'حفظ PDF', 'en': 'Save PDF'},
    'stock_save_excel': {'ar': 'حفظ Excel', 'en': 'Save Excel'},
    'stock_print': {'ar': 'طباعة', 'en': 'Print'},
    'stock_print_dialog_title': {'ar': 'طباعة تقرير المخزن', 'en': 'Print Stock Report'},
    'stock_print_dialog_question': {'ar': 'شنو تريد تطبع؟', 'en': 'What do you want to print?'},
    'stock_save_pdf_dialog_title': {'ar': 'حفظ تقرير المخزن PDF', 'en': 'Save Stock Report (PDF)'},
    'stock_save_excel_dialog_title': {'ar': 'حفظ تقرير المخزن Excel', 'en': 'Save Stock Report (Excel)'},
    'movements_save_pdf_dialog_title': {'ar': 'حفظ تقرير الحركات PDF', 'en': 'Save Movements Report (PDF)'},
    'movements_save_excel_dialog_title': {'ar': 'حفظ تقرير الحركات Excel', 'en': 'Save Movements Report (Excel)'},
    'stock_print_pdf_snack': {'ar': 'تم فتح خيار الطباعة لملف PDF.', 'en': 'Print dialog opened for PDF.'},
    'stock_print_excel_snack': {'ar': 'تم فتح خيار الطباعة لملف Excel.', 'en': 'Print dialog opened for Excel.'},
    'stock_print_failed_fallback': {'ar': 'فشل الطباعة.', 'en': 'Print failed.'},

    // Lost/Damaged
    'lost_damaged_title': {'ar': 'تالف/مفقود', 'en': 'Lost/Damaged'},
    'lost_damaged_new_doc': {'ar': 'وصل جديد', 'en': 'New Receipt'},
    'lost_damaged_no_docs': {'ar': 'لا توجد وصولات', 'en': 'No receipts'},
    'lost_damaged_dept_missing': {
      'ar': 'قسم تالف/مفقود غير موجود. أنشئه من شاشة الأقسام بالاسم: تالف/مفقود',
      'en': 'Lost/Damaged department not found. Create it from Departments screen with name: تالف/مفقود'
    },


'common_optional': {'ar': '(اختياري)', 'en': '(optional)'},

// Departments
'departments_add': {'ar': 'إضافة', 'en': 'Add'},
'departments_name_label': {'ar': 'اسم القسم', 'en': 'Department name'},
'departments_search_hint': {'ar': 'بحث سريع', 'en': 'Quick search'},
'departments_add_dialog_title': {'ar': 'إضافة قسم', 'en': 'Add project'},
'departments_edit_dialog_title': {'ar': 'تعديل قسم', 'en': 'Edit project'},
'departments_no_projects': {'ar': 'لا توجد أقسام', 'en': 'No projects'},
'departments_fixed_cannot_delete': {'ar': 'هذا القسم ثابت ولا يمكن حذفه.', 'en': 'This project is fixed and cannot be deleted.'},

// Import
'item_not_found_in_incoming': {'ar': 'هذه المادة غير موجودة مسبقًا في الوارد.', 'en': 'This item is not found in Incoming records.'},
'item_imported_basic_data': {'ar': 'تم استيراد البيانات الأساسية للمادة.', 'en': 'Item basic data imported.'},
'import_item_data_button': {'ar': 'استيراد بيانات المادة (الوحدات/المعدة/رقمها/كودها)', 'en': 'Import item data (units/equipment/no/code)'},


'common_confirm': {'ar': 'تأكيد', 'en': 'Confirm'},
'common_saved': {'ar': 'تم الحفظ', 'en': 'Saved'},

// Outgoing doc
'outgoing_receipt_notes_label': {'ar': 'ملاحظات الوصل', 'en': 'Receipt notes'},
'outgoing_add_item': {'ar': 'إضافة مادة', 'en': 'Add item'},
'temp_outgoing_close_title': {'ar': 'إغلاق الصادر المؤقت', 'en': 'Close Temporary Outgoing'},
	'temp_outgoing_close_msg_lost': {'ar': 'سيتم إغلاق الوصل وتحويل المتبقي غير المُرجع إلى قسم تالف/مفقود.', 'en': 'The receipt will be closed and the unreturned remainder will be moved to the Lost/Damaged department.'},
	'temp_outgoing_close_msg_same_dept': {'ar': 'سيتم إغلاق الوصل وتحويل المتبقي غير المُرجع إلى صادر دائمي (في نفس القسم).', 'en': 'The receipt will be closed and the unreturned remainder will be moved to Permanent Outgoing (same department).'},
'temp_outgoing_only_snack': {'ar': 'وصولات الصادر المؤقت متاحة فقط من قسم الصادر المؤقت.', 'en': 'Temporary outgoing receipts are only available from Temporary Outgoing section.'},
'pdf_exported': {'ar': 'تم تصدير PDF:', 'en': 'PDF exported:'},
'pdf_export_failed': {'ar': 'فشل تصدير PDF:', 'en': 'PDF export failed:'},

// Return
'return_title': {'ar': 'تسجيل إرجاع', 'en': 'Register Return'},
'return_item_label': {'ar': 'المادة:', 'en': 'Item:'},
'return_available_label': {'ar': 'المتاح للإرجاع:', 'en': 'Available to return:'},
'return_qty_label': {'ar': 'كمية الإرجاع', 'en': 'Return quantity'},

// Temporary outgoing
'temp_outgoing_title': {'ar': 'الصادر المؤقت', 'en': 'Temporary Outgoing'},
'temp_outgoing_delete_doc_question': {'ar': 'حذف وصل الصادر المؤقت بالكامل؟', 'en': 'Delete the temporary outgoing receipt entirely?'},
'temp_outgoing_search_hint': {'ar': 'بحث داخل الصادر المؤقت (قسم/مستلم/ملاحظة/مادة/رقم الوصل)', 'en': 'Search temporary outgoing (department/receiver/note/item/receipt id)'},
'temp_outgoing_new_doc': {'ar': 'وصل مؤقت جديد', 'en': 'New Temporary Receipt'},
'temp_outgoing_no_docs': {'ar': 'لا توجد وصولات مؤقتة مفتوحة', 'en': 'No open temporary receipts'},
'temp_outgoing_new_doc_dialog_title': {'ar': 'وصل صادر مؤقت جديد', 'en': 'New Temporary Outgoing Receipt'},


'common_continue': {'ar': 'متابعة', 'en': 'Continue'},

// Backup messages
'backup_safe_created_snack': {'ar': 'تم إنشاء النسخة الاحتياطية الآمنة بنجاح', 'en': 'Safe backup created successfully'},
'backup_auto_settings_saved_snack': {'ar': 'تم حفظ إعدادات النسخ التلقائي', 'en': 'Auto backup settings saved'},
'backup_auto_run_snack': {'ar': 'تم إنشاء نسخة تلقائية الآن', 'en': 'Auto backup created now'},
'backup_pick_file_dialog_title': {'ar': 'اختر ملف النسخة الاحتياطية', 'en': 'Choose backup file'},
'backup_file_not_accessible_snack': {'ar': 'الملف غير موجود أو لا يمكن الوصول إليه.', 'en': 'File not found or cannot be accessed.'},
'backup_restore_dialog_title': {'ar': 'استعادة نسخة احتياطية', 'en': 'Restore Backup'},

// Stock filters
'stock_filter_out': {'ar': 'نفاد', 'en': 'Out'},


'backup_restored_title': {'ar': 'تمت الاستعادة', 'en': 'Restored'},
'backup_restored_msg': {'ar': 'تمت استعادة النسخة. يرجى إعادة تشغيل التطبيق.', 'en': 'Backup restored. Please restart the app.'},
'backup_delete_title': {'ar': 'حذف النسخة', 'en': 'Delete Backup'},

  };
}

class _AppLocalizationsDelegate extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) {
    final c = locale.languageCode.toLowerCase();
    return c == 'ar' || c == 'en';
  }

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(AppLocalizations(locale));
  }

  @override
  bool shouldReload(covariant LocalizationsDelegate<AppLocalizations> old) => false;
}

extension AppLocalizationsX on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}