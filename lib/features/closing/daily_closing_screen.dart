import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../common/formatters.dart';

/// شاشة الإغلاق اليومي: ملخص اليوم في بطاقة فاخرة قابلة للمشاركة
/// نصًا أو صورة (التقاط RepaintBoundary).
class DailyClosingScreen extends StatefulWidget {
  const DailyClosingScreen({super.key});

  @override
  State<DailyClosingScreen> createState() => _DailyClosingScreenState();
}

class _DailyClosingScreenState extends State<DailyClosingScreen> {
  final GlobalKey _cardKey = GlobalKey();
  DateTime _date = DateTime.now();
  bool _sharing = false;

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: now,
      helpText: 'اختر تاريخ الإغلاق',
      cancelText: 'إلغاء',
      confirmText: 'تم',
    );
    if (picked != null && mounted) {
      setState(() => _date = picked);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _shareText(DailyClosing closing) async {
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: closing.toShareText(),
          subject: 'الإغلاق اليومي — ${DateFormat('yyyy/MM/dd').format(_date)}',
        ),
      );
    } catch (_) {
      _showError('تعذّرت مشاركة النص، حاول مرة أخرى');
    }
  }

  Future<void> _shareImage(DailyClosing closing) async {
    if (_sharing) return;
    setState(() => _sharing = true);
    try {
      final RenderObject? renderObject = _cardKey.currentContext
          ?.findRenderObject();
      if (renderObject is! RenderRepaintBoundary) {
        throw StateError('boundary not ready');
      }
      final ui.Image image = await renderObject.toImage(pixelRatio: 3);
      final ByteData? byteData = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      image.dispose();
      if (byteData == null) throw StateError('png encode failed');

      final Directory dir = await getTemporaryDirectory();
      final String stamp = DateFormat('yyyyMMdd').format(_date);
      final File file = File('${dir.path}/daily-closing-$stamp.png');
      await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
          text: closing.toShareText(),
          subject: 'الإغلاق اليومي — ${DateFormat('yyyy/MM/dd').format(_date)}',
        ),
      );
    } catch (_) {
      _showError('تعذّرت مشاركة الصورة، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final DailyClosing closing = store.dailyClosing(_date);
    final String shopName = store.shopSettings.name;
    final bool isToday = DateUtils.isSameDay(_date, DateTime.now());

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'الإغلاق اليومي',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_month_rounded, size: 18),
                  label: Text(
                    isToday
                        ? 'اليوم — ${DateFormat('yyyy/MM/dd').format(_date)}'
                        : DateFormat('yyyy/MM/dd').format(_date),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    foregroundColor: AppTheme.emeraldRich,
                    side: BorderSide(
                      color: AppTheme.gold.withValues(alpha: 0.7),
                    ),
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
              if (!isToday) ...<Widget>[
                const SizedBox(width: 10),
                TextButton(
                  onPressed: () => setState(() => _date = DateTime.now()),
                  child: const Text('العودة لليوم'),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          RepaintBoundary(
            key: _cardKey,
            child: _ClosingCard(
              shopName: shopName,
              date: _date,
              closing: closing,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: FilledButton.icon(
                  onPressed: _sharing ? null : () => _shareImage(closing),
                  icon: _sharing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.image_rounded, size: 19),
                  label: const Text('مشاركة صورة'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.emeraldRich,
                    minimumSize: const Size.fromHeight(52),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _sharing ? null : () => _shareText(closing),
                  icon: const Icon(Icons.text_snippet_rounded, size: 19),
                  label: const Text('مشاركة نص'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(52),
                    foregroundColor: AppTheme.emeraldRich,
                    side: BorderSide(
                      color: AppTheme.gold.withValues(alpha: 0.8),
                    ),
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ClosingCard extends StatelessWidget {
  const _ClosingCard({
    required this.shopName,
    required this.date,
    required this.closing,
  });

  final String shopName;
  final DateTime date;
  final DailyClosing closing;

  @override
  Widget build(BuildContext context) {
    final bool profitPositive = closing.netProfit >= 0;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.55)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.emeraldDeep.withValues(alpha: 0.10),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
            decoration: const BoxDecoration(gradient: AppTheme.primaryGradient),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.storefront_rounded,
                      color: AppTheme.goldBright,
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        shopName.isEmpty ? 'سجلّي' : shopName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.gold.withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: AppTheme.gold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: Text(
                        '${closing.invoicesCount} فاتورة',
                        style: const TextStyle(
                          color: AppTheme.goldBright,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'الإغلاق اليومي — ${_weekdayName(date)} ${DateFormat('yyyy/MM/dd').format(date)}',
                  style: const TextStyle(
                    color: Color(0xFFD1FAE5),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 3, color: AppTheme.gold),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
            child: Column(
              children: <Widget>[
                _row(
                  Icons.point_of_sale_rounded,
                  'إجمالي المبيعات',
                  closing.salesTotal,
                  bold: true,
                  color: AppTheme.emeraldDeep,
                ),
                _row(
                  Icons.payments_rounded,
                  'كاش',
                  closing.cashTotal,
                  color: const Color(0xFF059669),
                ),
                _row(
                  Icons.credit_card_rounded,
                  'شبكة',
                  closing.cardTotal,
                  color: const Color(0xFF0F766E),
                ),
                _row(
                  Icons.schedule_rounded,
                  'آجل',
                  closing.creditTotal,
                  color: AppTheme.amber,
                ),
                _row(
                  Icons.menu_book_rounded,
                  'ديون جديدة',
                  closing.debtsTotal,
                  color: AppTheme.amber,
                ),
                const Divider(height: 22),
                _row(
                  Icons.shopping_cart_rounded,
                  'المشتريات',
                  -closing.purchasesTotal,
                  color: AppTheme.ruby,
                ),
                _row(
                  Icons.receipt_long_rounded,
                  'المصروفات',
                  -closing.expensesTotal,
                  color: AppTheme.ruby,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Column(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[
                        AppTheme.emeraldRich,
                        AppTheme.emeraldDeep,
                      ],
                      begin: Alignment.topRight,
                      end: Alignment.bottomLeft,
                    ),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppTheme.gold),
                  ),
                  child: Row(
                    children: <Widget>[
                      Icon(
                        profitPositive
                            ? Icons.trending_up_rounded
                            : Icons.trending_down_rounded,
                        color: AppTheme.goldBright,
                        size: 21,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'صافي الربح',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatCurrency(closing.netProfit),
                            style: const TextStyle(
                              color: AppTheme.goldBright,
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFAEFCB),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppTheme.gold.withValues(alpha: 0.6),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: AppTheme.goldDeep,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'النقد المتوقع بالدرج',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppTheme.emeraldDeep,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            formatCurrency(closing.expectedCash),
                            style: const TextStyle(
                              color: AppTheme.emeraldDeep,
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _weekdayName(DateTime date) {
    const List<String> names = <String>[
      'الاثنين',
      'الثلاثاء',
      'الأربعاء',
      'الخميس',
      'الجمعة',
      'السبت',
      'الأحد',
    ];
    return names[date.weekday - 1];
  }

  Widget _row(
    IconData icon,
    String label,
    double value, {
    bool bold = false,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: <Widget>[
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(icon, size: 18, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: bold ? 14 : 13,
                fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                color: const Color(0xFF1F2937),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                formatCurrency(value),
                style: TextStyle(
                  fontSize: bold ? 15.5 : 13.5,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
