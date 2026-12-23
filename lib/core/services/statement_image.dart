import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../features/common/formatters.dart';
import '../app_theme.dart';
import '../models.dart';

/// يرسم كشف حساب عميل كصورة PNG بعرض 900px بهوية سجلّي
/// (زمردي/ذهبي، RTL) باستخدام Canvas + TextPainter مباشرة،
/// حتى يعمل دون شجرة ويدجت (وفي الاختبارات أيضًا).
///
/// خط Cairo غير مُعرَّف كعائلة خط في pubspec (موجود كأصل فقط)،
/// لذا يُحمَّل مرة واحدة عبر FontLoader من assets/Cairo-Regular.ttf،
/// وإن تعذّر التحميل يُستخدم الخط الافتراضي.
Future<Uint8List> buildClientStatementPng({
  required Client client,
  required String shopName,
}) async {
  final String? fontFamily = await _ensureCairoLoaded();

  const double width = 900;
  const double pad = 48;
  const double contentW = width - pad * 2;

  final List<DebtEntry> debts = List<DebtEntry>.of(client.debts)
    ..sort((DebtEntry a, DebtEntry b) => a.dueDate.compareTo(b.dueDate));

  // أعمدة الجدول (RTL: الوصف يمينًا ثم المبلغ ثم الاستحقاق ثم الحالة).
  const double colDescW = 340;
  const double colAmountW = 170;
  const double colDueW = 160;
  const double colStatusW = contentW - colDescW - colAmountW - colDueW;

  TextStyle style(double size, FontWeight weight, Color color) => TextStyle(
    fontFamily: fontFamily,
    fontSize: size,
    fontWeight: weight,
    color: color,
    height: 1.35,
  );

  TextPainter painter(
    String text,
    TextStyle textStyle, {
    TextAlign align = TextAlign.right,
    int? maxLines,
  }) {
    return TextPainter(
      text: TextSpan(text: text, style: textStyle),
      textDirection: TextDirection.rtl,
      textAlign: align,
      maxLines: maxLines,
      ellipsis: maxLines == null ? null : '…',
    );
  }

  // قياس ارتفاع صفوف الجدول قبل الرسم (ارتفاع ديناميكي حسب الوصف).
  final TextStyle descStyle = style(
    26,
    FontWeight.w600,
    const Color(0xFF1F2937),
  );
  final List<double> rowHeights = <double>[];
  for (final DebtEntry debt in debts) {
    final TextPainter p = painter(
      debt.description.isEmpty ? '—' : debt.description,
      descStyle,
      maxLines: 2,
    )..layout(maxWidth: colDescW - 24);
    rowHeights.add(p.height + 30 < 64 ? 64 : p.height + 30);
  }

  const double headerH = 168;
  const double clientInfoH = 128;
  const double summaryH = 132;
  const double tableHeaderH = 58;
  const double emptyRowH = 72;
  const double balanceH = 104;
  const double footerH = 64;
  const double gap = 26;

  final double tableH =
      tableHeaderH +
      (debts.isEmpty
          ? emptyRowH
          : rowHeights.fold<double>(0, (double s, double h) => s + h));
  final double height =
      headerH +
      gap +
      clientInfoH +
      gap +
      summaryH +
      gap +
      tableH +
      gap +
      balanceH +
      footerH;

  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));

  void drawText(
    String text,
    TextStyle textStyle, {
    required double x,
    required double y,
    required double maxWidth,
    TextAlign align = TextAlign.right,
    int? maxLines,
  }) {
    final TextPainter p = painter(
      text,
      textStyle,
      align: align,
      maxLines: maxLines,
    )..layout(maxWidth: maxWidth);
    // في RTL يبدأ النص من اليمين؛ TextPainter يرسم من اليسار دائمًا،
    // لذا نزيح نقطة الرسم حسب المحاذاة المطلوبة داخل العرض المتاح.
    final double dx = switch (align) {
      TextAlign.right => x + maxWidth - p.width,
      TextAlign.center => x + (maxWidth - p.width) / 2,
      _ => x,
    };
    p.paint(canvas, Offset(dx, y));
  }

  RRect rrect(double x, double y, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r));

  // الخلفية
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xFFF7FAF3),
  );

  // ---- الرأس الزمردي ----
  final Rect headerRect = Rect.fromLTWH(0, 0, width, headerH);
  canvas.drawRect(
    headerRect,
    Paint()
      ..shader = const LinearGradient(
        colors: <Color>[AppTheme.emeraldDeep, AppTheme.emeraldRich],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ).createShader(headerRect),
  );
  canvas.drawRect(
    Rect.fromLTWH(0, headerH - 6, width, 6),
    Paint()..color = AppTheme.gold,
  );
  drawText(
    shopName.isEmpty ? 'سجلّي' : shopName,
    style(44, FontWeight.w800, Colors.white),
    x: pad,
    y: 34,
    maxWidth: contentW,
    maxLines: 1,
  );
  drawText(
    'كشف حساب عميل',
    style(30, FontWeight.w700, AppTheme.goldBright),
    x: pad,
    y: 98,
    maxWidth: contentW,
  );

  double y = headerH + gap;

  // ---- بيانات العميل ----
  canvas.drawRRect(
    rrect(pad, y, contentW, clientInfoH, 22),
    Paint()..color = Colors.white,
  );
  canvas.drawRRect(
    rrect(pad, y, contentW, clientInfoH, 22),
    Paint()
      ..color = AppTheme.gold.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6,
  );
  drawText(
    client.name,
    style(34, FontWeight.w800, AppTheme.emeraldDeep),
    x: pad + 28,
    y: y + 18,
    maxWidth: contentW - 56,
    maxLines: 1,
  );
  final String ledger = <String>[
    if (client.phone.isNotEmpty) 'الهاتف: ${client.phone}',
    if (client.ledgerNumber.isNotEmpty || client.pageNumber.isNotEmpty)
      'دفتر ${client.ledgerNumber} — صفحة ${client.pageNumber}',
  ].join('   •   ');
  drawText(
    ledger,
    style(25, FontWeight.w600, AppTheme.textSecondary),
    x: pad + 28,
    y: y + 72,
    maxWidth: contentW - 56,
    maxLines: 1,
  );
  y += clientInfoH + gap;

  // ---- بطاقات الإجمالي / المسدد / المتبقي ----
  const double cardGap = 18;
  final double cardW = (contentW - cardGap * 2) / 3;
  // RTL: أول بطاقة على اليمين.
  final List<(String, double, Color)> cards = <(String, double, Color)>[
    ('إجمالي الديون', client.totalDebt, AppTheme.emeraldRich),
    ('المسدد', client.paidDebt, const Color(0xFF059669)),
    ('المتبقي', client.outstandingDebt, AppTheme.ruby),
  ];
  for (int i = 0; i < cards.length; i++) {
    final double cx = pad + contentW - cardW * (i + 1) - cardGap * i;
    canvas.drawRRect(
      rrect(cx, y, cardW, summaryH, 22),
      Paint()..color = Colors.white,
    );
    canvas.drawRRect(
      rrect(cx, y, cardW, summaryH, 22),
      Paint()
        ..color = cards[i].$3.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    drawText(
      cards[i].$1,
      style(24, FontWeight.w700, AppTheme.textSecondary),
      x: cx + 12,
      y: y + 18,
      maxWidth: cardW - 24,
      align: TextAlign.center,
    );
    drawText(
      formatCurrency(cards[i].$2),
      style(31, FontWeight.w800, cards[i].$3),
      x: cx + 8,
      y: y + 62,
      maxWidth: cardW - 16,
      align: TextAlign.center,
      maxLines: 1,
    );
  }
  y += summaryH + gap;

  // ---- جدول الحركات ----
  final double tableX = pad;
  canvas.drawRRect(
    rrect(tableX, y, contentW, tableH, 22),
    Paint()..color = Colors.white,
  );
  // رأس الجدول
  canvas.save();
  canvas.clipRRect(rrect(tableX, y, contentW, tableH, 22));
  canvas.drawRect(
    Rect.fromLTWH(tableX, y, contentW, tableHeaderH),
    Paint()..color = AppTheme.emeraldDeep,
  );
  canvas.restore();

  // حدود الأعمدة من اليمين: الوصف، المبلغ، الاستحقاق، الحالة.
  final double descX = tableX + contentW - colDescW;
  final double amountX = descX - colAmountW;
  final double dueX = amountX - colDueW;
  final double statusX = tableX;

  final TextStyle headStyle = style(24, FontWeight.w800, AppTheme.goldBright);
  drawText(
    'الوصف',
    headStyle,
    x: descX + 12,
    y: y + 12,
    maxWidth: colDescW - 24,
  );
  drawText(
    'المبلغ',
    headStyle,
    x: amountX + 8,
    y: y + 12,
    maxWidth: colAmountW - 16,
    align: TextAlign.center,
  );
  drawText(
    'الاستحقاق',
    headStyle,
    x: dueX + 8,
    y: y + 12,
    maxWidth: colDueW - 16,
    align: TextAlign.center,
  );
  drawText(
    'الحالة',
    headStyle,
    x: statusX + 8,
    y: y + 12,
    maxWidth: colStatusW - 16,
    align: TextAlign.center,
  );

  double rowY = y + tableHeaderH;
  if (debts.isEmpty) {
    drawText(
      'لا توجد حركات مسجلة',
      style(26, FontWeight.w600, AppTheme.textSecondary),
      x: tableX,
      y: rowY + 18,
      maxWidth: contentW,
      align: TextAlign.center,
    );
  } else {
    final DateFormat dateFormat = DateFormat('yyyy/MM/dd');
    for (int i = 0; i < debts.length; i++) {
      final DebtEntry debt = debts[i];
      final double rh = rowHeights[i];
      if (i.isOdd) {
        canvas.drawRect(
          Rect.fromLTWH(tableX, rowY, contentW, rh),
          Paint()..color = const Color(0xFFF0F5EC),
        );
      }
      final double textY = rowY + 15;
      drawText(
        debt.description.isEmpty ? '—' : debt.description,
        descStyle,
        x: descX + 12,
        y: textY,
        maxWidth: colDescW - 24,
        maxLines: 2,
      );
      drawText(
        formatCurrency(debt.amount),
        style(26, FontWeight.w800, AppTheme.emeraldDeep),
        x: amountX + 8,
        y: textY,
        maxWidth: colAmountW - 16,
        align: TextAlign.center,
        maxLines: 1,
      );
      drawText(
        dateFormat.format(debt.dueDate),
        style(24, FontWeight.w600, const Color(0xFF475569)),
        x: dueX + 8,
        y: textY + 2,
        maxWidth: colDueW - 16,
        align: TextAlign.center,
        maxLines: 1,
      );
      final Color statusColor = debt.isPaid
          ? const Color(0xFF059669)
          : AppTheme.ruby;
      drawText(
        debt.isPaid ? 'مسدد' : 'متبقٍ',
        style(25, FontWeight.w800, statusColor),
        x: statusX + 8,
        y: textY,
        maxWidth: colStatusW - 16,
        align: TextAlign.center,
      );
      if (i < debts.length - 1) {
        canvas.drawLine(
          Offset(tableX + 16, rowY + rh),
          Offset(tableX + contentW - 16, rowY + rh),
          Paint()
            ..color = const Color(0xFFDFE9DB)
            ..strokeWidth = 1.2,
        );
      }
      rowY += rh;
    }
  }
  canvas.drawRRect(
    rrect(tableX, y, contentW, tableH, 22),
    Paint()
      ..color = AppTheme.gold.withValues(alpha: 0.45)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6,
  );
  y += tableH + gap;

  // ---- شريط الرصيد المتبقي ----
  final Rect balanceRect = Rect.fromLTWH(pad, y, contentW, balanceH);
  canvas.drawRRect(
    rrect(pad, y, contentW, balanceH, 24),
    Paint()
      ..shader = const LinearGradient(
        colors: <Color>[AppTheme.emeraldRich, AppTheme.emeraldDeep],
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
      ).createShader(balanceRect),
  );
  canvas.drawRRect(
    rrect(pad, y, contentW, balanceH, 24),
    Paint()
      ..color = AppTheme.gold
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );
  drawText(
    'الرصيد المتبقي المستحق',
    style(28, FontWeight.w700, Colors.white),
    x: pad + 30,
    y: y + 34,
    maxWidth: contentW * 0.5,
  );
  drawText(
    formatCurrency(client.outstandingDebt),
    style(42, FontWeight.w800, AppTheme.goldBright),
    x: pad + 30,
    y: y + 26,
    maxWidth: contentW - 60,
    align: TextAlign.left,
    maxLines: 1,
  );
  y += balanceH;

  // ---- تاريخ الإصدار ----
  drawText(
    'تاريخ الإصدار: ${DateFormat('yyyy/MM/dd').format(DateTime.now())}',
    style(23, FontWeight.w600, AppTheme.textSecondary),
    x: pad,
    y: y + 18,
    maxWidth: contentW,
    align: TextAlign.center,
  );

  final ui.Image image = await recorder.endRecording().toImage(
    width.toInt(),
    height.ceil(),
  );
  final ByteData? byteData = await image.toByteData(
    format: ui.ImageByteFormat.png,
  );
  image.dispose();
  if (byteData == null) {
    throw StateError('تعذّر إنشاء صورة كشف الحساب');
  }
  return byteData.buffer.asUint8List();
}

Future<String?>? _cairoLoadFuture;

/// يحمّل خط Cairo من الأصول مرة واحدة؛ يعيد اسم العائلة أو null عند الفشل.
Future<String?> _ensureCairoLoaded() {
  return _cairoLoadFuture ??= () async {
    try {
      final ByteData fontData = await rootBundle.load(
        'assets/Cairo-Regular.ttf',
      );
      final FontLoader loader = FontLoader('Cairo')
        ..addFont(Future<ByteData>.value(fontData));
      await loader.load();
      return 'Cairo';
    } catch (_) {
      return null;
    }
  }();
}
