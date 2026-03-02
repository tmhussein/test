// lib/core/widgets/excel_table.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import 'package:taam_warehouse/core/l10n/app_localizations.dart';
import 'package:taam_warehouse/core/data/settings_dao.dart';

class ExcelColumn {
  const ExcelColumn({
    this.id,
    required this.title,
    required this.initialWidth,
    this.compactInitialWidth,
    // نتركه صغير حتى يقدر المستخدم يصغّر الأعمدة بحرية مثل Excel.
    // محتوى الخلايا محمي بـ ClipRect + FittedBox(scaleDown) لذلك ما يصير Overflow.
    this.minWidth = 30,
    this.maxWidth = 640,
    this.alignment = Alignment.centerRight,
    this.isNumeric = false,
    this.isFixed = false,
  });

  /// معرّف ثابت للعمود لاستخدامه في حفظ/استرجاع عرض العمود.
  /// إذا لم يُحدد، سيتم استخدام عنوان العمود مع الفهرس.
  final String? id;

  final String title;
  final double initialWidth;
  /// عرض افتراضي عند الشاشات/النوافذ الضيقة.
  /// إذا لم يُحدد، يُستخدم [initialWidth] مع تصغير تلقائي.
  final double? compactInitialWidth;
  final double minWidth;
  final double maxWidth;
  final Alignment alignment;

  /// أعمدة أرقام (مثل الكمية/المتبقي) تُعرض بخط أصغر.
  final bool isNumeric;

  /// أعمدة ثابتة (مثل التاريخ/الحالة) نفضّل تصغيرها عند ضيق الشاشة.
  final bool isFixed;
}

class ExcelRow {
  const ExcelRow({required this.cells});
  final List<Widget> cells;
}

class ExcelTable extends StatefulWidget {
  const ExcelTable({
    super.key,
    required this.columns,
    required this.rows,
    this.onRowTap,
    this.storageKey,
    this.rowHeight = 44,
    this.headerHeight = 46,
    this.minTableWidth,
    this.emptyText,
    this.compactBreakpoint = 1100,
    this.fitToWidth = false,
  });

  /// مفتاح تخزين ثابت لحفظ أحجام الأعمدة واسترجاعها.
  /// إذا كان null فلن يتم الحفظ.
  final String? storageKey;

  final List<ExcelColumn> columns;
  final List<ExcelRow> rows;

  /// يُستدعى عند الضغط على أي صف. يُمرّر فهرس الصف (0-based).
  /// مفيد لفتح تفاصيل الوصل/العملية عند الضغط.
  final FutureOr<void> Function(int rowIndex)? onRowTap;
  final double rowHeight;
  final double headerHeight;
  final double? minTableWidth;
  final String? emptyText;

  /// إذا كان عرض المساحة المتاحة أقل من هذا الرقم، نفعل وضع "المضغوط".
  final double compactBreakpoint;

  /// إذا true: يتم ضغط الجدول تلقائيًا ليتناسب مع عرض الحاوية (تقليل/إلغاء السكرول الأفقي).
  final bool fitToWidth;

  @override
  State<ExcelTable> createState() => _ExcelTableState();
}

class _ExcelTableState extends State<ExcelTable> {
  static const int _maxPersistBytes = 8192;
  static final Map<String, String> _rawCache = <String, String>{};

  late final List<double> _w;
  final ScrollController _h = ScrollController();
  final ScrollController _v = ScrollController();

  bool _rebuiltForScrollAttach = false;

  Timer? _saveDebounce;
  bool _dirty = false;
  String? _lastSavedPayload;

  String? get _settingsKey {
    final k = widget.storageKey;
    if (k == null || k.trim().isEmpty) return null;
    return 'excel_table.${k.trim()}.widths';
  }

  String _colId(int index) {
    final c = widget.columns[index];
    // IMPORTANT:
    // لا نستخدم العنوان title كهوية لأن العنوان قد يتغيّر مع تبديل اللغة.
    // إذا لم يُحدد id، نستخدم معرفًا ثابتًا مبنيًا على index.
    final base = (c.id != null && c.id!.trim().isNotEmpty) ? c.id!.trim() : 'col$index';
    return '$base#$index';
  }

  void _applyPersistedMap(Map decoded) {
    bool changed = false;
    for (int i = 0; i < widget.columns.length; i++) {
      final id = _colId(i);
      final v = decoded[id];
      if (v is num) {
        final c = widget.columns[i];
        final next = v.toDouble().clamp(c.minWidth, c.maxWidth);
        if (_w[i] != next) {
          _w[i] = next;
          changed = true;
        }
      }
    }
    if (changed && mounted) setState(() {});
  }

