import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../backup/backup_screen.dart';
import '../expenses/expenses_screen.dart';
import '../pre_orders/pre_orders_screen.dart';
import '../products/products_screen.dart';
import '../search/global_search_screen.dart';
import '../sales/sales_screen.dart';
import '../clients/clients_screen.dart';
import '../clients/client_details_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../shop/shop_zatca_screen.dart';
import 'formatters.dart';
import 'premium_widgets.dart';
import 'state_widgets.dart';

/// الصفحة الرئيسية (v2.11.0) مثل الصورة المرجعية بالضبط:
/// نصوص كاملة دون قص وبطاقات أعرض وأقصر، بلا أقسام زيادة أسفلها.
/// (v2.10.0) مرتبة ومنظمة مثل الصورة المرجعية:
/// رأس المحل، بطاقة مبيعات خضراء، تنبيهات، عمليات رئيسية،
/// إحصائيات سريعة، وآخر الدين — وكل الأرقام من بيانات التطبيق الحقيقية.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.onDrawerTap,
    this.onClientsTap,
    this.onReportsTap,
    this.onBackupTap,
    this.onAddClientTap,
    this.onSalesTap,
    this.onProductsTap,
    this.onSettingsTap,
    this.onInvoicesTap,
  });

  final VoidCallback? onDrawerTap;
  final VoidCallback? onClientsTap;
  final VoidCallback? onReportsTap;
  final VoidCallback? onBackupTap;
  final VoidCallback? onAddClientTap;
  final VoidCallback? onSalesTap;
  final VoidCallback? onProductsTap;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onInvoicesTap;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _HomePeriod { today, yesterday, month }

extension on _HomePeriod {
  String get label => switch (this) {
    _HomePeriod.today => 'اليوم',
    _HomePeriod.yesterday => 'أمس',
    _HomePeriod.month => 'هذا الشهر',
  };

  bool contains(DateTime date, DateTime now) => switch (this) {
    _HomePeriod.today =>
      date.year == now.year && date.month == now.month && date.day == now.day,
    _HomePeriod.yesterday => () {
      final DateTime y = now.subtract(const Duration(days: 1));
      return date.year == y.year && date.month == y.month && date.day == y.day;
    }(),
    _HomePeriod.month => date.year == now.year && date.month == now.month,
  };
}

class _HomeScreenState extends State<HomeScreen> {
  _HomePeriod _period = _HomePeriod.today;

