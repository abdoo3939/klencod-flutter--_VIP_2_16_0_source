import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' as intl;
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../closing/daily_closing_screen.dart';
import '../common/formatters.dart';
import '../expenses/expenses_screen.dart';
import '../common/premium_widgets.dart';
import '../common/state_widgets.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen>
    with SingleTickerProviderStateMixin {
  bool _loading = true;
  _ReportRange _selectedRange = _ReportRange.all;
  late final AnimationController _animController;
  late final Animation<double> _anim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _anim = CurvedAnimation(
      parent: _animController,
      curve: Curves.easeOutCubic,
    );
    Future<void>.delayed(const Duration(milliseconds: 150), () {
      if (mounted) {
        setState(() => _loading = false);
        _animController.forward();
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DateTimeRange? scope = _selectedRange.toRange();
    final _ReportMetrics metrics = context.select<DebtStore, _ReportMetrics>(
      (DebtStore store) => _ReportMetrics(
        snapshot: store.buildReportSnapshot(range: scope, topLimit: 6),
      ),
    );
    final ({double expenses, double profit}) today = context
        .select<DebtStore, ({double expenses, double profit})>(
          (DebtStore store) =>
              (expenses: store.todayExpensesTotal, profit: store.todayProfit),
        );
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: <Widget>[
            _buildHeader(context, scheme),
            Expanded(
              child: SingleChildScrollView(
                // v2.13.0: بطاقات أعرض وأقصر مثل الرئيسية المرتبة.
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'ملخص مالي شامل',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _RangeSelector(
                      selected: _selectedRange,
                      onSelect: (_ReportRange value) {
                        setState(() => _selectedRange = value);
                      },
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: FilledButton.icon(
                        onPressed: () => _shareSummary(metrics, scope),
                        icon: const Icon(Icons.share_rounded, size: 18),
                        label: const Text(
                          'مشاركة الملخص',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: AppTheme.emeraldRich,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 44),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                            side: BorderSide(
                              color: AppTheme.goldBright.withValues(
                                alpha: 0.85,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (_loading)
                      const AppLoadingState(
                        message: 'جاري تجهيز التقارير...',
                        padding: EdgeInsets.symmetric(vertical: 40),
                      )
                    else ...<Widget>[
                      _AnimatedCards(
                        animation: _anim,
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: _MetricCard(
                                title: 'إجمالي الديون',
                                value: metrics.totalDebt,
                                gradient: gradients.primary,
                                icon: Icons.account_balance_rounded,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricCard(
                                title: 'المدفوع',
                                value: metrics.totalPaid,
                                gradient: gradients.paidStatus,
                                icon: Icons.check_circle_outline_rounded,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      _AnimatedCards(
                        animation: _anim,
                        delay: const Duration(milliseconds: 100),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: _MetricCard(
                                title: 'المتبقي',
                                value: metrics.totalOutstanding,
                                gradient: gradients.partialStatus,
                                icon: Icons.pending_actions_rounded,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricCard(
                                title: 'أعلى مديونية',
                                value: metrics.topClients.isEmpty
                                    ? 0
                                    : metrics.topClients.first.outstandingDebt,
                                gradient: gradients.overdueStatus,
                                icon: Icons.trending_up_rounded,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      _AnimatedCards(
                        animation: _anim,
                        delay: const Duration(milliseconds: 150),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: _MetricCard(
                                title: 'مصروفات اليوم',
                                value: today.expenses,
                                gradient: gradients.partialStatus,
                                icon: Icons.payments_rounded,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _MetricCard(
                                title: 'ربح اليوم (مبيعات − مصروفات)',
                                value: today.profit,
                                gradient: gradients.paidStatus,
                                icon: Icons.trending_up_rounded,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const DailyClosingScreen(),
                                ),
                              ),
                              icon: const Icon(
                                Icons.lock_clock_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'الإغلاق اليومي',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: AppTheme.emeraldRich,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: AppTheme.goldBright.withValues(
                                      alpha: 0.85,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: () => Navigator.push(
                                context,
                                MaterialPageRoute<void>(
                                  builder: (_) => const ExpensesScreen(),
                                ),
                              ),
                              icon: const Icon(
                                Icons.payments_rounded,
                                size: 18,
                              ),
                              label: const Text(
                                'المصروفات والموردين',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: const Color(0xFFB45309),
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 48),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                  side: BorderSide(
                                    color: AppTheme.goldBright.withValues(
                                      alpha: 0.85,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),
                      _KpiStrip(metrics: metrics),
                      const SizedBox(height: 10),
                      _AnimatedCards(
                        animation: _anim,
                        delay: const Duration(milliseconds: 200),
                        child: _PieChartCard(
                          totalPaid: metrics.totalPaid,
                          totalOutstanding: metrics.totalOutstanding,
                        ),
                      ),
                      const SizedBox(height: 10),
                      _AnimatedCards(
                        animation: _anim,
                        delay: const Duration(milliseconds: 300),
                        child: _BarChartCard(topClients: metrics.topClients),
                      ),
                      const SizedBox(height: 10),
                      _AnimatedCards(
                        animation: _anim,
                        delay: const Duration(milliseconds: 400),
                        child: _ClientsListCard(topClients: metrics.topClients),
                      ),
                    ],
                    const SizedBox(height: 100),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, ColorScheme scheme) {
    final AppGradients gradients = context.appGradients;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
      child: Row(
        children: <Widget>[
          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.pop(context);
            },
            child: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Icon(
                Icons.arrow_forward_ios_rounded,
                color: scheme.onSurface,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: gradients.reports,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppTheme.goldBright.withValues(alpha: 0.7),
              ),
            ),
            child: const Icon(
              Icons.assessment_rounded,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FitText(
                  'التقارير',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                  ),
                ),
                const SizedBox(height: 2),
                FitText(
                  'تحليل البيانات والمديونيات',
                  style: TextStyle(
                    fontSize: 13,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _shareSummary(
    _ReportMetrics metrics,
    DateTimeRange? scope,
  ) async {
    final intl.DateFormat fmt = intl.DateFormat('yyyy/MM/dd');
    final String rangeLabel = scope == null
        ? 'كل الفترات'
        : '${fmt.format(scope.start)} - ${fmt.format(scope.end)}';
    final String message =
        'ملخص التقارير ($rangeLabel)\n'
        'إجمالي الديون: ${metrics.totalDebt.toStringAsFixed(2)}\n'
        'المدفوع: ${metrics.totalPaid.toStringAsFixed(2)}\n'
        'المتبقي: ${metrics.totalOutstanding.toStringAsFixed(2)}\n'
        'متأخرات: ${metrics.overdueDebtsCount}\n'
        'قريب الاستحقاق: ${metrics.dueSoonDebtsCount}\n'
        'نسبة التحصيل: ${(metrics.collectionRate * 100).toStringAsFixed(0)}%';

    await SharePlus.instance.share(
      ShareParams(text: message, subject: 'ملخص التقارير المالية'),
    );
  }
}

class _AnimatedCards extends StatefulWidget {
  const _AnimatedCards({
    required this.animation,
    required this.child,
    this.delay = Duration.zero,
  });

  final Animation<double> animation;
  final Widget child;
  final Duration delay;

  @override
  State<_AnimatedCards> createState() => _AnimatedCardsState();
}

class _ReportMetrics {
  const _ReportMetrics({required this.snapshot});

  final ReportSnapshot snapshot;

  List<Client> get topClients => snapshot.topClients;
  double get totalDebt => snapshot.totalDebt;
  double get totalPaid => snapshot.totalPaid;
  double get totalOutstanding => snapshot.totalOutstanding;
  int get overdueDebtsCount => snapshot.overdueDebtsCount;
  int get dueSoonDebtsCount => snapshot.dueSoonDebtsCount;
  double get collectionRate => snapshot.collectionRate;
}

enum _ReportRange { all, month, quarter, year }

extension _ReportRangeX on _ReportRange {
  String get label {
    switch (this) {
      case _ReportRange.all:
        return 'الكل';
      case _ReportRange.month:
        return '30 يوم';
      case _ReportRange.quarter:
        return '90 يوم';
      case _ReportRange.year:
        return 'سنة';
    }
  }

  DateTimeRange? toRange() {
    if (this == _ReportRange.all) {
      return null;
    }
    final DateTime now = DateTime.now();
    final int days = switch (this) {
      _ReportRange.month => 30,
      _ReportRange.quarter => 90,
      _ReportRange.year => 365,
      _ReportRange.all => 0,
    };
    return DateTimeRange(
      start: now.subtract(Duration(days: days)),
      end: now,
    );
  }
}

class _RangeSelector extends StatelessWidget {
  const _RangeSelector({required this.selected, required this.onSelect});

  final _ReportRange selected;
  final ValueChanged<_ReportRange> onSelect;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    return Wrap(
      spacing: 8,
      children: _ReportRange.values
          .map((_ReportRange range) {
            final bool active = selected == range;
            return ChoiceChip(
              label: Text(
                range.label,
                maxLines: 1,
                softWrap: false,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: active ? Colors.white : null,
                ),
              ),
              selected: active,
              onSelected: (_) => onSelect(range),
              selectedColor: gradients.primary.colors[1],
              side: BorderSide(
                color: active
                    ? AppTheme.gold
                    : AppTheme.gold.withValues(alpha: 0.45),
              ),
            );
          })
          .toList(growable: false),
    );
  }
}

class _KpiStrip extends StatelessWidget {
  const _KpiStrip({required this.metrics});

  final _ReportMetrics metrics;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: _KpiChip(
            label: 'متأخرات',
            value: '${metrics.overdueDebtsCount}',
            icon: Icons.warning_amber_rounded,
            color: AppTheme.danger,
            textColor: scheme.onSurface,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _KpiChip(
            label: 'قريب الاستحقاق',
            value: '${metrics.dueSoonDebtsCount}',
            icon: Icons.notifications_active_rounded,
            color: AppTheme.warningOrange,
            textColor: scheme.onSurface,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: _KpiChip(
            label: 'نسبة التحصيل',
            value: '${(metrics.collectionRate * 100).toStringAsFixed(0)}%',
            icon: Icons.stacked_line_chart_rounded,
            color: AppTheme.modernGreen,
            textColor: scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _KpiChip extends StatelessWidget {
  const _KpiChip({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    required this.textColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppTheme.goldBright.withValues(alpha: 0.65),
              ),
            ),
            child: Icon(icon, size: 15, color: Colors.white),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FitText(
                  label,
                  style: TextStyle(
                    fontSize: 10,
                    color: textColor.withValues(alpha: 0.7),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    value,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 13,
                      color: color,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AnimatedCardsState extends State<_AnimatedCards> {
  late final Animation<double> _fadeAnimation;
  late final Animation<Offset> _slideAnimation;

  @override
  void initState() {
    super.initState();
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: widget.animation,
        curve: const Interval(0.0, 0.8, curve: Curves.easeOut),
      ),
    );
    _slideAnimation =
        Tween<Offset>(begin: const Offset(0, 0.2), end: Offset.zero).animate(
          CurvedAnimation(
            parent: widget.animation,
            curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
          ),
        );
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnimation,
      child: SlideTransition(position: _slideAnimation, child: widget.child),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.title,
    required this.value,
    required this.gradient,
    required this.icon,
  });

  final String title;
  final double value;
  final LinearGradient gradient;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.goldBright.withValues(alpha: 0.65),
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: gradient.colors.first.withValues(alpha: 0.35),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                color: AppTheme.goldBright.withValues(alpha: 0.7),
              ),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: currencyText(
                    value,
                    symbolSize: 13,
                    symbolColor: Colors.white,
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 19,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                FitText(
                  title,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.9),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _PieChartCard extends StatelessWidget {
  const _PieChartCard({
    required this.totalPaid,
    required this.totalOutstanding,
  });

  final double totalPaid;
  final double totalOutstanding;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: gradients.reports,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.pie_chart_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FitText(
                  'توزيع المدفوع والمتبقي',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 200,
            child: _DonutChart(
              paid: totalPaid.clamp(0, double.infinity),
              outstanding: totalOutstanding.clamp(0, double.infinity),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              _LegendItem(
                color: AppTheme.modernGreen,
                label: 'مسدد',
                value: totalPaid,
              ),
              const SizedBox(width: 32),
              _LegendItem(
                color: AppTheme.gold,
                label: 'متبقي',
                value: totalOutstanding,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
    required this.value,
  });

  final Color color;
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 8),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              label,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
            currencyText(
              value,
              symbolSize: 10,
              symbolColor: color,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BarChartCard extends StatelessWidget {
  const _BarChartCard({required this.topClients});

  final List<Client> topClients;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: gradients.clients,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FitText(
                  'أعلى العملاء مديونية',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          topClients.isEmpty
              ? const AppEmptyState(
                  title: 'لا توجد بيانات',
                  subtitle: 'أضف عملاء ومديونيات لعرض الرسم البياني',
                  icon: Icons.bar_chart_rounded,
                )
              : Column(
                  children: topClients.take(6).map((Client client) {
                    final double maxVal = topClients.first.outstandingDebt
                        .clamp(1, double.infinity);
                    final double ratio = (client.outstandingDebt / maxVal)
                        .clamp(0.02, 1.0);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: <Widget>[
                          SizedBox(
                            width: 86,
                            child: FitText(
                              client.name,
                              alignment: AlignmentDirectional.centerEnd,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Stack(
                              children: <Widget>[
                                Container(
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                FractionallySizedBox(
                                  widthFactor: ratio,
                                  child: Container(
                                    height: 28,
                                    decoration: BoxDecoration(
                                      gradient: gradients.primary,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          currencyText(
                            client.outstandingDebt,
                            symbolSize: 10,
                            symbolColor: AppTheme.danger,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.danger,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
        ],
      ),
    );
  }
}

class _ClientsListCard extends StatelessWidget {
  const _ClientsListCard({required this.topClients});

  final List<Client> topClients;

  @override
  Widget build(BuildContext context) {
    if (topClients.isEmpty) return const SizedBox.shrink();

    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: gradients.secondary,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(
                  Icons.leaderboard_rounded,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FitText(
                  'ترتيب العملاء',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...topClients
              .take(5)
              .toList()
              .asMap()
              .entries
              .map(
                (MapEntry<int, Client> entry) =>
                    _ClientRankItem(rank: entry.key + 1, client: entry.value),
              ),
        ],
      ),
    );
  }
}

class _ClientRankItem extends StatelessWidget {
  const _ClientRankItem({required this.rank, required this.client});

  final int rank;
  final Client client;

  LinearGradient _getRankGradient() {
    switch (rank) {
      case 1:
        return AppTheme.primaryGradient;
      case 2:
        return AppTheme.secondaryGradient;
      case 3:
        return AppTheme.reportsGradient;
      default:
        return LinearGradient(
          colors: <Color>[AppTheme.textSecondary, AppTheme.textSecondary],
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final LinearGradient gradient = _getRankGradient();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              gradient: gradient,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$rank',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FitText(
                  client.name,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: scheme.onSurface,
                  ),
                ),
                Row(
                  children: <Widget>[
                    Icon(
                      Icons.phone_android_rounded,
                      size: 12,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: FitText(
                        client.phone,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          currencyText(
            client.outstandingDebt,
            symbolSize: 12,
            symbolColor: gradient.colors.first,
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: gradient.colors.first,
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Donut chart (no external dependency) ───────────────────────────────────

class _DonutChart extends StatelessWidget {
  const _DonutChart({required this.paid, required this.outstanding});

  final double paid;
  final double outstanding;

  @override
  Widget build(BuildContext context) {
    final double total = paid + outstanding;
    final double paidRatio = total == 0 ? 0.5 : paid / total;

    return CustomPaint(
      painter: _DonutPainter(
        paidRatio: paidRatio,
        paidColor: AppTheme.modernGreen,
        outstandingColor: AppTheme.gold,
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({
    required this.paidRatio,
    required this.paidColor,
    required this.outstandingColor,
  });

  final double paidRatio;
  final Color paidColor;
  final Color outstandingColor;

  @override
  void paint(Canvas canvas, Size size) {
    final Offset center = Offset(size.width / 2, size.height / 2);
    final double radius = (size.shortestSide / 2) - 10;
    const double strokeWidth = 38;

    final Paint bgPaint = Paint()
      ..color = outstandingColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    final Paint fgPaint = Paint()
      ..color = paidColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    const double startAngle = -3.14159265 / 2; // top
    const double fullCircle = 2 * 3.14159265;

    // Draw outstanding (background arc)
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      fullCircle,
      false,
      bgPaint,
    );

    // Draw paid (foreground arc)
    if (paidRatio > 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        fullCircle * paidRatio,
        false,
        fgPaint,
      );
    }

    // Center label
    final TextPainter textPainter = TextPainter(
      text: TextSpan(
        text: '${(paidRatio * 100).toStringAsFixed(0)}%\nمسدد',
        style: TextStyle(
          color: paidColor,
          fontWeight: FontWeight.w800,
          fontSize: 18,
          height: 1.4,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();

    textPainter.paint(
      canvas,
      center - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.paidRatio != paidRatio;
}
