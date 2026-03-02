// lib/features/stock/presentation/pdf/stock_report_pdf.dart
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/features/stock/data/stock_dao.dart';

class StockReportPdf {
  StockReportPdf._();

  /// هذا الخط موجود فعليًا ضمن pubspec.yaml (assets)
  static const String _baseFontAsset = 'assets/fonts/Cairo-Regular.ttf';
  static const String _boldFontAsset = 'assets/fonts/Cairo-Bold.ttf';

  /// لوغو TAAM ضمن assets
  static const String _logoAsset = 'assets/images/taam_logo.png';

  static Future<Uint8List> build({
    required String departmentName,
    required List<StockRow> rows,
  }) async {
    final baseData = await rootBundle.load(_baseFontAsset);
    final boldData = await rootBundle.load(_boldFontAsset);
    final baseFont = pw.Font.ttf(baseData);
    final boldFont = pw.Font.ttf(boldData);

    // ملاحظة: Cairo يدعم عربي + إنجليزي + أرقام بنفس الوقت.
    // نترك Helvetica كـ fallback لبعض الرموز الخاصة إذا احتجنا.
    final latinFont = pw.Font.helvetica();
    final latinBold = pw.Font.helveticaBold();

    final theme = pw.ThemeData.withFont(
      base: baseFont,
      bold: boldFont,
      italic: baseFont,
      boldItalic: boldFont,
    );

    pw.TextStyle styleArabic({
      double fontSize = 11,
      PdfColor? color,
      bool bold = false,
    }) {
      return pw.TextStyle(
        font: baseFont,
        fontSize: fontSize,
        fontWeight: bold ? pw.FontWeight.bold : null,
        color: color,
      );
    }

    pw.TextStyle styleLatin({
      double fontSize = 11,
      PdfColor? color,
      bool bold = false,
    }) {
      return pw.TextStyle(
        font: bold ? boldFont : baseFont,
        fontFallback: [latinFont, latinBold],
        fontSize: fontSize,
        fontWeight: bold ? pw.FontWeight.bold : null,
        color: color,
      );
    }

    final logoBytes = await rootBundle.load(_logoAsset);
    final logo = pw.MemoryImage(logoBytes.buffer.asUint8List());

    final doc = pw.Document(theme: theme);

    final headerBg = PdfColor.fromInt(0xFFFFE699); // مثل Excel
    final altRowBg = PdfColor.fromInt(0xFFF2F2F2);
    final qtyBg = PdfColor.fromInt(0xFFC6EFCE);

    final today = fmtDate(DateTime.now().millisecondsSinceEpoch);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.fromLTRB(16, 14, 16, 14),
        build: (context) {
          return [
            pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  _headerBlock(
                    departmentName: departmentName,
                    dateText: today,
                    logo: logo,
                    styleArabic: styleArabic,
                    styleLatin: styleLatin,
                  ),
                  pw.SizedBox(height: 12),
                  _table(
                    rows: rows,
                    headerBg: headerBg,
                    altRowBg: altRowBg,
                    qtyBg: qtyBg,
                    styleArabic: styleArabic,
                    styleLatin: styleLatin,
                  ),
                ],
              ),
            ),
          ];
        },
      ),
    );

    return doc.save();
  }

  static String _safeText(String? s) {
    final t = (s ?? '').trim();
    return t.isEmpty ? '\u00A0' : t; // NBSP حتى لا يصير قياس صفر
  }

  static bool _isAsciiOnly(String s) {
    for (final code in s.runes) {
      if (code > 0x007F) return false;
    }
    return true;
  }

  static pw.Widget _headerBlock({
    required String departmentName,
    required String dateText,
    required pw.ImageProvider logo,
    required pw.TextStyle Function({double fontSize, PdfColor? color, bool bold}) styleArabic,
    required pw.TextStyle Function({double fontSize, PdfColor? color, bool bold}) styleLatin,
  }) {
    pw.Widget colon() => pw.Text(':', style: styleLatin(fontSize: 11, bold: true));

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: [
        // عنوان بالوسط + لوغو أعلى يمين (RTL) بدون أي LTR حتى لا تنعكس الحروف
        pw.SizedBox(
          height: 48,
          child: pw.Stack(
            fit: pw.StackFit.expand,
            children: [
              pw.Align(
                alignment: pw.Alignment.topRight,
                child: pw.Container(
                  width: 140,
                  height: 48,
                  alignment: pw.Alignment.topRight,
                  padding: const pw.EdgeInsets.only(top: 2, right: 2),
                  child: pw.Image(logo, fit: pw.BoxFit.contain),
                ),
              ),
              pw.Align(
                alignment: pw.Alignment.topCenter,
                child: pw.Padding(
                  padding: const pw.EdgeInsets.only(top: 8),
                  child: pw.Text(
                    'سجل المواد',
                    style: styleArabic(fontSize: 14, bold: true),
                  ),
                ),
              ),
            ],
          ),
        ),
        pw.SizedBox(height: 8),

        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            pw.Text('القسم', style: styleArabic(fontSize: 11, bold: true)),
            pw.SizedBox(width: 4),
            colon(),
            pw.SizedBox(width: 6),
            pw.Text(_safeText(departmentName), style: styleArabic(fontSize: 11)),
          ],
        ),
        pw.SizedBox(height: 3),

        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.end,
          children: [
            pw.Text('التاريخ', style: styleArabic(fontSize: 11, bold: true)),
            pw.SizedBox(width: 4),
            colon(),
            pw.SizedBox(width: 6),
            // التاريخ LTR فقط لأنه أرقام/سلاش
            pw.Directionality(
              textDirection: pw.TextDirection.ltr,
              child: pw.Text(
                _safeText(dateText),
                style: styleLatin(fontSize: 11, bold: true),
              ),
            ),
          ],
        ),
      ],
    );
  }

  static pw.Widget _table({
    required List<StockRow> rows,
    required PdfColor headerBg,
    required PdfColor altRowBg,
    required PdfColor qtyBg,
    required pw.TextStyle Function({double fontSize, PdfColor? color, bool bold}) styleArabic,
    required pw.TextStyle Function({double fontSize, PdfColor? color, bool bold}) styleLatin,
  }) {
    const headers = <String>[
      'ملاحظات',
      'التاريخ',
      'السائق',
      'رقم المعدة',
      'المعدة',
      'الوحدات',
      'الكمية',
      'التفاصيل',
      'كود المادة',
    ];

    final border = pw.TableBorder.all(color: PdfColors.black, width: 0.7);

    pw.TextStyle _pickStyle(String text, {bool bold = false, double size = 10}) {
      final t = _safeText(text);
      return _isAsciiOnly(t)
          ? styleLatin(fontSize: size, bold: bold)
          : styleArabic(fontSize: size, bold: bold);
    }

    // Padding داخلي صغير حتى لا ينقص أول حرف بسبب حدود الخلية/الـ FittedBox
    pw.Widget _innerPad(pw.Widget child) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 1.6, vertical: 0.2),
        child: child,
      );
    }

    pw.Widget _fitOneLine({
      required String text,
      required pw.TextStyle style,
      required pw.TextDirection dir,
    }) {
      final t = _safeText(text);
      return pw.ConstrainedBox(
        constraints: const pw.BoxConstraints(minWidth: 1, minHeight: 1),
        child: pw.FittedBox(
          fit: pw.BoxFit.scaleDown,
          alignment: pw.Alignment.center,
          child: _innerPad(
            pw.Directionality(
              textDirection: dir,
              child: pw.Text(
                t,
                style: style,
                maxLines: 1,
                softWrap: false,
                textAlign: pw.TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    pw.Widget _wrapCentered({
      required String text,
      required pw.TextStyle style,
      required pw.TextDirection dir,
    }) {
      final t = _safeText(text);
      return _innerPad(
        pw.Directionality(
          textDirection: dir,
          child: pw.Text(
            t,
            style: style,
            textAlign: pw.TextAlign.center,
            softWrap: true,
          ),
        ),
      );
    }

    pw.Widget cell(
      String text, {
      bool ltr = false,
      bool oneLineFit = true,
      bool wrap = false,
      PdfColor? bg,
      pw.TextStyle? style,
    }) {
      final st = style ?? _pickStyle(text, size: 10);
      final dir = ltr ? pw.TextDirection.ltr : pw.TextDirection.rtl;

      return pw.Container(
        alignment: pw.Alignment.center,
        padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 7),
        decoration: bg == null ? null : pw.BoxDecoration(color: bg),
        child: wrap
            ? _wrapCentered(text: text, style: st, dir: dir)
            : (oneLineFit
                ? _fitOneLine(text: text, style: st, dir: dir)
                : _wrapCentered(text: text, style: st, dir: dir)),
      );
    }

    final colWidths = <int, pw.TableColumnWidth>{
      0: const pw.FlexColumnWidth(2.6), // ملاحظات
      1: const pw.FlexColumnWidth(1.9), // التاريخ
      2: const pw.FlexColumnWidth(1.8), // السائق
      3: const pw.FlexColumnWidth(2.1), // رقم المعدة
      4: const pw.FlexColumnWidth(1.9), // المعدة
      5: const pw.FlexColumnWidth(1.5), // الوحدات
      6: const pw.FlexColumnWidth(1.2), // الكمية
      7: const pw.FlexColumnWidth(3.8), // التفاصيل
      8: const pw.FlexColumnWidth(1.9), // رقم المادة
    };

    final tableRows = <pw.TableRow>[];

    tableRows.add(
      pw.TableRow(
        decoration: pw.BoxDecoration(color: headerBg),
        children: [
          for (int i = 0; i < headers.length; i++)
            cell(
              headers[i],
              oneLineFit: true,
              wrap: false,
              style: styleArabic(fontSize: 11, bold: true),
            ),
        ],
      ),
    );

    for (int i = 0; i < rows.length; i++) {
      final r = rows[i];
      final rowBg = i.isOdd ? altRowBg : PdfColors.white;

      final date = r.lineDate == null ? '' : fmtDate(r.lineDate!);
      final qty = fmtNum(r.qty);

      tableRows.add(
        pw.TableRow(
          decoration: pw.BoxDecoration(color: rowBg),
          children: [
            cell(r.notes ?? '', wrap: true),
            cell(date, ltr: true, oneLineFit: true, style: styleLatin(fontSize: 10, bold: true)),
            cell(r.driver ?? '', wrap: true),
            cell(r.equipmentNo ?? '', ltr: true, oneLineFit: true, style: styleLatin(fontSize: 10, bold: true)),
            cell(r.equipment ?? '', wrap: true),
            cell(r.unit, oneLineFit: true),
            cell(
              qty,
              ltr: true,
              oneLineFit: true,
              bg: qtyBg,
              style: styleLatin(fontSize: 11, bold: true),
            ),
            cell(r.itemName, wrap: true),
            cell(r.itemCode ?? '', ltr: true, oneLineFit: true, style: styleLatin(fontSize: 10, bold: true)),
          ],
        ),
      );
    }

    return pw.Table(
      border: border,
      columnWidths: colWidths,
      defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
      children: tableRows,
    );
  }
}