  void _openClients() {
    if (widget.onClientsTap != null) {
      widget.onClientsTap!.call();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const _ClientsQuickActionPage(),
        ),
      );
    }
  }

  void _openSales() {
    if (widget.onSalesTap != null) {
      widget.onSalesTap!.call();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: SalesScreen()),
        ),
      );
    }
  }

  void _openInvoices() {
    if (widget.onInvoicesTap != null) {
      widget.onInvoicesTap!.call();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              const Scaffold(body: SalesScreen(initialShowInvoices: true)),
        ),
      );
    }
  }

  void _openProducts() {
    if (widget.onProductsTap != null) {
      widget.onProductsTap!.call();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const ProductsScreen()),
      );
    }
  }

  void _openReports() {
    if (widget.onReportsTap != null) {
      widget.onReportsTap!.call();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const ReportsScreen()),
      );
    }
  }

  void _openSettings() {
    if (widget.onSettingsTap != null) {
      widget.onSettingsTap!.call();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
      );
    }
  }

  void _openBackup() {
    if (widget.onBackupTap != null) {
      widget.onBackupTap!.call();
    } else {
      Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
      );
    }
  }

  void _showAlerts(DebtStore store) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
            child: store.appAlerts.isEmpty
                ? const Padding(
                    padding: EdgeInsets.symmetric(vertical: 28),
                    child: AppEmptyState(
                      title: 'لا توجد تنبيهات',
                      subtitle: 'كل شيء مرتب، لا شيء يحتاج متابعة الآن',
                      icon: Icons.notifications_none_rounded,
                    ),
                  )
                : _AlertsSection(
                    onClientsTap: () {
                      Navigator.of(sheetContext).pop();
                      _openClients();
                    },
                    onProductsTap: () {
                      Navigator.of(sheetContext).pop();
                      _openProducts();
                    },
                    onSalesTap: () {
                      Navigator.of(sheetContext).pop();
                      _openInvoices();
                    },
                    onBackupTap: () {
                      Navigator.of(sheetContext).pop();
                      _openBackup();
                    },
                  ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final DateTime now = DateTime.now();
    final List<SaleInvoice> periodSales = store.sales
        .where((SaleInvoice s) => _period.contains(s.createdAt, now))
        .toList();
    final double periodTotal = periodSales.fold<double>(
      0,
      (double sum, SaleInvoice s) => sum + s.total,
    );
    final double periodCash = periodSales.fold<double>(
      0,
      (double sum, SaleInvoice s) => sum + s.cashAmount,
    );
    final double periodCard = periodSales.fold<double>(
      0,
      (double sum, SaleInvoice s) => sum + s.cardAmount,
    );

    final int overdueClients = store.clients
        .where(
          (Client c) => c.debts.any(
            (DebtEntry d) => !d.isPaid && d.dueDate.isBefore(now),
          ),
        )
        .length;
    final int debtorClients = store.clients
        .where((Client c) => c.outstandingDebt > 0)
        .length;
    final int alertsCount = store.appAlerts.fold<int>(
      0,
      (int sum, AppAlert a) => sum + (a.count > 0 ? a.count : 1),
    );

    (Client, DebtEntry)? lastDebt;
    for (final Client client in store.clients) {
      for (final DebtEntry debt in client.debts) {
        if (lastDebt == null || debt.createdAt.isAfter(lastDebt.$2.createdAt)) {
          lastDebt = (client, debt);
        }
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 96),
      physics: const BouncingScrollPhysics(),
      children: <Widget>[
        FadeSlideIn(
          child: _ShopHeader(
            shop: store.shopSettings,
            alertsCount: alertsCount,
            onLogoTap: widget.onDrawerTap,
            onSearchTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => const GlobalSearchScreen(),
              ),
            ),
            onAlertsTap: () => _showAlerts(store),
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(
          index: 1,
          child: _SalesHero(
            period: _period,
            total: periodTotal,
            cash: periodCash,
            card: periodCard,
            onPeriodChanged: (_HomePeriod p) => setState(() => _period = p),
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(
          index: 2,
          child: _HomeAlertsRow(
            zatcaActive: store.zatcaActive,
            overdueClients: overdueClients,
            debtorClients: debtorClients,
            onZatcaTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ShopZatcaScreen()),
            ),
            onClientsTap: _openClients,
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(
          index: 3,
          child: _MainOperations(
            onProductsTap: _openProducts,
            onClientsTap: _openClients,
            onInvoicesTap: _openInvoices,
            onSalesTap: _openSales,
            onSettingsTap: _openSettings,
            onDebtsTap: _openClients,
            onExpensesTap: () => Navigator.push(
              context,
              MaterialPageRoute<void>(builder: (_) => const ExpensesScreen()),
            ),
            onReportsTap: _openReports,
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(
          index: 4,
          child: _QuickStats(
            clientsCount: store.clients.length,
            salesCount: periodSales.length,
            collectionRate: store.collectionRate,
            unpaidCount: store.unpaidDebtsCount,
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(index: 5, child: _LastDebtBar(lastDebt: lastDebt)),
      ],
    );
  }
}

/// نص يصغّر نفسه ليناسب عرضه بدل أن يُقصّ بنقاط على الشاشات الضيقة
/// أو مع خط أكبر من الإعدادات — يظهر كاملًا دائمًا مثل الصورة المرجعية.
class _FitText extends StatelessWidget {
  const _FitText(
    this.text, {
    required this.style,
    this.alignment = Alignment.center,
  });
  final String text;
  final TextStyle style;
  final AlignmentGeometry alignment;
  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(text, maxLines: 1, softWrap: false, style: style),
    );
  }
}

class _ShopHeader extends StatelessWidget {
  const _ShopHeader({
    required this.shop,
    required this.alertsCount,
    required this.onLogoTap,
    required this.onSearchTap,
    required this.onAlertsTap,
  });

  final ShopSettings shop;
  final int alertsCount;
  final VoidCallback? onLogoTap;
  final VoidCallback onSearchTap;
  final VoidCallback onAlertsTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final String name = shop.name.trim().isEmpty ? 'سجلّي' : shop.name.trim();
    final String address = shop.address.trim();
    return Row(
      children: <Widget>[
        AnimatedScaleTap(
          onTap: onLogoTap,
          scaleTo: 0.94,
          child: Container(
            width: 50,
            height: 50,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: <Color>[AppTheme.goldBright, AppTheme.goldDeep],
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: AppTheme.emeraldRich.withValues(alpha: 0.30),
                  blurRadius: 14,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: ClipOval(
              child: Image.asset(
                'assets/branding/sijilli-icon.png',
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const ColoredBox(
                  color: AppTheme.emeraldDeep,
                  child: Icon(
                    Icons.storefront_rounded,
                    color: AppTheme.goldBright,
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            children: <Widget>[
              _FitText(
                name,
                style: TextStyle(
                  color: scheme.brightness == Brightness.dark
                      ? AppTheme.goldBright
                      : AppTheme.emeraldDeep,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                ),
              ),
              if (address.isNotEmpty) ...<Widget>[
                const SizedBox(height: 2),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Expanded(
                      child: Divider(
                        color: AppTheme.gold.withValues(alpha: 0.7),
                        thickness: 1.2,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: _FitText(
                        address,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Divider(
                        color: AppTheme.gold.withValues(alpha: 0.7),
                        thickness: 1.2,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 6),
        _HeaderIconButton(
          icon: Icons.search_rounded,
          tooltip: 'بحث سريع',
          onTap: onSearchTap,
        ),
        const SizedBox(width: 6),
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            _HeaderIconButton(
              icon: Icons.notifications_rounded,
              tooltip: 'التنبيهات',
              onTap: onAlertsTap,
            ),
            if (alertsCount > 0)
              PositionedDirectional(
                top: -5,
                end: -5,
                child: Container(
                  constraints: const BoxConstraints(
                    minWidth: 21,
                    minHeight: 21,
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    color: AppTheme.ruby,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    alertsCount > 99 ? '99+' : '$alertsCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _HeaderIconButton extends StatelessWidget {
  const _HeaderIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: AnimatedScaleTap(
        onTap: onTap,
        scaleTo: 0.92,
        child: Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: scheme.surface,
            shape: BoxShape.circle,
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.08),
                blurRadius: 10,
                offset: const Offset(0, 5),
              ),
            ],
          ),
          child: Icon(icon, color: scheme.onSurface, size: 21),
        ),
      ),
    );
  }
}

class _SalesHero extends StatelessWidget {
  const _SalesHero({
    required this.period,
    required this.total,
    required this.cash,
    required this.card,
    required this.onPeriodChanged,
  });

  final _HomePeriod period;
  final double total;
  final double cash;
  final double card;
  final ValueChanged<_HomePeriod> onPeriodChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[
            Color(0xFF0B8A4B),
            Color(0xFF067647),
            AppTheme.emeraldDeep,
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.goldBright.withValues(alpha: 0.65),
          width: 1.3,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.emeraldDeep.withValues(alpha: 0.42),
            blurRadius: 26,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Expanded(
              flex: 4,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Row(
                    children: <Widget>[
                      Icon(
                        Icons.trending_up_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      SizedBox(width: 4),
                      Expanded(
                        child: _FitText(
                          'إجمالي المبيعات',
                          alignment: AlignmentDirectional.centerStart,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: currencyText(
                      total,
                      symbolColor: AppTheme.goldBright,
                      symbolSize: 17,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 33,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.8,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 1.2,
              margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              color: Colors.white.withValues(alpha: 0.55),
            ),
            Expanded(
              flex: 6,
              child: Column(
                children: <Widget>[
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                        ),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<_HomePeriod>(
                            value: period,
                            isDense: true,
                            iconEnabledColor: Colors.white,
                            dropdownColor: AppTheme.emeraldDeep,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                            items: _HomePeriod.values
                                .map(
                                  (_HomePeriod p) =>
                                      DropdownMenuItem<_HomePeriod>(
                                        value: p,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: <Widget>[
                                            const Icon(
                                              Icons.calendar_month_rounded,
                                              color: Colors.white,
                                              size: 17,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(p.label),
                                          ],
                                        ),
                                      ),
                                )
                                .toList(),
                            onChanged: (_HomePeriod? p) {
                              if (p != null) onPeriodChanged(p);
                            },
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 9),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _HeroMoneyCard(
                          label: 'المبيعات النقدية',
                          icon: Icons.payments_rounded,
                          value: cash,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _HeroMoneyCard(
                          label: 'المدفوعات بالشبكة',
                          icon: Icons.credit_card_rounded,
                          value: card,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMoneyCard extends StatelessWidget {
  const _HeroMoneyCard({
    required this.label,
    required this.icon,
    required this.value,
  });

  final String label;
  final IconData icon;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 9),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, color: Colors.white, size: 17),
          const SizedBox(height: 5),
          _FitText(
            label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.92),
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: currencyText(
              value,
              symbolColor: AppTheme.goldBright,
              symbolSize: 11,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeAlertsRow extends StatelessWidget {
  const _HomeAlertsRow({
    required this.zatcaActive,
    required this.overdueClients,
    required this.debtorClients,
    required this.onZatcaTap,
    required this.onClientsTap,
  });

  final bool zatcaActive;
  final int overdueClients;
  final int debtorClients;
  final VoidCallback onZatcaTap;
  final VoidCallback onClientsTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _HomeSectionTitle(
          title: 'تنبيهات',
          icon: Icons.notifications_rounded,
          color: AppTheme.ruby,
        ),
        const SizedBox(height: 10),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _HomeAlertCard(
                  title: zatcaActive ? 'نظام متصل' : 'نظام غير متصل',
                  message: 'بهيئة الزكاة والضريبة',
                  icon: zatcaActive
                      ? Icons.check_circle_rounded
                      : Icons.cloud_off_rounded,
                  color: zatcaActive
                      ? const Color(0xFF16A34A)
                      : const Color(0xFF64748B),
                  badge: zatcaActive ? 'تم' : null,
                  onTap: onZatcaTap,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _HomeAlertCard(
                  title: 'عملاء مطلوبون سداد',
                  message: overdueClients > 0
                      ? 'يوجد $overdueClients عميل لم يتم السداد'
                      : 'لا يوجد عملاء متأخرون',
                  icon: Icons.schedule_rounded,
                  color: AppTheme.ruby,
                  badge: overdueClients > 0 ? '$overdueClients' : null,
                  onTap: onClientsTap,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _HomeAlertCard(
                  title: 'تذكير بالسداد',
                  message: debtorClients > 0
                      ? 'يوجد $debtorClients عميل لديه مديونية'
                      : 'لا توجد مديونيات قائمة',
                  icon: Icons.description_rounded,
                  color: AppTheme.goldDeep,
                  badge: debtorClients > 0 ? '$debtorClients' : null,
                  onTap: onClientsTap,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HomeAlertCard extends StatelessWidget {
  const _HomeAlertCard({
    required this.title,
    required this.message,
    required this.icon,
    required this.color,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String message;
  final IconData icon;
  final Color color;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.97,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            color.withValues(alpha: 0.10),
            scheme.surface,
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.55), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: Colors.white, size: 15),
                ),
                const Spacer(),
                if (badge != null)
                  Container(
                    constraints: const BoxConstraints(
                      minWidth: 23,
                      minHeight: 23,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      badge!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            _FitText(
              title,
              alignment: AlignmentDirectional.centerStart,
              style: TextStyle(
                color: scheme.onSurface,
                fontSize: 11.5,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 3),
            Text(
              message,
              maxLines: 3,
              style: TextStyle(
                color: scheme.onSurfaceVariant,
                fontSize: 9.5,
                height: 1.25,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HomeSectionTitle extends StatelessWidget {
  const _HomeSectionTitle({
    required this.title,
    required this.icon,
    required this.color,
  });

  final String title;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 17),
        ),
        const SizedBox(width: 7),
        Flexible(
          child: _FitText(
            title,
            alignment: AlignmentDirectional.centerStart,
            style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}

class _MainOperations extends StatelessWidget {
  const _MainOperations({
    required this.onProductsTap,
    required this.onClientsTap,
    required this.onInvoicesTap,
    required this.onSalesTap,
    required this.onSettingsTap,
    required this.onDebtsTap,
    required this.onExpensesTap,
    required this.onReportsTap,
  });

  final VoidCallback onProductsTap;
  final VoidCallback onClientsTap;
  final VoidCallback onInvoicesTap;
  final VoidCallback onSalesTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onDebtsTap;
  final VoidCallback onExpensesTap;
  final VoidCallback onReportsTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<_Operation> operations = <_Operation>[
      _Operation(
        'المنتجات',
        'إدارة المنتجات',
        Icons.inventory_2_rounded,
        const <Color>[Color(0xFF0284C7), Color(0xFF0369A1)],
        onProductsTap,
      ),
      _Operation(
        'العملاء',
        'إدارة العملاء',
        Icons.people_alt_rounded,
        const <Color>[Color(0xFF84A30B), Color(0xFF5F7D05)],
        onClientsTap,
      ),
      _Operation(
        'الفواتير',
        'عرض وطباعة الفواتير',
        Icons.receipt_long_rounded,
        const <Color>[Color(0xFF0F766E), Color(0xFF115E59)],
        onInvoicesTap,
      ),
      _Operation(
        'المبيعات',
        'إجراء مبيعات جديدة',
        Icons.shopping_cart_rounded,
        const <Color>[Color(0xFF047857), AppTheme.emeraldDeep],
        onSalesTap,
      ),
      _Operation(
        'الإعدادات',
        'إعدادات النظام',
        Icons.settings_rounded,
        const <Color>[Color(0xFF65A30D), Color(0xFF3F6212)],
        onSettingsTap,
      ),
      _Operation(
        'الديون',
        'متابعة الديون',
        Icons.description_rounded,
        const <Color>[Color(0xFF0284C7), Color(0xFF075985)],
        onDebtsTap,
      ),
      _Operation(
        'المصروفات',
        'إدارة المصروفات',
        Icons.account_balance_wallet_rounded,
        const <Color>[Color(0xFFD97706), Color(0xFF92400E)],
        onExpensesTap,
      ),
      _Operation(
        'التقارير',
        'تقارير شاملة',
        Icons.bar_chart_rounded,
        const <Color>[Color(0xFF9333EA), Color(0xFF6D28D9)],
        onReportsTap,
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 11, 10, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.06),
            blurRadius: 18,
            offset: const Offset(0, 9),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const _HomeSectionTitle(
            title: 'العمليات الرئيسية',
            icon: Icons.grid_view_rounded,
            color: AppTheme.emeraldRich,
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: operations.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              crossAxisSpacing: 7,
              mainAxisSpacing: 8,
              childAspectRatio: 1.02,
            ),
            itemBuilder: (BuildContext context, int index) =>
                _OperationTile(operation: operations[index]),
          ),
        ],
      ),
    );
  }
}

class _Operation {
  const _Operation(
    this.title,
    this.subtitle,
    this.icon,
    this.colors,
    this.onTap,
  );

  final String title;
  final String subtitle;
  final IconData icon;
  final List<Color> colors;
  final VoidCallback onTap;
}

class _OperationTile extends StatelessWidget {
  const _OperationTile({required this.operation});
  final _Operation operation;

  @override
  Widget build(BuildContext context) {
    return AnimatedScaleTap(
      onTap: operation.onTap,
      scaleTo: 0.95,
      child: Container(
        padding: const EdgeInsets.fromLTRB(3, 7, 3, 6),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: operation.colors,
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: operation.colors.first.withValues(alpha: 0.32),
              blurRadius: 12,
              offset: const Offset(0, 7),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            PressBounce(
              child: Icon(operation.icon, color: Colors.white, size: 24),
            ),
            const SizedBox(height: 5),
            _FitText(
              operation.title,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
            const SizedBox(height: 1),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Flexible(
                  child: _FitText(
                    operation.subtitle,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.90),
                      fontSize: 8,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Icon(
                  Icons.chevron_left_rounded,
                  color: Colors.white,
                  size: 11,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickStats extends StatelessWidget {
  const _QuickStats({
    required this.clientsCount,
    required this.salesCount,
    required this.collectionRate,
    required this.unpaidCount,
  });

  final int clientsCount;
  final int salesCount;
  final double collectionRate;
  final int unpaidCount;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        const _HomeSectionTitle(
          title: 'إحصائيات سريعة',
          icon: Icons.trending_up_rounded,
          color: Color(0xFF16A34A),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: _QuickStatCard(
                label: 'العملاء',
                value: '$clientsCount',
                icon: Icons.people_alt_rounded,
                color: const Color(0xFF0F766E),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _QuickStatCard(
                label: 'المبيعات',
                value: '$salesCount',
                icon: Icons.receipt_long_rounded,
                color: const Color(0xFF16A34A),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _QuickStatCard(
                label: 'نسبة التحصيل',
                value:
                    '${(collectionRate.clamp(0, 1) * 100).toStringAsFixed(0)}%',
                icon: Icons.percent_rounded,
                color: const Color(0xFF65A30D),
              ),
            ),
            const SizedBox(width: 7),
            Expanded(
              child: _QuickStatCard(
                label: 'المستحقات',
                value: '$unpaidCount',
                icon: Icons.schedule_rounded,
                color: AppTheme.royalBlue,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _QuickStatCard extends StatelessWidget {
  const _QuickStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minHeight: 72),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.14),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 17),
          ),
          const SizedBox(height: 6),
          _FitText(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 1),
          _FitText(
            value,
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

class _LastDebtBar extends StatelessWidget {
  const _LastDebtBar({required this.lastDebt});
  final (Client, DebtEntry)? lastDebt;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final (Client, DebtEntry)? debt = lastDebt;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          const Color(0xFF16A34A).withValues(alpha: 0.12),
          scheme.surface,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFF16A34A).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: debt == null ? const Color(0xFF64748B) : AppTheme.ruby,
              shape: BoxShape.circle,
            ),
            child: Icon(
              debt == null
                  ? Icons.check_rounded
                  : Icons.account_balance_wallet_rounded,
              color: Colors.white,
              size: 18,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const _FitText(
                  'آخر الدين',
                  alignment: AlignmentDirectional.centerStart,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 2),
                _FitText(
                  debt == null
                      ? 'لا يوجد دين مسجل بعد'
                      : 'عميل: ${debt.$1.name}',
                  alignment: AlignmentDirectional.centerStart,
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (debt != null) ...<Widget>[
            FittedBox(
              fit: BoxFit.scaleDown,
              child: currencyText(
                debt.$2.amount,
                symbolColor: AppTheme.emeraldRich,
                symbolSize: 12,
                style: const TextStyle(
                  color: AppTheme.emeraldRich,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: AnimatedScaleTap(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => ClientDetailsScreen(clientId: debt.$1.id),
                    ),
                  ),
                  scaleTo: 0.96,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[
                          Color(0xFF16A34A),
                          AppTheme.emeraldDeep,
                        ],
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Text(
                          'عرض التفاصيل',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        Icon(
                          Icons.chevron_left_rounded,
                          color: Colors.white,
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClientsQuickActionPage extends StatelessWidget {
  const _ClientsQuickActionPage();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: const ClientsScreen(),
    );
  }
}

/// تنبيهات الرئيسية (v2.8.0): بطاقات ملونة صغيرة تظهر فقط عند وجود تنبيهات،
/// والضغط عليها يفتح الشاشة المناسبة لنوع التنبيه.
class _AlertsSection extends StatelessWidget {
  const _AlertsSection({
    this.onClientsTap,
    this.onProductsTap,
    this.onSalesTap,
    this.onBackupTap,
  });

  final VoidCallback? onClientsTap;
  final VoidCallback? onProductsTap;
  final VoidCallback? onSalesTap;
  final VoidCallback? onBackupTap;

  @override
  Widget build(BuildContext context) {
    final List<AppAlert> alerts = context.watch<DebtStore>().appAlerts;
    if (alerts.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        SectionHeader(
          title: 'تنبيهات',
          subtitle: 'تحتاج متابعتك اليوم',
          icon: Icons.notifications_active_rounded,
          gradient: AppTheme.overdueGradient,
        ),
        const SizedBox(height: 10),
        for (final AppAlert alert in alerts) ...<Widget>[
          _AlertCard(alert: alert, onTap: () => _open(context, alert.kind)),
          const SizedBox(height: 10),
        ],
        const SizedBox(height: 8),
      ],
    );
  }

  void _open(BuildContext context, String kind) {
    switch (kind) {
      case 'overdue':
        if (onClientsTap != null) {
          onClientsTap!.call();
        } else {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const _ClientsQuickActionPage(),
            ),
          );
        }
      case 'low_stock':
        if (onProductsTap != null) {
          onProductsTap!.call();
        } else {
          Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const ProductsScreen()),
          );
        }
      case 'zatca':
        if (onSalesTap != null) {
          onSalesTap!.call();
        } else {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: SalesScreen()),
            ),
          );
        }
      case 'pre_orders':
        Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => const PreOrdersScreen()),
        );
      case 'backup':
        if (onBackupTap != null) {
          onBackupTap!.call();
        } else {
          Navigator.push(
            context,
            MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
          );
        }
      default:
        break;
    }
  }
}

class _AlertCard extends StatelessWidget {
  const _AlertCard({required this.alert, required this.onTap});

  final AppAlert alert;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final (Color color, IconData icon) = switch (alert.kind) {
      'overdue' => (AppTheme.ruby, Icons.schedule_rounded),
      'low_stock' => (const Color(0xFFEA580C), Icons.inventory_2_rounded),
      'zatca' => (AppTheme.goldDeep, Icons.cloud_upload_rounded),
      'backup' => (AppTheme.royalBlue, Icons.cloud_sync_rounded),
      'pre_orders' => (AppTheme.emeraldRich, Icons.event_note_rounded),
      _ => (AppTheme.emeraldRich, Icons.notifications_rounded),
    };
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.98,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.goldBright.withValues(alpha: 0.7),
                ),
              ),
              child: PressBounce(
                child: PressBounce(
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    alert.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: scheme.onSurface,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  if (alert.message.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      alert.message,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (alert.count > 0) ...<Widget>[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '${alert.count}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_left_rounded,
              color: scheme.onSurfaceVariant,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
