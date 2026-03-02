// lib/features/movements/presentation/excel/movements_report_excel.dart
import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:taam_warehouse/features/movements/data/movements_dao.dart';

class MovementsReportExcel {
  const MovementsReportExcel._();

  /// شعار TAAM (PNG) مضمّن داخل الكود لضمان إدراجه داخل ملف Excel بدون تحميل أصول أثناء التشغيل.
  static const String _taamLogoPngBase64 = r'''
iVBORw0KGgoAAAANSUhEUgAAA+gAAAFXCAYAAAAxoGRtAAAACXBIWXMAABcSAAAXEgFnn9JSAAAG
y2lUWHRYTUw6Y29tLmFkb2JlLnhtcAAAAAAAPD94cGFja2V0IGJlZ2luPSLvu78iIGlkPSJXNU0w
TXBDZWhpSHpyZVN6TlRjemtjOWQiPz4gPHg6eG1wbWV0YSB4bWxuczp4PSJhZG9iZTpuczptZXRh
LyIgeDp4bXB0az0iQWRvYmUgWE1QIENvcmUgNS42LWMxNDggNzkuMTY0MDM2LCAyMDE5LzA4LzEz
LTAxOjA2OjU3ICAgICAgICAiPiA8cmRmOlJERiB4bWxuczpyZGY9Imh0dHA6Ly93d3cudzMub3Jn
LzE5OTkvMDIvMjItcmRmLXN5bnRheC1ucyMiPiA8cmRmOkRlc2NyaXB0aW9uIHJkZjphYm91dD0i
IiB4bWxuczp4bXA9Imh0dHA6Ly9ucy5hZG9iZS5jb20veGFwLzEuMC8iIHhtbG5zOnhtcE1NPSJo
dHRwOi8vbnMuYWRvYmUuY29tL3hhcC8xLjAvbW0vIiB4bWxuczpzdEV2dD0iaHR0cDovL25zLmFk
b2JlLmNvbS94YXAvMS4wL3NUeXBlL1Jlc291cmNlRXZlbnQjIiB4bWxuczpwaG90b3Nob3A9Imh0
dHA6Ly9ucy5hZG9iZS5jb20vcGhvdG9zaG9wLzEuMC8iIHhtbG5zOmRjPSJodHRwOi8vcHVybC5v
cmcvZGMvZWxlbWVudHMvMS4xLyIgeG1wOkNyZWF0b3JUb29sPSJBZG9iZSBQaG90b3Nob3AgMjEu
MCAoV2luZG93cykiIHhtcDpDcmVhdGVEYXRlPSIyMDIzLTA2LTA2VDEzOjQ2OjI4KzAzOjAwIiB4
bXA6TWV0YWRhdGFEYXRlPSIyMDIzLTA2LTA2VDEzOjQ2OjI4KzAzOjAwIiB4bXA6TW9kaWZ5RGF0
ZT0iMjAyMy0wNi0wNlQxMzo0NjoyOCswMzowMCIgeG1wTU06SW5zdGFuY2VJRD0ieG1wLmlpZDo2
MWQzNGVkZi04ZDU4LTBhNGItYWI1NS0xMzk2OWVhNmRhMDAiIHhtcE1NOkRvY3VtZW50SUQ9ImFk
b2JlOmRvY2lkOnBob3Rvc2hvcDphMzgzYTAxMS04NDNlLWJkNGYtYTE4YS00ZDg4YzdkZWI5Mjgi
IHhtcE1NOk9yaWdpbmFsRG9jdW1lbnRJRD0ieG1wLmRpZDowNDAwNjAyNS0yZWM1LTVjNDYtOTMw
MS1mNjc1MzIzMmVmZTMiIHBob3Rvc2hvcDpDb2xvck1vZGU9IjMiIHBob3Rvc2hvcDpJQ0NQcm9m
aWxlPSJzUkdCIElFQzYxOTY2LTIuMSIgZGM6Zm9ybWF0PSJpbWFnZS9wbmciPiA8eG1wTU06SGlz
dG9yeT4gPHJkZjpTZXE+IDxyZGY6bGkgc3RFdnQ6YWN0aW9uPSJjcmVhdGVkIiBzdEV2dDppbnN0
YW5jZUlEPSJ4bXAuaWlkOjA0MDA2MDI1LTJlYzUtNWM0Ni05MzAxLWY2NzUzMjMyZWZlMyIgc3RF
dnQ6d2hlbj0iMjAyMy0wNi0wNlQxMzo0NjoyOCswMzowMCIgc3RFdnQ6c29mdHdhcmVBZ2VudD0i
QWRvYmUgUGhvdG9zaG9wIDIxLjAgKFdpbmRvd3MpIi8+IDxyZGY6bGkgc3RFdnQ6YWN0aW9uPSJz
YXZlZCIgc3RFdnQ6aW5zdGFuY2VJRD0ieG1wLmlpZDo2MWQzNGVkZi04ZDU4LTBhNGItYWI1NS0x
Mzk2OWVhNmRhMDAiIHN0RXZ0OndoZW49IjIwMjMtMDYtMDZUMTM6NDY6MjgrMDM6MDAiIHN0RXZ0
OnNvZnR3YXJlQWdlbnQ9IkFkb2JlIFBob3Rvc2hvcCAyMS4wIChXaW5kb3dzKSIgc3RFdnQ6Y2hh
bmdlZD0iLyIvPiA8L3JkZjpTZXE+IDwveG1wTU06SGlzdG9yeT4gPHBob3Rvc2hvcDpUZXh0TGF5
ZXJzPiA8cmRmOkJhZz4gPHJkZjpsaSBwaG90b3Nob3A6TGF5ZXJOYW1lPSJFTkdJTkVFUklORyBD
Ty4iIHBob3Rvc2hvcDpMYXllclRleHQ9IkVOR0lORUVSSU5HIENPLiIvPiA8cmRmOmxpIHBob3Rv
c2hvcDpMYXllck5hbWU9IlRBQU0iIHBob3Rvc2hvcDpMYXllclRleHQ9IlRBQU0iLz4gPC9yZGY6
QmFnPiA8L3Bob3Rvc2hvcDpUZXh0TGF5ZXJzPiA8L3JkZjpEZXNjcmlwdGlvbj4gPC9yZGY6UkRG
PiA8L3g6eG1wbWV0YT4gPD94cGFja2V0IGVuZD0iciI/Phc8wP8AAEMgSURBVHic7d17kFzlmef5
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
''';