  Future<void> _loadPersistedWidths() async {
    final key = _settingsKey;
    if (key == null) return;

    try {
      // 1) Cache-first: لتجنب قراءة DB المتكررة بين الشاشات.
      final cached = _rawCache[key];
      if (cached != null && cached.trim().isNotEmpty) {
        final decoded = jsonDecode(cached);
        if (decoded is Map) _applyPersistedMap(decoded);
      }

      // 2) Refresh from DB.
      final raw = await SettingsDao().getString(key);
      if (raw == null || raw.trim().isEmpty) return;
      _rawCache[key] = raw;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      _applyPersistedMap(decoded);
    } catch (_) {
      // نتجاهل أي خطأ في الاسترجاع حتى لا يؤثر على التشغيل.
    }
  }

  Future<void> _savePersistedWidths() async {
    final key = _settingsKey;
    if (key == null) return;

    try {
      final map = <String, double>{};
      for (int i = 0; i < widget.columns.length; i++) {
        map[_colId(i)] = _w[i];
      }
      final payload = jsonEncode(map);

      // منع تضخم settings ببيانات كبيرة.
      if (payload.length > _maxPersistBytes) {
        _dirty = false;
        return;
      }

      // لا نكتب نفس البيانات مرتين.
      if (_lastSavedPayload == payload) {
        _dirty = false;
        return;
      }

      await SettingsDao().setString(key, payload);
      _rawCache[key] = payload;
      _lastSavedPayload = payload;

      _dirty = false;
    } catch (_) {
      // نتجاهل خطأ الحفظ (مثلاً إن لم تكن DB جاهزة) بدون كسر UI.
    }
  }

