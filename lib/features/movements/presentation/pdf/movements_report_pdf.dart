// lib/features/movements/presentation/pdf/movements_report_pdf.dart
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import 'package:taam_warehouse/core/widgets/format.dart';
import 'package:taam_warehouse/features/movements/data/movements_dao.dart';

class MovementsReportPdf {
  MovementsReportPdf._();

  static const String _baseFontAsset = 'assets/fonts/Cairo-Regular.ttf';
  static const String _boldFontAsset = 'assets/fonts/Cairo-Bold.ttf';
  static const String _logoAsset = 'assets/images/taam_logo.png';

  static Future<Uint8List> build({
    required String departmentName,
    required String movementType, // all | incoming | outgoing
    int? dateFromMs,
    int? dateToMs,
    String? search,
    required List<MovementRow> rows,
  }) async {
    final baseData = await rootBundle.load(_baseFontAsset);
    final boldData = await rootBundle.load(_boldFontAsset);
    final baseFont = pw.Font.ttf(baseData);
    final boldFont = pw.Font.ttf(boldData);

    final latinFont = pw.Font.helvetica();
    final latinBold = pw.Font.helveticaBold();

    final theme = pw.ThemeData.withFont(
      base: baseFont,
      bold: boldFont,
      italic: baseFont,
      boldItalic: boldFont,
    );

    final logoData = await rootBundle.load(_logoAsset);
    final logo = pw.MemoryImage(logoData.buffer.asUint8List());

    String typeLabel(String t) {
      switch (t) {
        case 'incoming':
          return 'وارد';
        case 'outgoing':
          return 'صادر';
        default:
          return 'صادر و وارد';
      }
    }

    String fmtDateMs(int? ms) {
      if (ms == null) return '-';
      final d = DateTime.fromMillisecondsSinceEpoch(ms);
      final mm = d.month.toString().padLeft(2, '0');
      final dd = d.day.toString().padLeft(2, '0');
      return '${d.year}/$mm/$dd';
    }

    final doc = pw.Document(theme: theme);

    pw.Widget cell(String text, {bool wrap = false}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        child: pw.Text(
          text,
          textAlign: pw.TextAlign.center,
          maxLines: wrap ? null : 1,
          overflow: wrap ? pw.TextOverflow.visible : pw.TextOverflow.clip,
          style: pw.TextStyle(fontSize: 9, fontFallback: [latinFont]),
        ),
      );
    }

    // ترتيب الحقول (منطقيًا):
    // # ثم نوع/رقم الوصل ثم المادة والكود ...
    // لكن Table يرسم الأعمدة LTR، لذلك نعكس الأعمدة عند الرسم
    // حتى يصبح أول عمود ظاهر في اليمين (RTL فعليًا).
    final columns = <_PdfColumn<MovementRow>>[
      _PdfColumn(
        header: '#',
        width: const pw.FixedColumnWidth(20),
        cell: (r, i) => cell('${i + 1}'),
      ),
      _PdfColumn(
        header: 'نوع/رقم الوصل',
        width: const pw.FixedColumnWidth(70),
        cell: (r, _) => cell(
          '${r.movementType == 'incoming' ? 'وارد' : 'صادر'} / ${(r.docNo ?? r.docId)}',
        ),
      ),
      _PdfColumn(
        header: 'المادة',
        width: const pw.FixedColumnWidth(120),
        cell: (r, _) => cell(r.itemName, wrap: true),
      ),
      _PdfColumn(
        header: 'الكود',
        width: const pw.FixedColumnWidth(70),
        cell: (r, _) => cell(r.itemCode ?? ''),
      ),
      _PdfColumn(
        header: 'الكمية',
        width: const pw.FixedColumnWidth(45),
        cell: (r, _) => cell(fmtNum(r.qty)),
      ),
      _PdfColumn(
        header: 'الوحدة',
        width: const pw.FixedColumnWidth(40),
        cell: (r, _) => cell(r.unit),
      ),
      _PdfColumn(
        header: 'المعدة',
        width: const pw.FixedColumnWidth(70),
        cell: (r, _) => cell(r.equipment ?? '', wrap: true),
      ),
      _PdfColumn(
        header: 'رقم المعدة',
        width: const pw.FixedColumnWidth(70),
        cell: (r, _) => cell(r.equipmentNo ?? ''),
      ),
      _PdfColumn(
        header: 'السائق',
        width: const pw.FixedColumnWidth(60),
        cell: (r, _) => cell(r.driver ?? '', wrap: true),
      ),
      _PdfColumn(
        header: 'العنوان',
        width: const pw.FixedColumnWidth(90),
        cell: (r, _) => cell(r.address ?? '', wrap: true),
      ),
      _PdfColumn(
        header: 'التاريخ',
        width: const pw.FixedColumnWidth(60),
        cell: (r, _) => cell(fmtDate(r.lineDate)),
      ),
      _PdfColumn(
        header: 'ملاحظات',
        width: const pw.FixedColumnWidth(100),
        cell: (r, _) => cell(r.notes ?? '', wrap: true),
      ),
    ];