  /// يستخدمه النظام هكذا: StockReportExcel.build(...)
  /// يرجع Bytes لملف XLSX صالح 100% بدون Excel Repair.
  static List<int> build({
    required String departmentName,
    required String movementType, // all | incoming | outgoing
    int? dateFromMs,
    int? dateToMs,
    String? search,
    required List<MovementRow> rows,
  }) {
    return const MovementsReportExcel._()._build(
      departmentName: departmentName,
      rows: rows,
    );
  }

  String _fmtDate(int? ms) {
    if (ms == null) return '';
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return '$dd/$mm/${d.year}';
  }

  String _sanitize(String s) {
    if (s.isEmpty) return s;
    final out = StringBuffer();
    for (final code in s.runes) {
      // مسموح: tab / lf / cr
      if (code == 0x09 || code == 0x0A || code == 0x0D) {
        out.writeCharCode(code);
        continue;
      }
      // امنع محارف التحكم
      if (code < 0x20) continue;

      // امنع surrogate غير صالح
      if (code >= 0xD800 && code <= 0xDFFF) continue;

      // امنع محارف خاصة غير صالحة
      if (code == 0xFFFE || code == 0xFFFF) continue;

      out.writeCharCode(code);
    }
    return out.toString();
  }

  String _xmlEscape(String s) {
    final t = _sanitize(s);
    return t
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  String _colName(int col1Based) {
    var n = col1Based;
    final buf = StringBuffer();
    while (n > 0) {
      n--;
      buf.writeCharCode(65 + (n % 26));
      n ~/= 26;
    }
    return buf.toString().split('').reversed.join();
  }

  String _inlineCell({
    required String ref,
    required int style,
    required String text,
  }) {
    final v = _xmlEscape(text);
    return '<c r="$ref" t="inlineStr" s="$style">'
        '<is><t xml:space="preserve">$v</t></is>'
        '</c>';
  }

  String _numCell({
    required String ref,
    required int style,
    required num value,
  }) {
    // نكتب رقم خام (Excel يتعامل معه كرقم)
    final s = value.toString();
    return '<c r="$ref" s="$style"><v>$s</v></c>';
  }

  List<int> _logoBytes() {
    final cleaned = _taamLogoPngBase64.replaceAll(RegExp(r'\s+'), '');
    if (cleaned.isEmpty) return <int>[];
    return base64.decode(cleaned);
  }

  List<int> _build({
    required String departmentName,
    required List<MovementRow> rows,
  }) {
    // =========================
    // تصميم مطابق للصورة
    // =========================
    // RTL على مستوى الشيت: rightToLeft="1"
    // RTL على مستوى الشيت: rightToLeft="1"
    // نفس التصميم القديم (عنوان مدموج + شعار + هيدر + تلوين تبادلي + عمود كمية أخضر)
    // ✅ فقط فصلنا الحقول التي كانت مدموجة داخل "التفاصيل".
    // الأعمدة (A..K):
    // A نوع/رقم الوصل | B المادة | C كود المادة | D العنوان | E الكمية | F الوحدات | G المعدة | H رقم المعدة | I السائق | J التاريخ | K ملاحظات
    // الصف 1: Logo في K1 + عنوان مدموج A1:J1
    // الصف 2: هيدر أصفر
    // صفوف البيانات: تلوين تبادلي + عمود الكمية أخضر
    // =========================

    final safeDept = _sanitize(departmentName);
    final title = 'تقرير الحركات - $departmentName';

    final maxRow = (rows.isEmpty) ? 2 : (rows.length + 2);
    final dimension = 'A1:K$maxRow';

    final colsXml = StringBuffer()
      ..writeln('<cols>')
      ..writeln('<col min="1" max="1" width="18" customWidth="1"/>') // A نوع/رقم الوصل
      ..writeln('<col min="2" max="2" width="30" customWidth="1"/>') // B المادة
      ..writeln('<col min="3" max="3" width="16" customWidth="1"/>') // C كود المادة
      ..writeln('<col min="4" max="4" width="26" customWidth="1"/>') // D العنوان
      ..writeln('<col min="5" max="5" width="12" customWidth="1"/>') // E الكمية
      ..writeln('<col min="6" max="6" width="12" customWidth="1"/>') // F الوحدات
      ..writeln('<col min="7" max="7" width="20" customWidth="1"/>') // G المعدة
      ..writeln('<col min="8" max="8" width="14" customWidth="1"/>') // H رقم المعدة
      ..writeln('<col min="9" max="9" width="18" customWidth="1"/>') // I السائق
      ..writeln('<col min="10" max="10" width="14" customWidth="1"/>') // J التاريخ
      ..writeln('<col min="11" max="11" width="26" customWidth="1"/>') // K ملاحظات (ونفسها للّوغو بالصف الأول)
      ..writeln('</cols>');

    // Styles indexes (cellXfs)
    // 0: default
    // 1: title
    // 2: logo cell (نفس ستايل TAAM سابقاً)
    // 3: header
    // 4: normal row
    // 5: alt row
    // 6: qty

    String rowXml(int r, List<String> cells, {int? height}) {
      if (height != null) {
        return '<row r="$r" ht="$height" customHeight="1">${cells.join()}</row>';
      }
      return '<row r="$r">${cells.join()}</row>';
    }

    final sheetData = StringBuffer();

    // Row 1 (Title + Logo)
    final row1Cells = <String>[];
    // A1..J1 title merged
    row1Cells.add(_inlineCell(ref: 'A1', style: 1, text: title));
    for (int c = 2; c <= 10; c++) {
      row1Cells.add(_inlineCell(ref: '${_colName(c)}1', style: 1, text: ''));
    }
    // K1: نتركها فارغة (اللّوغو يُدرج كصورة فوقها)
    row1Cells.add(_inlineCell(ref: 'K1', style: 2, text: ''));
    // 🔹 نرفع ارتفاع الصف الأول حتى اللوقو يطلع مرتب وما يتشوه.
    sheetData.writeln(rowXml(1, row1Cells, height: 40));

    // Row 2 (Header)
    const headers = <String>[
      'نوع/رقم الوصل',
      'المادة',
      'كود المادة',
      'العنوان',
      'الكمية',
      'الوحدات',
      'المعدة',
      'رقم المعدة',
      'السائق',
      'التاريخ',
      'ملاحظات',
    ];
    final row2Cells = <String>[];
    for (int i = 0; i < headers.length; i++) {
      final ref = '${_colName(i + 1)}2';
      row2Cells.add(_inlineCell(ref: ref, style: 3, text: headers[i]));
    }
    sheetData.writeln(rowXml(2, row2Cells, height: 22));

    // Data rows (Row 3..)
    for (int i = 0; i < rows.length; i++) {
      final rr = i + 3;
      final isAlt = i.isOdd;
      final rowStyle = isAlt ? 5 : 4;

      final row = rows[i];

      final receipt = (row.docNo ?? row.docId).toString();
      final type = row.movementType == 'incoming' ? 'وارد' : 'صادر';
      final addr = (row.address ?? '').trim();
      final c1Receipt = '$type / $receipt';
      final c2ItemName = row.itemName;
      final c3ItemCode = row.itemCode ?? '';
      final c4Address = addr;
      final c5Qty = row.qty;
      final c6Unit = row.unit;
      final c7Equip = row.equipment ?? '';
      final c8EquipNo = row.equipmentNo ?? '';
      final c9Driver = row.driver ?? '';
      final c10Date = _fmtDate(row.lineDate);
      final c11Notes = row.notes ?? '';

      final cells = <String>[
        _inlineCell(ref: 'A$rr', style: rowStyle, text: c1Receipt),
        _inlineCell(ref: 'B$rr', style: rowStyle, text: c2ItemName),
        _inlineCell(ref: 'C$rr', style: rowStyle, text: c3ItemCode),
        _inlineCell(ref: 'D$rr', style: rowStyle, text: c4Address),
        _numCell(ref: 'E$rr', style: 6, value: c5Qty),
        _inlineCell(ref: 'F$rr', style: rowStyle, text: c6Unit),
        _inlineCell(ref: 'G$rr', style: rowStyle, text: c7Equip),
        _inlineCell(ref: 'H$rr', style: rowStyle, text: c8EquipNo),
        _inlineCell(ref: 'I$rr', style: rowStyle, text: c9Driver),
        _inlineCell(ref: 'J$rr', style: rowStyle, text: c10Date),
        _inlineCell(ref: 'K$rr', style: rowStyle, text: c11Notes),
      ];

      sheetData.writeln(rowXml(rr, cells));
    }

    // إدراج drawing (للّوغو)
    final sheetXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
 xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <dimension ref="$dimension"/>
  <sheetViews>
    <sheetView workbookViewId="0" rightToLeft="1"/>
  </sheetViews>
  <sheetFormatPr defaultRowHeight="18"/>
  ${colsXml.toString()}
  <sheetData>
${sheetData.toString()}
  </sheetData>
  <mergeCells count="1">
    <mergeCell ref="A1:J1"/>
  </mergeCells>
  <drawing r:id="rId1"/>
</worksheet>
''';

    // =========================
    // drawing1.xml (إدراج صورة اللّوغو في I1)
    // =========================
    // مؤشرات الأعمدة/الصفوف في drawings: صفرية (A=0, Row1=0)
    // K = 10, Row1 = 0
    const logoCol = 10;
    const logoRow = 0;

    // حجم داخل خلية I1 (بالـ EMU)
    // 1 px = 9525 EMU
    // شعار TAAM (1000x343) => نسبة تقريباً 2.915
    // نخلي النسبة صحيحة حتى ما ينشوه داخل الاكسل.
    const logoHeightPx = 34;
    const logoWidthPx = 100;
    const logoColOffPx = 6;
    const logoRowOffPx = 8;
    const cx = logoWidthPx * 9525;
    const cy = logoHeightPx * 9525;

    final drawingXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing"
 xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
 xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <xdr:oneCellAnchor>
    <xdr:from>
      <xdr:col>$logoCol</xdr:col>
      <xdr:colOff>${logoColOffPx * 9525}</xdr:colOff>
      <xdr:row>$logoRow</xdr:row>
      <xdr:rowOff>${logoRowOffPx * 9525}</xdr:rowOff>
    </xdr:from>
    <xdr:ext cx="$cx" cy="$cy"/>
    <xdr:pic>
      <xdr:nvPicPr>
        <xdr:cNvPr id="1" name="taam_logo.png"/>
        <xdr:cNvPicPr/>
      </xdr:nvPicPr>
      <xdr:blipFill>
        <a:blip r:embed="rId1"/>
        <a:stretch><a:fillRect/></a:stretch>
      </xdr:blipFill>
      <xdr:spPr>
        <a:xfrm>
          <a:off x="0" y="0"/>
          <a:ext cx="$cx" cy="$cy"/>
        </a:xfrm>
        <a:prstGeom prst="rect"><a:avLst/></a:prstGeom>
      </xdr:spPr>
    </xdr:pic>
    <xdr:clientData/>
  </xdr:oneCellAnchor>
</xdr:wsDr>
''';

    const sheetRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing" Target="../drawings/drawing1.xml"/>
</Relationships>
''';

    const drawingRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/image1.png"/>
</Relationships>
''';

    // =========================
    // styles.xml (ألوان/حدود) - ثابت
    // =========================
    const stylesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
  <numFmts count="1">
    <numFmt numFmtId="164" formatCode="0.##"/>
  </numFmts>
  <fonts count="5">
    <font><sz val="11"/><color rgb="FF000000"/><name val="Calibri"/></font>
    <font><b/><sz val="14"/><color rgb="FF000000"/><name val="Calibri"/></font>
    <font><b/><sz val="16"/><color rgb="FFFF0000"/><name val="Calibri"/></font>
    <font><b/><sz val="12"/><color rgb="FF000000"/><name val="Calibri"/></font>
    <font><b/><sz val="11"/><color rgb="FF000000"/><name val="Calibri"/></font>
  </fonts>
  <fills count="6">
    <fill><patternFill patternType="none"/></fill>
    <fill><patternFill patternType="gray125"/></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFFFFFFF"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFFFE699"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFF2F2F2"/><bgColor indexed="64"/></patternFill></fill>
    <fill><patternFill patternType="solid"><fgColor rgb="FFC6EFCE"/><bgColor indexed="64"/></patternFill></fill>
  </fills>
  <borders count="2">
    <border><left/><right/><top/><bottom/><diagonal/></border>
    <border>
      <left style="thin"><color rgb="FF000000"/></left>
      <right style="thin"><color rgb="FF000000"/></right>
      <top style="thin"><color rgb="FF000000"/></top>
      <bottom style="thin"><color rgb="FF000000"/></bottom>
      <diagonal/>
    </border>
  </borders>
  <cellStyleXfs count="1">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0"/>
  </cellStyleXfs>
  <cellXfs count="7">
    <xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>
    <xf numFmtId="0" fontId="1" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">
      <alignment horizontal="center" vertical="center" wrapText="1"/>
    </xf>
    <xf numFmtId="0" fontId="2" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">
      <alignment horizontal="left" vertical="center" wrapText="1"/>
    </xf>
    <xf numFmtId="0" fontId="3" fillId="3" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">
      <alignment horizontal="center" vertical="center" wrapText="1"/>
    </xf>
    <xf numFmtId="0" fontId="0" fillId="2" borderId="1" xfId="0" applyFill="1" applyBorder="1" applyAlignment="1">
      <alignment horizontal="center" vertical="center" wrapText="1"/>
    </xf>
    <xf numFmtId="0" fontId="0" fillId="4" borderId="1" xfId="0" applyFill="1" applyBorder="1" applyAlignment="1">
      <alignment horizontal="center" vertical="center" wrapText="1"/>
    </xf>
    <xf numFmtId="164" fontId="4" fillId="5" borderId="1" xfId="0" applyNumberFormat="1" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1">
      <alignment horizontal="center" vertical="center" wrapText="1"/>
    </xf>
  </cellXfs>
  <cellStyles count="1">
    <cellStyle name="Normal" xfId="0" builtinId="0"/>
  </cellStyles>
  <dxfs count="0"/>
  <tableStyles count="0" defaultTableStyle="TableStyleMedium9" defaultPivotStyle="PivotStyleLight16"/>
</styleSheet>
''';

    // =========================
    // أجزاء الـ XLSX الأساسية
    // =========================
    const contentTypesXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Default Extension="png" ContentType="image/png"/>
  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
  <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
  <Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>
  <Override PartName="/xl/drawings/drawing1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>
  <Override PartName="/docProps/core.xml" ContentType="application/vnd.openxmlformats-package.core-properties+xml"/>
  <Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>
</Types>
''';

    const relsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/package/2006/relationships/metadata/core-properties" Target="docProps/core.xml"/>
  <Relationship Id="rId3" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>
</Relationships>
''';

    const workbookXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"
 xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets>
    <sheet name="المخزن" sheetId="1" r:id="rId1"/>
  </sheets>
</workbook>
''';

    const workbookRelsXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
  <Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>
</Relationships>
''';

    final nowUtc = DateTime.now().toUtc();
    final iso = nowUtc.toIso8601String().split('.').first + 'Z';

    final coreXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<cp:coreProperties xmlns:cp="http://schemas.openxmlformats.org/package/2006/metadata/core-properties"
 xmlns:dc="http://purl.org/dc/elements/1.1/"
 xmlns:dcterms="http://purl.org/dc/terms/"
 xmlns:dcmitype="http://purl.org/dc/dcmitype/"
 xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance">
  <dc:title>Stock Report</dc:title>
  <dc:creator>TAAM</dc:creator>
  <cp:lastModifiedBy>TAAM</cp:lastModifiedBy>
  <dcterms:created xsi:type="dcterms:W3CDTF">$iso</dcterms:created>
  <dcterms:modified xsi:type="dcterms:W3CDTF">$iso</dcterms:modified>
</cp:coreProperties>
''';

    const appXml = '''<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties"
 xmlns:vt="http://schemas.openxmlformats.org/officeDocument/2006/docPropsVTypes">
  <Application>TAAM Warehouse</Application>
</Properties>
''';

    // =========================
    // Zip build
    // =========================
    final archive = Archive();

    void addText(String path, String xml) {
      final bytes = utf8.encode(xml);
      final f = ArchiveFile(path, bytes.length, bytes)..compress = true;
      archive.addFile(f);
    }

    void addBinary(String path, List<int> bytes) {
      final f = ArchiveFile(path, bytes.length, bytes)..compress = true;
      archive.addFile(f);
    }

    addText('[Content_Types].xml', contentTypesXml);
    addText('_rels/.rels', relsXml);
    addText('docProps/core.xml', coreXml);
    addText('docProps/app.xml', appXml);
    addText('xl/workbook.xml', workbookXml);
    addText('xl/_rels/workbook.xml.rels', workbookRelsXml);
    addText('xl/styles.xml', stylesXml);
    addText('xl/worksheets/sheet1.xml', sheetXml);

    // Sheet relationships + Drawing parts + Image
    addText('xl/worksheets/_rels/sheet1.xml.rels', sheetRelsXml);
    addText('xl/drawings/drawing1.xml', drawingXml);
    addText('xl/drawings/_rels/drawing1.xml.rels', drawingRelsXml);

    final logoBytes = _logoBytes();
    if (logoBytes.isNotEmpty) {
      addBinary('xl/media/image1.png', logoBytes);
    }

    final zipped = ZipEncoder().encode(archive);
    if (zipped == null || zipped.isEmpty) {
      throw Exception('فشل إنشاء ملف XLSX (ZipEncoder أعاد قيمة فارغة).');
    }
    return zipped;
  }
}