  void _scheduleSave() {
    if (_settingsKey == null) return;
    _dirty = true;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 250), () {
      _savePersistedWidths();
    });
  }


  @override
  void initState() {
    super.initState();
    _w = widget.columns.map((c) => c.initialWidth).toList();

    // استرجاع أحجام الأعمدة المحفوظة (إن وُجدت).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadPersistedWidths();
    });

    // يحتاج الـ Scrollbar إلى ScrollPosition قبل ما يشتغل الـ thumb.
    // أول إطار عادةً يكون hasClients=false، فنعيد بناء الودجت مرة واحدة بعد
    // Attach حتى يشتغل السكرول السفلي بدون Assertions.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_rebuiltForScrollAttach) return;
      setState(() => _rebuiltForScrollAttach = true);
    });
  }

  @override
  void dispose() {
    _saveDebounce?.cancel();
    if (_dirty) {
      // حفظ آخر تغيير حتى لو غادر المستخدم الشاشة بسرعة.
      _savePersistedWidths();
    }
    _h.dispose();
    _v.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant ExcelTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.columns.length != widget.columns.length) {
      _w
        ..clear()
        ..addAll(widget.columns.map((c) => c.initialWidth));

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _loadPersistedWidths();
      });
    }
  }

  void _resize(int index, double delta) {
    final col = widget.columns[index];
    final next = (_w[index] + delta).clamp(col.minWidth, col.maxWidth);
    setState(() => _w[index] = next);
    _scheduleSave();
  }

  List<double> _effectiveWidths(double maxW) {
    // وضع مضغوط للنوافذ الصغيرة.
    final compact = maxW > 0 && maxW < widget.compactBreakpoint;

    // نبدأ من العرض الذي اختاره المستخدم عبر السحب (أو الافتراضي).
    final base = <double>[];
    for (int i = 0; i < widget.columns.length; i++) {
      final c = widget.columns[i];
      final v = _w[i];
      if (!compact) {
        base.add(v);
      } else {
        // في الوضع المضغوط نفضّل عرض compactInitialWidth إن وجد.
        final pref = c.compactInitialWidth ?? (v * 0.85);
        base.add(pref.clamp(c.minWidth, c.maxWidth));
      }
    }

    // إذا الجدول أعرض من المتاح: نقلّص الأعمدة القابلة للتصغير تدريجياً.
    final total = base.fold<double>(0, (p, e) => p + e);
    if (maxW <= 0 || total <= maxW) return base;

    final out = List<double>.from(base);

    // أولاً: قلّص الأعمدة الثابتة والأرقام لأنها عادة لا تحتاج عرض كبير.
    final preferredOrder = <int>[];
    for (int i = 0; i < widget.columns.length; i++) {
      final c = widget.columns[i];
      if (c.isFixed || c.isNumeric) preferredOrder.add(i);
    }
    for (int i = 0; i < widget.columns.length; i++) {
      if (!preferredOrder.contains(i)) preferredOrder.add(i);
    }

    double current = total;
    for (final idx in preferredOrder) {
      if (current <= maxW) break;
      final c = widget.columns[idx];
      final can = out[idx] - c.minWidth;
      if (can <= 0) continue;
      final need = current - maxW;
      final dec = need < can ? need : can;
      out[idx] = out[idx] - dec;
      current -= dec;
    }

    return out;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    if (widget.rows.isEmpty) {
      return Center(
        child: Text(
          widget.emptyText ?? AppLocalizations.of(context).commonNoData,
          style: TextStyle(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w700),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final dpr = MediaQuery.of(context).devicePixelRatio;
        // سماكة "بكسل فعلي" حتى تختفي التعرجات على 125% DPI.
        final gridW = (1.0 / dpr);

        final maxW = constraints.maxWidth;
        final effectiveW = _effectiveWidths(maxW);

        final minW = widget.minTableWidth;
        final tableW = effectiveW.fold<double>(0, (p, e) => p + e);
        final baseMinW = (minW == null) ? tableW : (tableW < minW ? minW : tableW);
        // حتى لو كان مجموع الأعمدة أصغر من عرض الشاشة، نملأ العرض لتجنب الفراغ.
        final effectiveMinW = (maxW > 0 && baseMinW < maxW) ? maxW : baseMinW;

        final compact = maxW > 0 && maxW < widget.compactBreakpoint;
        final cellFont = compact ? 12.0 : 13.0;
        final headerFont = compact ? 13.0 : 14.0;
        final rowH = compact
            ? (widget.rowHeight - 4).clamp(34, widget.rowHeight).toDouble()
            : widget.rowHeight;
        final headerH = compact
            ? (widget.headerHeight - 4).clamp(38, widget.headerHeight).toDouble()
            : widget.headerHeight;

        final hasV = _v.hasClients;
        final hasH = _h.hasClients;

        return Scrollbar(
          controller: _v,
          thumbVisibility: hasV,
          trackVisibility: hasV,
          interactive: true,
          thickness: 12,
          radius: const Radius.circular(8),
          child: SingleChildScrollView(
            controller: _v,
            scrollDirection: Axis.vertical,
            child: widget.fitToWidth
                  ? ClipRect(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topRight,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(minWidth: effectiveMinW),
                            child: Table(
                              columnWidths: {
                                for (int i = 0; i < effectiveW.length; i++) i: FixedColumnWidth(effectiveW[i]),
                              },
                              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                              border: TableBorder(
                                top: BorderSide(color: Colors.black, width: gridW),
                                left: BorderSide(color: Colors.black, width: gridW),
                                right: BorderSide(color: Colors.black, width: gridW),
                                bottom: BorderSide(color: Colors.black, width: gridW),
                                horizontalInside: BorderSide(color: Colors.black, width: gridW),
                                verticalInside: BorderSide(color: Colors.black, width: gridW),
                              ),
                              children: [
                                TableRow(
                                  children: [
                                    for (int i = 0; i < widget.columns.length; i++)
                                      _HeaderCell(
                                        title: widget.columns[i].title,
                                        height: headerH,
                                        fontSize: headerFont,
                                        hasPrev: i > 0,
                                        onDragSelf: (dx) => _resize(i, dx),
                                        onDragPrev: i > 0 ? (dx) => _resize(i - 1, dx) : null,
                                      ),
                                  ],
                                ),
                                for (int rIndex = 0; rIndex < widget.rows.length; rIndex++)
                                  TableRow(
                                    children: [
                                      for (int i = 0; i < widget.columns.length; i++)
                                        _Cell(
                                          child: i < widget.rows[rIndex].cells.length
                                              ? widget.rows[rIndex].cells[i]
                                              : const SizedBox.shrink(),
                                          height: rowH,
                                          alignment: widget.columns[i].alignment,
                                          fontSize: widget.columns[i].isNumeric
                                              ? (cellFont - 1).clamp(10.0, cellFont).toDouble()
                                              : cellFont,
                                          compact: compact,
                                          onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(rIndex),
                                        ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    )
                  : Scrollbar(

              controller: _h,
              thumbVisibility: hasH,
              trackVisibility: hasH,
              interactive: true,
              thickness: 12,
              radius: const Radius.circular(8),
              scrollbarOrientation: ScrollbarOrientation.bottom,
              child: SingleChildScrollView(
                controller: _h,
                scrollDirection: Axis.horizontal,
                child: ConstrainedBox(
                  constraints: BoxConstraints(minWidth: effectiveMinW),
                  child: Table(
                    columnWidths: {
                      for (int i = 0; i < effectiveW.length; i++) i: FixedColumnWidth(effectiveW[i]),
                    },
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                    border: TableBorder(
                      top: BorderSide(color: Colors.black, width: gridW),
                      left: BorderSide(color: Colors.black, width: gridW),
                      right: BorderSide(color: Colors.black, width: gridW),
                      bottom: BorderSide(color: Colors.black, width: gridW),
                      horizontalInside: BorderSide(color: Colors.black, width: gridW),
                      verticalInside: BorderSide(color: Colors.black, width: gridW),
                    ),
                    children: [
                      TableRow(
                        children: [
                          for (int i = 0; i < widget.columns.length; i++)
                            _HeaderCell(
                              title: widget.columns[i].title,
                              height: headerH,
                              fontSize: headerFont,
                              hasPrev: i > 0,
                              onDragSelf: (dx) => _resize(i, dx),
                              onDragPrev: i > 0 ? (dx) => _resize(i - 1, dx) : null,
                            ),
                        ],
                      ),
                      for (int rIndex = 0; rIndex < widget.rows.length; rIndex++)
                        TableRow(
                          children: [
                            for (int i = 0; i < widget.columns.length; i++)
                              _Cell(
                                child: i < widget.rows[rIndex].cells.length
                                    ? widget.rows[rIndex].cells[i]
                                    : const SizedBox.shrink(),
                                height: rowH,
                                alignment: widget.columns[i].alignment,
                                fontSize: widget.columns[i].isNumeric
                                    ? (cellFont - 1).clamp(10.0, cellFont).toDouble()
                                    : cellFont,
                                compact: compact,
                                onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(rIndex),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell({
    required this.title,
    required this.height,
    required this.fontSize,
    required this.hasPrev,
    required this.onDragSelf,
    this.onDragPrev,
  });

  final String title;
  final double height;
  final double fontSize;
  final bool hasPrev;
  final ValueChanged<double> onDragSelf;
  final ValueChanged<double>? onDragPrev;

  @override
  Widget build(BuildContext context) {
    const headerBg = Color(0xFF9BC2E6);
    final dir = Directionality.of(context);
    final sign = (dir == TextDirection.rtl) ? -1.0 : 1.0;

    return LayoutBuilder(
      builder: (context, c) {
        final maxW = c.maxWidth.isFinite ? c.maxWidth : 120.0;
        // مقابض تغيير الحجم يجب تبقى واضحة لكن بدون ما تختنق عناوين الأعمدة.
        // المشكلة السابقة: عند الأعمدة الصغيرة كان يتم إخفاء العنوان بالكامل.
        // الحل: نعرض العنوان دائمًا ونحميه بـ ClipRect + FittedBox(scaleDown).
        final handleW = (maxW * 0.14).clamp(12.0, 20.0);
        final gap = maxW < 90 ? 4.0 : 8.0;
        final pad = (maxW * 0.05).clamp(6.0, 12.0);

        return Container(
          height: height,
          padding: EdgeInsets.symmetric(horizontal: pad),
          decoration: const BoxDecoration(color: headerBg),
          clipBehavior: Clip.hardEdge,
          child: Row(
            children: [
              if (hasPrev)
                _ResizeHandle(
                  width: handleW,
                  height: height,
                  onDrag: (dx) => onDragPrev?.call(dx * sign),
                )
              else
                SizedBox(width: handleW),

              SizedBox(width: gap),
              Expanded(
                child: DefaultTextStyle(
                  style: TextStyle(
                    color: Colors.black87,
                    fontWeight: FontWeight.w900,
                    fontSize: fontSize,
                  ),
                  // العنوان يجب أن يبقى بحجم ثابت حتى لو صغّر المستخدم العمود.
                  // نسمح بسطرين حتى تظهر العناوين الطويلة بدون تصغير.
                  child: ClipRect(
                    child: Align(
                      alignment: Alignment.center,
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        softWrap: true,
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(width: gap),
              _ResizeHandle(
                width: handleW,
                height: height,
                onDrag: (dx) => onDragSelf(dx * sign),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ResizeHandle extends StatelessWidget {
  const _ResizeHandle({
    required this.width,
    required this.height,
    required this.onDrag,
  });

  final double width;
  final double height;
  final ValueChanged<double> onDrag;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.resizeLeftRight,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (d) => onDrag(d.delta.dx),
        child: SizedBox(
          width: width,
          height: height,
          child: Center(
            child: Container(
              width: 2,
              height: height * 0.62,
              color: Colors.black.withValues(alpha: 0.55),
            ),
          ),
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.child,
    required this.height,
    required this.alignment,
    required this.fontSize,
    required this.compact,
    this.onTap,
  });

  final Widget child;
  final double height;
  final Alignment alignment;
  final double fontSize;
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final content = Container(
      height: height,
      padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 10, vertical: compact ? 4 : 6),
      alignment: alignment,
      child: DefaultTextStyle(
        style: TextStyle(color: scheme.onSurface, fontWeight: FontWeight.w700, fontSize: fontSize),
        child: ClipRect(
          // يمنع RenderFlex overflow داخل الخلايا (خصوصاً Rows مع أيقونات).
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: alignment,
            child: child,
          ),
        ),
      ),
    );

    if (onTap == null) {
      return ColoredBox(color: scheme.surface, child: content);
    }

    return Material(
      color: scheme.surface,
      child: InkWell(
        onTap: onTap,
        child: content,
      ),
    );
  }
}
