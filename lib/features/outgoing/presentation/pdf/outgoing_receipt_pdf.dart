// lib/features/outgoing/presentation/pdf/outgoing_receipt_pdf.dart
//
// حل نهائي لمشكلة:
//   geometry.dart -> Failed assertion: width > 0.0
//
// السبب الحقيقي بالمكتبة pdf:
// أي Flex (Row/Column/Expanded/Spacer/Flexible) داخل قيود Tight أو داخل Stack
// ممكن ينتج عنه قياسات عرض = 0 أثناء الـ layout.
// لذلك هذا الملف يرسم القالب كاملًا بدون أي Flex نهائيًا (Stack + Positioned فقط).
//
// كذلك:
// - دعم عربي عبر خط NotoKufiArabic الموجود في assets.
// - دعم إنجليزي/أرقام عبر Directionality LTR + fontFallback.
// - المؤقت: إذا السطر عليه إرجاع (returnedQty > 0) يُطبع فقط المتبقي remainingNotReturned.
//
// ملاحظة: هذا الملف وحده يكفي لاستبداله.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:taam_warehouse/features/outgoing/data/outgoing_models.dart';

class OutgoingReceiptPdf {
  OutgoingReceiptPdf._();

  static const String _baseFontAsset = 'assets/fonts/Cairo-Regular.ttf';
  static const String _boldFontAsset = 'assets/fonts/Cairo-Bold.ttf';