    final rtlColumns = columns.reversed.toList(growable: false);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(18),
        build: (_) {
          return [
            pw.Directionality(
              textDirection: pw.TextDirection.rtl,
              child: pw.Column(
                children: [
                  pw.Container(
                    height: 72,
                    child: pw.Stack(
                      children: [
                        // اليسار: شعار TAAM (أكبر)
                        pw.Align(
                          alignment: pw.Alignment.centerLeft,
                          child: pw.Image(logo, width: 85, height: 85),
                        ),

                        // الوسط: العنوان (مركزي فعلياً)
                        pw.Align(
                          alignment: pw.Alignment.topCenter,
                          child: pw.Padding(
                            padding: const pw.EdgeInsets.only(top: 6),
                            child: pw.Text(
                              'تقرير الحركات',
                              textAlign: pw.TextAlign.center,
                              style: pw.TextStyle(
                                fontSize: 20,
                                fontWeight: pw.FontWeight.bold,
                                fontFallback: [latinBold],
                              ),
                            ),
                          ),
                        ),

                        // اليمين: معلومات التقرير + التاريخ
                        pw.Align(
                          alignment: pw.Alignment.topRight,
                          child: pw.Column(
                            crossAxisAlignment: pw.CrossAxisAlignment.end,
                            children: [
                              pw.Text(
                                'القسم: $departmentName',
                                style: pw.TextStyle(fontSize: 11, fontFallback: [latinFont]),
                              ),
                              pw.Text(
                                'النوع: ${typeLabel(movementType)}',
                                style: pw.TextStyle(fontSize: 11, fontFallback: [latinFont]),
                              ),

                              // المدة: تُعرض فقط إذا تم تحديد تاريخ/مدة
                              if (dateFromMs != null || dateToMs != null)
                                pw.Text(
                                  dateFromMs != null && dateToMs != null
                                      ? 'المدة: من ${fmtDateMs(dateFromMs)} إلى ${fmtDateMs(dateToMs)}'
                                      : (dateFromMs != null
                                          ? 'المدة: من ${fmtDateMs(dateFromMs)}'
                                          : 'المدة: إلى ${fmtDateMs(dateToMs)}'),
                                  style: pw.TextStyle(fontSize: 11, fontFallback: [latinFont]),
                                ),

                              if ((search ?? '').trim().isNotEmpty)
                                pw.Text(
                                  'بحث: ${search!.trim()}',
                                  style: pw.TextStyle(fontSize: 11, fontFallback: [latinFont]),
                                ),

                              // التاريخ (تاريخ الطباعة)
                              pw.Text(
                                'التاريخ: ${fmtDateMs(DateTime.now().millisecondsSinceEpoch)}',
                                style: pw.TextStyle(fontSize: 11, fontFallback: [latinFont]),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  pw.SizedBox(height: 10),
                  pw.Table(
                    border: pw.TableBorder.all(color: PdfColors.grey600, width: 0.5),
                    defaultVerticalAlignment: pw.TableCellVerticalAlignment.middle,
                    columnWidths: {
                      for (int i = 0; i < rtlColumns.length; i++) i: rtlColumns[i].width,
                    },
                    children: [
                      pw.TableRow(
                        decoration: const pw.BoxDecoration(color: PdfColors.grey300),
                        children: [
                          for (final c in rtlColumns)
                            pw.Padding(
                              padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                              child: pw.Text(
                                c.header,
                                textAlign: pw.TextAlign.center,
                                style: pw.TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: pw.FontWeight.bold,
                                  fontFallback: [latinBold],
                                ),
                              ),
                            ),
                        ],
                      ),
                      for (int i = 0; i < rows.length; i++)
                        pw.TableRow(
                          children: [
                            for (final c in rtlColumns) c.cell(rows[i], i),
                          ],
                        ),
                    ],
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
}

class _PdfColumn<T> {
  const _PdfColumn({
    required this.header,
    required this.width,
    required this.cell,
  });

  final String header;
  final pw.TableColumnWidth width;
  final pw.Widget Function(T row, int index) cell;
}