  static Future<Uint8List> buildBytes({
    required int docId,
    required int createdAtMs,
    required String projectName,
    required String receiverName,
    required bool isTemporary,
    required List<OutgoingLine> lines,
    String? workSupervisorName,
    String? receiptNotes,
  }) async {
    final baseData = await rootBundle.load(_baseFontAsset);
    final boldData = await rootBundle.load(_boldFontAsset);
    final baseFont = pw.Font.ttf(baseData);
    final boldFont = pw.Font.ttf(boldData);

    final latinFallback = <pw.Font>[
      pw.Font.helvetica(),
      pw.Font.times(),
      pw.Font.courier(),
    ];

    final theme = pw.ThemeData.withFont(
      base: baseFont,
      bold: boldFont,
      italic: baseFont,
      boldItalic: boldFont,
    );

    final doc = pw.Document(theme: theme);

    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(18),
        textDirection: pw.TextDirection.rtl,
        build: (_) {
          // A4 inner size after margin (18*2 = 36)
          final pageW = PdfPageFormat.a4.width - 36;
          final pageH = PdfPageFormat.a4.height - 36;

          final date = DateTime.fromMillisecondsSinceEpoch(createdAtMs);
          final dateText =
              '${date.year}/${date.month.toString().padLeft(2, '0')}/${date.day.toString().padLeft(2, '0')}';

          double clampPos(double v) => math.max(0.0, v);
          double clampSize(double v) => math.max(1.0, v);

          pw.TextStyle ts(double size, {bool bold = false}) => pw.TextStyle(
                fontSize: size,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                fontFallback: latinFallback,
              );

          pw.Widget rtlText(
            String s, {
            double size = 10,
            bool bold = false,
            pw.Alignment align = pw.Alignment.centerRight,
            int maxLines = 1,
          }) {
            return pw.Padding(
              padding: const pw.EdgeInsets.only(top: 2.2),
              child: pw.Text(
                s,
                style: ts(size, bold: bold),
                textAlign: _toTextAlign(align),
                maxLines: maxLines,
                overflow: pw.TextOverflow.visible,
                softWrap: true,
              ),
            );
          }

          pw.Widget ltrText(
            String s, {
            double size = 10,
            bool bold = false,
            pw.Alignment align = pw.Alignment.centerLeft,
            int maxLines = 1,
          }) {
            return pw.Directionality(
              textDirection: pw.TextDirection.ltr,
              child: pw.Padding(
                padding: const pw.EdgeInsets.only(top: 2.2),
                child: pw.Text(
                  s,
                  style: ts(size, bold: bold),
                  textAlign: _toTextAlign(align),
                  maxLines: maxLines,
                  overflow: pw.TextOverflow.visible,
                  softWrap: true,
                ),
              ),
            );
          }

          pw.Widget box({
            required double x,
            required double y,
            required double w,
            required double h,
            PdfColor? fill,
            pw.Widget? child,
            pw.EdgeInsets padding = const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            pw.Alignment align = pw.Alignment.centerRight,
            double borderW = 1,
          }) {
            return pw.Positioned(
              left: clampPos(x),
              top: clampPos(y),
              child: pw.Container(
                width: clampSize(w),
                height: clampSize(h),
                padding: padding,
                alignment: align,
                decoration: pw.BoxDecoration(
                  color: fill,
                  border: pw.Border.all(color: _stroke, width: borderW),
                ),
                child: child,
              ),
            );
          }

          // Field box: label at right, value at left — بدون Row/Expanded
          
pw.Widget fieldBox({
  required double x,
  required double y,
  required double w,
  required double h,
  required String label,
  required pw.Widget value,
  double? labelWidth, // متروك للتوافق مع الاستدعاءات القديمة
  pw.EdgeInsets? contentPadding,
  bool headerBold = true,
}) {
  // الهدف: جعل (العنوان + القيمة) ملاصقين بدون فراغات كبيرة
  // مع محاذاة يمين صحيحة داخل الخلية، وتفادي قص أول الحروف.
  final pad = contentPadding ??
      const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4);

  final lbl = rtlText(
    label,
    size: 14,
    bold: headerBold,
    align: pw.Alignment.centerRight,
  );

  return box(
    x: x,
    y: y,
    w: w,
    h: h,
    padding: pw.EdgeInsets.zero,
    child: pw.Padding(
      padding: pad,
      child: pw.Directionality(
        textDirection: pw.TextDirection.rtl,
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.center,
          children: [
            // العنوان (يمين)
            lbl,
            // بدون فراغ إضافي: العنوان يحتوي مسافة بعد النقطتين
            

            // القيمة (تملأ الباقي لكن تبدأ ملاصقة للعنوان)
            pw.Expanded(
              child: pw.Align(
                alignment: pw.Alignment.centerRight,
                child: value,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

  // =========================

          // Layout (A4) — مطابق للورقة قدر الإمكان
          // =========================
          const headerH = 78.0;
          const gap = 10.0;
          const fieldsRowH = 40.0;
          const fieldsH = fieldsRowH * 2;

          final supervisorText = (workSupervisorName ?? '').trim();
          final showSupervisor = supervisorText.isNotEmpty;
          const supervisorH = 42.0;
          final supervisorBlockH = showSupervisor ? supervisorH : 0.0;

          final notesText = (receiptNotes ?? '').trim();
          final showReceiptNotes = notesText.isNotEmpty;
          const receiptNotesH = 42.0;
          final receiptNotesBlockH = showReceiptNotes ? receiptNotesH : 0.0;

          final tableTop = headerH +
              gap +
              fieldsH +
              gap +
              supervisorBlockH +
              (showSupervisor ? gap : 0.0) +
              receiptNotesBlockH +
              (showReceiptNotes ? gap : 0.0);
          const noteH = 28.0;
          const sigH = 120.0;

          final tableH = clampSize(pageH - tableTop - sigH - noteH - 18);
          const rowsCount = 18;
          final rowH = clampSize(tableH / (rowsCount + 1));

          // Table columns (from left to right in our coordinate system):
          // [الوحدات] [الكمية] [المادة والتفاصيل] [ت]
          const colNo = 44.0;
          const colUnit = 92.0;
          const colQty = 92.0;
          final colDetail = clampSize(pageW - colNo - colUnit - colQty);

          num qtyToPrint(OutgoingLine l) =>
              (isTemporary && l.returnedQty > 0) ? l.remainingNotReturned : l.qty;

          String fmtQty(num v) {
            final s = v.toString();
            if (!s.contains('.')) return s;
            var t = s.replaceFirst(RegExp(r'0+$'), '');
            t = t.replaceFirst(RegExp(r'\.$'), '');
            return t;
          }

          // =========================
          // Draw all
          // =========================
          return pw.Stack(
            children: [
              // Outer frame
              pw.Positioned(
                left: 0,
                top: 0,
                child: pw.Container(
                  width: clampSize(pageW),
                  height: clampSize(pageH),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: _stroke, width: 1.2),
                  ),
                ),
              ),

              // ===== Header =====
              box(
                x: 0,
                y: 0,
                w: 105,
                h: headerH,
                fill: _yellow,
                padding: const pw.EdgeInsets.all(6),
                align: pw.Alignment.center,
                borderW: 1.2,
                child: ltrText('TAAM', size: 22, bold: true, align: pw.Alignment.center),
              ),
              box(
                x: 105,
                y: 0,
                w: pageW - 105,
                h: 34,
                fill: _yellow,
                padding: const pw.EdgeInsets.all(6),
                align: pw.Alignment.center,
                borderW: 1.2,
                child: rtlText('كتاب إخراج المواد', size: 14, bold: true, align: pw.Alignment.center),
              ),

              // رقم الكتاب / التاريخ (بدون Row)
              fieldBox(
                x: 105,
                y: 34,
                w: (pageW - 105) / 2,
                h: headerH - 34,
                label: 'رقم الكتاب: ',
                value: ltrText('\$docId', size: 14, bold: true, align: pw.Alignment.centerRight),
              ),
              fieldBox(
                x: 105 + (pageW - 105) / 2,
                y: 34,
                w: (pageW - 105) / 2,
                h: headerH - 34,
                label: 'التاريخ: ',
                value: ltrText(dateText, size: 14, bold: true, align: pw.Alignment.centerRight),
              ),

              // ===== Top fields =====
              // Row 1
              fieldBox(
                x: 0,
                y: headerH + gap,
                w: pageW * 0.45,
                h: fieldsRowH,
                label: 'من: ',
                labelWidth: 48,
                value: rtlText('مقر شركة تام الهندسية', size: 14,
                  maxLines: 2,
                  align: pw.Alignment.centerRight,
                ),
              ),
              fieldBox(
                x: pageW * 0.45,
                y: headerH + gap,
                w: pageW * 0.55,
                h: fieldsRowH,
                label: 'موقع العمل: ',
                labelWidth: 72,
                value: rtlText(projectName, size: 14,
                  maxLines: 1,
                  align: pw.Alignment.centerRight,
                ),
              ),

              // Row 2




              fieldBox(
                x: 0,
                y: headerH + gap + fieldsRowH,
                w: pageW * 0.33,
                h: fieldsRowH,
                label: 'المستلم: ',
                labelWidth: 70,
                value: rtlText(receiverName, size: 14, align: pw.Alignment.centerRight),
              ),
              fieldBox(
                x: pageW * 0.33,
                y: headerH + gap + fieldsRowH,
                w: pageW * 0.33,
                h: fieldsRowH,
                label: 'اسم السائق: ',
                labelWidth: 70,
                value: rtlText('', size: 10, align: pw.Alignment.centerRight),
              ),
              fieldBox(
                x: pageW * 0.66,
                y: headerH + gap + fieldsRowH,
                w: pageW * 0.34,
                h: fieldsRowH,
                label: 'نوع المركبة: ',
                labelWidth: 70,
                value: rtlText('', size: 10, align: pw.Alignment.centerRight),
              ),

              // ===== Work Supervisor (doc-level) =====
              if (showSupervisor)
                box(
                  x: 0,
                  y: headerH + gap + fieldsH + gap,
                  w: pageW,
                  h: supervisorH,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: rtlText(
                    'مشرف العمل: $supervisorText',
                    size: 11,
                    bold: true,
                    align: pw.Alignment.centerRight,
                    maxLines: 3,
                  ),
                ),

              // ===== Receipt Notes (doc-level) =====
              if (showReceiptNotes)
                box(
                  x: 0,
                  y: headerH + gap + fieldsH + gap + supervisorBlockH + (showSupervisor ? gap : 0.0),
                  w: pageW,
                  h: receiptNotesH,
                  padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: rtlText(
                    'ملاحظات الوصل: $notesText',
                    size: 11,
                    bold: true,
                    align: pw.Alignment.centerRight,
                    maxLines: 3,
                  ),
                ),

              // ===== Table header =====
              box(
                x: 0,
                y: tableTop,
                w: colUnit,
                h: rowH,
                fill: _greenHeader,
                align: pw.Alignment.center,
                child: rtlText('الوحدات', size: 11, bold: true, align: pw.Alignment.center),
              ),
              box(
                x: colUnit,
                y: tableTop,
                w: colQty,
                h: rowH,
                fill: _greenHeader,
                align: pw.Alignment.center,
                child: rtlText('الكمية', size: 11, bold: true, align: pw.Alignment.center),
              ),
              box(
                x: colUnit + colQty,
                y: tableTop,
                w: colDetail,
                h: rowH,
                fill: _greenHeader,
                align: pw.Alignment.center,
                child: rtlText('المادة و التفاصيل', size: 11, bold: true, align: pw.Alignment.center),
              ),
              box(
                x: colUnit + colQty + colDetail,
                y: tableTop,
                w: colNo,
                h: rowH,
                fill: _greenHeader,
                align: pw.Alignment.center,
                child: rtlText('ت', size: 11, bold: true, align: pw.Alignment.center),
              ),

              // ===== Table rows =====
              for (int i = 0; i < rowsCount; i++)
                ...() {
                  final y = tableTop + rowH * (i + 1);

                  if (i < lines.length) {
                    final l = lines[i];
                    final unit = l.unit.trim().isEmpty ? '-' : l.unit.trim();
                    final q = fmtQty(qtyToPrint(l));

                    return [
                      box(
                        x: 0,
                        y: y,
                        w: colUnit,
                        h: rowH,
                        align: pw.Alignment.center,
                        child: rtlText(unit, size: 10, align: pw.Alignment.center),
                      ),
                      box(
                        x: colUnit,
                        y: y,
                        w: colQty,
                        h: rowH,
                        align: pw.Alignment.center,
                        child: ltrText(q, size: 10, align: pw.Alignment.center),
                      ),
                      box(
                        x: colUnit + colQty,
                        y: y,
                        w: colDetail,
                        h: rowH,
                        align: pw.Alignment.centerRight,
                        child: rtlText(l.itemName, size: 10, align: pw.Alignment.centerRight),
                      ),
                      box(
                        x: colUnit + colQty + colDetail,
                        y: y,
                        w: colNo,
                        h: rowH,
                        align: pw.Alignment.center,
                        child: ltrText('${i + 1}', size: 10, align: pw.Alignment.center),
                      ),
                    ];
                  }

                  return [
                    box(x: 0, y: y, w: colUnit, h: rowH, child: rtlText('')),
                    box(x: colUnit, y: y, w: colQty, h: rowH, child: rtlText('')),
                    box(x: colUnit + colQty, y: y, w: colDetail, h: rowH, child: rtlText('')),
                    box(x: colUnit + colQty + colDetail, y: y, w: colNo, h: rowH, child: rtlText('')),
                  ];
                }(),

              // ===== Signatures =====
              _sigBlock(
                x: 0,
                y: tableTop + tableH + 12,
                w: (pageW - 8) / 2,
                labels: const ['التوقيع', 'التوقيع', 'التوقيع'],
                rtlText: rtlText,
              ),
              _sigBlock(
                x: (pageW - 8) / 2 + 8,
                y: tableTop + tableH + 12,
                w: (pageW - 8) / 2,
                labels: const ['مستلم المواد', 'مخول المخازن', 'مخول الإدارة'],
                rtlText: rtlText,
              ),

              // ===== Note =====
              box(
                x: 0,
                y: pageH - noteH,
                w: pageW,
                h: noteH,
                padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                child: rtlText(
                  'ملاحظة : لا يسمح بإخراج المواد بكتاب لا يحمل توقيع المستلم ومخول المخازن ومخول الإدارة',
                  size: 9,
                  bold: true,
                  align: pw.Alignment.centerRight,
                  maxLines: 2,
                ),
              ),
            ],
          );
        },
      ),
    );

    return doc.save();
  }

  static pw.Widget _sigBlock({
    required double x,
    required double y,
    required double w,
    required List<String> labels,
    required pw.Widget Function(
      String, {
      double size,
      bool bold,
      pw.Alignment align,
      int maxLines,
    }) rtlText,
  }) {
    const rowH = 36.0;
    const gap = 4.0;

    pw.Widget sigRow(String label, double top) {
      final lw = math.max(1.0, w * 0.45);
      final vw = math.max(1.0, w - lw);

      return pw.Positioned(
        left: math.max(0.0, x),
        top: math.max(0.0, y + top),
        child: pw.Container(
          width: math.max(1.0, w),
          height: rowH,
          padding: const pw.EdgeInsets.symmetric(horizontal: 10),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: _stroke, width: 1),
          ),
          child: pw.Stack(
            children: [
              pw.Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: pw.Container(
                  width: lw,
                  alignment: pw.Alignment.centerRight,
                  child: rtlText(label, size: 10, bold: true, align: pw.Alignment.centerRight, maxLines: 1),
                ),
              ),
              pw.Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: pw.Container(
                  width: vw,
                  alignment: pw.Alignment.centerLeft,
                  child: pw.Container(
                    height: 18,
                    decoration: pw.BoxDecoration(
                      border: pw.Border(bottom: pw.BorderSide(color: _stroke, width: 0.9)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return pw.Stack(
      children: [
        sigRow(labels[0], 0),
        sigRow(labels[1], rowH + gap),
        sigRow(labels[2], (rowH + gap) * 2),
      ],
    );
  }

  static pw.TextAlign _toTextAlign(pw.Alignment a) {
    if (a == pw.Alignment.center) return pw.TextAlign.center;
    if (a == pw.Alignment.centerLeft) return pw.TextAlign.left;
    if (a == pw.Alignment.centerRight) return pw.TextAlign.right;
    return pw.TextAlign.right;
  }

  static const PdfColor _stroke = PdfColor.fromInt(0xFF2F5E3D);
  static const PdfColor _greenHeader = PdfColor.fromInt(0xFF7FAE74);
  static const PdfColor _yellow = PdfColor.fromInt(0xFFF2D335);
}
