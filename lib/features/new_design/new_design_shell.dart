import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../auth/auth_screen.dart';
import '../backup/backup_screen.dart';
import '../clients/add_client_screen.dart';
import '../clients/clients_screen.dart';
import '../clients/quick_add_debt_sheet.dart';
import '../closing/daily_closing_screen.dart';
import '../expenses/expenses_screen.dart';
import '../common/home_screen.dart';
import '../common/premium_widgets.dart';
import '../reports/reports_screen.dart';
import '../pre_orders/pre_orders_screen.dart';
import '../products/products_screen.dart';
import '../search/global_search_screen.dart';
import '../sales/sales_screen.dart';
import '../settings/settings_screen.dart';

class NewDesignShell extends StatefulWidget {
  const NewDesignShell({super.key});

  @override
  State<NewDesignShell> createState() => _NewDesignShellState();
}

class _NewDesignShellState extends State<NewDesignShell> {
  static const List<_ShellDestination> _destinations = <_ShellDestination>[
    _ShellDestination(
      icon: Icons.home_outlined,
      activeIcon: Icons.home_rounded,
      label: 'الرئيسية',
      gradient: LinearGradient(
        colors: <Color>[Color(0xFF043B2B), Color(0xFF0A7655), Color(0xFFC9A227)],
      ),
    ),
    _ShellDestination(
      icon: Icons.people_alt_outlined,
      activeIcon: Icons.people_alt_rounded,
      label: 'العملاء',
      gradient: LinearGradient(
        colors: <Color>[Color(0xFF075B4B), Color(0xFF168A73)],
      ),
    ),
    _ShellDestination(
      icon: Icons.point_of_sale_outlined,
      activeIcon: Icons.point_of_sale_rounded,
      label: 'نقطة',
      gradient: LinearGradient(
        colors: <Color>[Color(0xFF064B38), Color(0xFF0A8060), Color(0xFFC9A227)],
      ),
    ),
    _ShellDestination(
      icon: Icons.inventory_2_outlined,
      activeIcon: Icons.inventory_2_rounded,
      label: 'المنتجات',
      gradient: LinearGradient(
        colors: <Color>[Color(0xFF0B6048), Color(0xFF16866A)],
      ),
    ),
    _ShellDestination(
      icon: Icons.insert_chart_outlined_rounded,
      activeIcon: Icons.insert_chart_rounded,
      label: 'التقارير',
      gradient: LinearGradient(
        colors: <Color>[Color(0xFF145B50), Color(0xFF328B78)],
      ),
    ),
    _ShellDestination(
      icon: Icons.tune_rounded,
      activeIcon: Icons.tune_rounded,
      label: 'الإعدادات',
      gradient: LinearGradient(
        colors: <Color>[Color(0xFF173E32), Color(0xFF526B4C)],
      ),
    ),
  ];

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _currentIndex = 0;
  bool _salesShowInvoices = false;
  int _salesNonce = 0;

  void _switchTab(int index) {
    if (_currentIndex == index) return;
    HapticFeedback.selectionClick();
    setState(() => _currentIndex = index);
  }

  void _navigateTo(int index) {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
    _switchTab(index);
  }

  void _openAddClient() {
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    Navigator.push(
      context,
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => const AddClientScreen(),
        transitionsBuilder: (_, Animation<double> a, _, Widget child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 380),
      ),
    ).then((_) {
      if (mounted) setState(() {});
    });
  }

  void _openReports() => _navigateTo(4);

  void _openSales({bool invoices = false}) {
    setState(() {
      _salesShowInvoices = invoices;
      _salesNonce++;
      _currentIndex = 2;
    });
  }

  void _openBackup() {
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const BackupScreen()),
    );
  }

  void _openQuickAddDebtSheet() {
    if (Navigator.of(context).canPop()) Navigator.of(context).pop();
    final DebtStore store = context.read<DebtStore>();
    if (store.clients.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا يوجد عملاء مسجلون. أضف عميلًا أولًا.'),
        ),
      );
      return;
    }
    HapticFeedback.lightImpact();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const QuickAddDebtSheet(),
    );
  }

  void _openCalculator() {
    HapticFeedback.lightImpact();
    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (_) => const _FloatingCalculator(),
    );
  }

  Widget _buildPage(int index) {
    switch (index) {
      case 0:
        return HomeScreen(
          onDrawerTap: () => _scaffoldKey.currentState?.openDrawer(),
          onClientsTap: () => _switchTab(1),
          onReportsTap: _openReports,
          onBackupTap: _openBackup,
          onAddClientTap: _openAddClient,
          onSalesTap: () => _openSales(),
          onProductsTap: () => _switchTab(3),
          onSettingsTap: () => _switchTab(5),
          onInvoicesTap: () => _openSales(invoices: true),
        );
      case 1:
        return ClientsScreen(
          onDrawerTap: () => _scaffoldKey.currentState?.openDrawer(),
        );
      case 2:
        return SalesScreen(
          key: ValueKey<String>('sales-$_salesNonce'),
          onCalculatorTap: _openCalculator,
          initialShowInvoices: _salesShowInvoices,
        );
      case 3:
        return const ProductsScreen();
      case 4:
        return const ReportsScreen();
      case 5:
        return SettingsScreen(
          onDrawerTap: () => _scaffoldKey.currentState?.openDrawer(),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: _ShellDrawer(
        onHomeTap: () => _navigateTo(0),
        onClientsTap: () => _navigateTo(1),
        onSalesTap: () => _navigateTo(2),
        onProductsTap: () => _navigateTo(3),
        onReportsTap: () => _navigateTo(4),
        onSettingsTap: () => _navigateTo(5),
        onAddDebtTap: _openQuickAddDebtSheet,
        onBackupTap: _openBackup,
        onAddClientTap: _openAddClient,
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: <Widget>[
            if (_currentIndex != 0)
              _ShellHeader(
                destinationLabel: _destinations[_currentIndex].label,
                gradient: _destinations[_currentIndex].gradient,
                onMenuTap: () => _scaffoldKey.currentState?.openDrawer(),
                onCalculatorTap: _openCalculator,
                compact: _currentIndex == 2,
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 280),
                switchInCurve: Curves.easeOut,
                switchOutCurve: Curves.easeIn,
                transitionBuilder: (Widget child, Animation<double> a) {
                  return FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.02),
                        end: Offset.zero,
                      ).animate(a),
                      child: child,
                    ),
                  );
                },
                child: KeyedSubtree(
                  key: ValueKey<int>(_currentIndex),
                  child: _buildPage(_currentIndex),
                ),
              ),
            ),
          ],
        ),
      ),
      // زر «+» يظهر فقط في الرئيسية والعملاء كما طلب المستخدم.
      floatingActionButton: (_currentIndex == 0 || _currentIndex == 1)
          ? _QuickAddFab(
              key: const ValueKey<String>('quick-add-fab'),
              onTap: _openQuickAddDebtSheet,
            )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(
            top: BorderSide(
              color: AppTheme.gold.withValues(alpha: 0.45),
              width: 1.2,
            ),
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 16,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              children: <Widget>[
                for (int i = 0; i < _destinations.length; i++)
                  Expanded(
                    child: _BottomNavItem(
                      destination: _destinations[i],
                      selected: i == _currentIndex,
                      onTap: () => _switchTab(i),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// عنصر الشريط السفلي مثل الصورة المرجعية: أيقونة واسم كامل دون قص
/// (يصغّر النص ليناسب عرضه) وخط أخضر تحت القسم المختار.
class _BottomNavItem extends StatelessWidget {
  const _BottomNavItem({
    required this.destination,
    required this.selected,
    required this.onTap,
  });
  final _ShellDestination destination;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color color = selected
        ? const Color(0xFF07543D)
        : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 5),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              gradient: selected
                  ? const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        Color(0xFFE8F2E8),
                        Color(0xFFFFF9E9),
                      ],
                    )
                  : null,
              borderRadius: BorderRadius.circular(16),
              border: selected
                  ? Border.all(color: AppTheme.gold.withValues(alpha: 0.55))
                  : null,
            ),
            padding: const EdgeInsets.symmetric(vertical: 3, horizontal: 2),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                AnimatedScale(
                  scale: selected ? 1.06 : 1,
                  duration: const Duration(milliseconds: 220),
                  child: Icon(
                    selected ? destination.activeIcon : destination.icon,
                    color: selected ? const Color(0xFF07543D) : color,
                    size: selected ? 25 : 22,
                  ),
                ),
                const SizedBox(height: 2),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      destination.label,
                      maxLines: 1,
                      softWrap: false,
                      style: TextStyle(
                        color: color,
                        fontSize: 10.5,
                        fontWeight: selected ? FontWeight.w900 : FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  width: selected ? 25 : 8,
                  height: 3,
                  decoration: BoxDecoration(
                    color: selected ? AppTheme.goldDeep : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ShellDestination {
  const _ShellDestination({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.gradient,
  });
  final IconData icon;
  final IconData activeIcon;
  final String label;

  /// لون القسم: يتلوّن به الشريط السفلي ورأس الصفحة عند اختياره.
  final LinearGradient gradient;
  Color get color => gradient.colors.first;
}

class _ShellHeader extends StatelessWidget {
  const _ShellHeader({
    required this.destinationLabel,
    required this.gradient,
    required this.onMenuTap,
    required this.onCalculatorTap,
    this.compact = false,
  });

  final String destinationLabel;

  /// تدرّج القسم الحالي لتلوين زر القائمة والعنوان والصورة.
  final LinearGradient gradient;
  final VoidCallback onMenuTap;
  final VoidCallback onCalculatorTap;

  /// في نقطة البيع: رأس أقصر وبلا زر حاسبة (الحاسبة بجانب البحث داخل الصفحة).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final User? user = context.select<DebtStore, User?>(
      (DebtStore store) => store.currentUser,
    );

    final String greeting = _greeting();
    final String name = (user?.name ?? '').trim().isEmpty
        ? 'بك'
        : (user!.name.split(' ').first);
    final String initials = (user?.name ?? '').trim().isNotEmpty
        ? (user!.name)
              .trim()
              .split(' ')
              .where((String w) => w.isNotEmpty)
              .map((String w) => w[0])
              .take(2)
              .join()
        : 'م';

    return Padding(
      padding: EdgeInsets.fromLTRB(16, compact ? 6 : 12, 16, compact ? 2 : 4),
      child: Row(
        children: <Widget>[
          AnimatedScaleTap(
            onTap: onMenuTap,
            scaleTo: 0.92,
            child: Container(
              width: compact ? 40 : 46,
              height: compact ? 40 : 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: AppTheme.goldBright.withValues(alpha: 0.65),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: gradient.colors.first.withValues(alpha: 0.32),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: const Icon(
                Icons.menu_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                if (!compact)
                  Text(
                    '$greeting، $name',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                if (!compact) const SizedBox(height: 2),
                ShaderMask(
                  shaderCallback: (Rect r) => gradient.createShader(r),
                  child: Text(
                    destinationLabel,
                    style: TextStyle(
                      fontSize: compact ? 18 : 20,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (!compact)
            AnimatedScaleTap(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const GlobalSearchScreen(),
                ),
              ),
              scaleTo: 0.92,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: PressBounce(
                  child: Icon(
                    Icons.search_rounded,
                    color: scheme.onSurface,
                    size: 22,
                  ),
                ),
              ),
            ),
          if (!compact) const SizedBox(width: 8),
          if (!compact)
            AnimatedScaleTap(
              onTap: onCalculatorTap,
              scaleTo: 0.92,
              child: Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Icon(
                  Icons.calculate_outlined,
                  color: scheme.onSurface,
                  size: 22,
                ),
              ),
            ),
          if (!compact) const SizedBox(width: 8),
          _AvatarTile(
            initials: initials,
            imagePath: user?.profileImagePath,
            gradient: gradient,
          ),
        ],
      ),
    );
  }

  static String _greeting() {
    final int h = DateTime.now().hour;
    if (h >= 5 && h < 12) return 'صباح الخير';
    if (h >= 12 && h < 17) return 'مرحبًا';
    if (h >= 17 && h < 22) return 'مساء الخير';
    return 'مرحبًا';
  }
}

class _AvatarTile extends StatelessWidget {
  const _AvatarTile({
    required this.initials,
    required this.imagePath,
    required this.gradient,
  });

  final String initials;
  final String? imagePath;
  final Gradient gradient;

  @override
  Widget build(BuildContext context) {
    final bool hasImage = hasValidProfileImage(imagePath);
    final Color seed = (gradient is LinearGradient)
        ? (gradient as LinearGradient).colors.first
        : AppTheme.indigo;

    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(14),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: seed.withValues(alpha: 0.32),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: hasImage
          ? ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Image.file(File(imagePath!), fit: BoxFit.cover),
            )
          : Text(
              initials.toUpperCase(),
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 14,
              ),
            ),
    );
  }
}

class _QuickAddFab extends StatelessWidget {
  const _QuickAddFab({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.92,
      child: Container(
        width: 60,
        height: 60,
        decoration: BoxDecoration(
          gradient: gradients.primary,
          shape: BoxShape.circle,
          border: Border.all(
            color: AppTheme.goldBright.withValues(alpha: 0.8),
            width: 1.4,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: gradients.primary.colors.first.withValues(alpha: 0.45),
              blurRadius: 20,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
      ),
    );
  }
}

class _ShellDrawer extends StatelessWidget {
  const _ShellDrawer({
    required this.onHomeTap,
    required this.onClientsTap,
    required this.onSalesTap,
    required this.onProductsTap,
    required this.onReportsTap,
    required this.onSettingsTap,
    required this.onAddDebtTap,
    required this.onBackupTap,
    required this.onAddClientTap,
  });

  final VoidCallback onHomeTap;
  final VoidCallback onClientsTap;
  final VoidCallback onSalesTap;
  final VoidCallback onProductsTap;
  final VoidCallback onReportsTap;
  final VoidCallback onSettingsTap;
  final VoidCallback onAddDebtTap;
  final VoidCallback onBackupTap;
  final VoidCallback onAddClientTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    final DebtStore store = context.watch<DebtStore>();
    final User? user = store.currentUser;

    final int clientCount = store.clients.length;
    final double total = store.totalDebt;

    return Drawer(
      backgroundColor: scheme.surface,
      child: SafeArea(
        child: Column(
          children: <Widget>[
            // hero
            Container(
              margin: const EdgeInsets.fromLTRB(14, 14, 14, 8),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: gradients.primary,
                borderRadius: BorderRadius.circular(28),
                border: Border.all(
                  color: AppTheme.goldBright.withValues(alpha: 0.75),
                  width: 1.4,
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: AppTheme.indigo.withValues(alpha: 0.32),
                    blurRadius: 22,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.35),
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 28,
                          backgroundColor: Colors.white24,
                          backgroundImage: getValidProfileImage(
                            user?.profileImagePath,
                          ),
                          child: !hasValidProfileImage(user?.profileImagePath)
                              ? const Icon(
                                  Icons.person_rounded,
                                  color: Colors.white,
                                  size: 28,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              user?.name ?? 'مستخدم',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              user?.email ?? user?.username ?? 'إصدار فاخر',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.85),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      AnimatedScaleTap(
                        onTap: () => Navigator.of(context).pop(),
                        scaleTo: 0.9,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.menu_open_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _DrawerStatChip(
                          icon: Icons.people_alt_rounded,
                          label: 'العملاء',
                          value: '$clientCount',
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _DrawerStatChip(
                          icon: Icons.account_balance_rounded,
                          label: 'الإجمالي',
                          value: total
                              .toStringAsFixed(0)
                              .replaceAllMapped(
                                RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
                                (Match m) => '${m[1]},',
                              ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                children: <Widget>[
                  _DrawerNavTile(
                    icon: Icons.dashboard_rounded,
                    title: 'الرئيسية',
                    subtitle: 'لوحة التحكم',
                    gradient: gradients.primary,
                    onTap: onHomeTap,
                  ),
                  _DrawerNavTile(
                    icon: Icons.people_alt_rounded,
                    title: 'العملاء',
                    subtitle: 'قائمة العملاء وإدارتهم',
                    gradient: gradients.clients,
                    badge: '$clientCount',
                    onTap: onClientsTap,
                  ),
                  _DrawerNavTile(
                    icon: Icons.person_add_alt_1_rounded,
                    title: 'إضافة عميل جديد',
                    subtitle: 'تسجيل عميل في الدفتر',
                    gradient: gradients.addClient,
                    onTap: onAddClientTap,
                  ),
                  _DrawerNavTile(
                    icon: Icons.add_circle_rounded,
                    title: 'إضافة مديونية',
                    subtitle: 'تسجيل دين جديد لعميل',
                    gradient: gradients.addClient,
                    onTap: onAddDebtTap,
                  ),
                  _DrawerNavTile(
                    icon: Icons.point_of_sale_rounded,
                    title: 'المبيعات',
                    subtitle: 'بيع جديد وسجل الفواتير',
                    gradient: AppTheme.sectionGradients[2],
                    onTap: onSalesTap,
                  ),
                  _DrawerNavTile(
                    icon: Icons.inventory_2_rounded,
                    title: 'المنتجات',
                    subtitle: 'المنتجات والمخزون والأسعار',
                    gradient: AppTheme.sectionGradients[3],
                    onTap: onProductsTap,
                  ),
                  _DrawerNavTile(
                    icon: Icons.insert_chart_rounded,
                    title: 'التقارير',
                    subtitle: 'تحليل وإحصائيات شاملة',
                    gradient: AppTheme.sectionGradients[4],
                    onTap: onReportsTap,
                  ),
                  _DrawerNavTile(
                    icon: Icons.payments_rounded,
                    title: 'المصروفات والموردين',
                    subtitle: 'مصروفات وربح يومي وموردون',
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFFB45309), Color(0xFFF59E0B)],
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const ExpensesScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerNavTile(
                    icon: Icons.lock_clock_rounded,
                    title: 'الإغلاق اليومي',
                    subtitle: 'ملخص اليوم صورة ونص',
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFF065F46), Color(0xFF0F766E)],
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const DailyClosingScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerNavTile(
                    icon: Icons.event_note_rounded,
                    title: 'الطلبات المسبقة',
                    subtitle: 'ذبيحة وأصناف بعربون واستلام',
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFF065F46), Color(0xFFC9A227)],
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const PreOrdersScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerNavTile(
                    icon: Icons.search_rounded,
                    title: 'بحث سريع',
                    subtitle: 'عميل ومنتج وفاتورة وطلب مسبق',
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFF0F766E), Color(0xFF065F46)],
                    ),
                    onTap: () {
                      Navigator.of(context).pop();
                      Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const GlobalSearchScreen(),
                        ),
                      );
                    },
                  ),
                  _DrawerNavTile(
                    icon: Icons.cloud_sync_rounded,
                    title: 'النسخ الاحتياطي',
                    subtitle: 'حفظ واستعادة البيانات',
                    gradient: gradients.backup,
                    onTap: onBackupTap,
                  ),
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 4,
                    ),
                    child: Text(
                      'إعدادات وأدوات',
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  _DrawerNavTile(
                    icon: Icons.tune_rounded,
                    title: 'الإعدادات',
                    subtitle: 'تخصيص التطبيق والأمان',
                    gradient: const LinearGradient(
                      colors: <Color>[Color(0xFF475569), Color(0xFF1F2937)],
                    ),
                    onTap: onSettingsTap,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: AnimatedScaleTap(
                      scaleTo: 0.97,
                      onTap: () async {
                        final DebtStore store = context.read<DebtStore>();
                        await store.logout();
                        if (!context.mounted) return;
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute<void>(
                            builder: (_) => const LoginScreen(),
                          ),
                          (Route<dynamic> route) => false,
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.error.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: scheme.error.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.logout_rounded,
                              color: scheme.error,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Flexible(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(
                                  'تسجيل الخروج',
                                  maxLines: 1,
                                  style: TextStyle(
                                    color: scheme.error,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: <Color>[AppTheme.goldDeep, AppTheme.gold],
                      ),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: AppTheme.goldBright.withValues(alpha: 0.8),
                      ),
                    ),
                    child: const Text(
                      'v2.16.0',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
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

class _DrawerStatChip extends StatelessWidget {
  const _DrawerStatChip({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: Colors.white, size: 16),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  value,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 14,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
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

class _DrawerNavTile extends StatelessWidget {
  const _DrawerNavTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
    this.badge,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Gradient gradient;
  final String? badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color seed = (gradient is LinearGradient)
        ? (gradient as LinearGradient).colors.first
        : AppTheme.indigo;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.97,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: seed.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                gradient: gradient,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.goldBright.withValues(alpha: 0.55),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: seed.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          title,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (badge != null) ...<Widget>[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: seed,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            badge!,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11,
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_left_rounded, color: scheme.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _FloatingCalculator extends StatefulWidget {
  const _FloatingCalculator();

  @override
  State<_FloatingCalculator> createState() => _FloatingCalculatorState();
}

class _FloatingCalculatorState extends State<_FloatingCalculator> {
  static const String _calcDisplayKey = 'calc_display';
  static const String _calcAccumulatorKey = 'calc_accumulator';
  static const String _calcPendingOpKey = 'calc_pending_op';
  static const String _calcReplaceDisplayKey = 'calc_replace_display';
  static const String _calcLastExpressionKey = 'calc_last_expression';
  static const String _calcJustEvaluatedKey = 'calc_just_evaluated';

  String _display = '0';
  double _accumulator = 0;
  String? _pendingOp;
  bool _replaceDisplay = true;
  String _lastExpression = '';
  bool _justEvaluated = false;

  @override
  void initState() {
    super.initState();
    _loadCalculatorState();
  }

  Future<void> _loadCalculatorState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _display = prefs.getString(_calcDisplayKey) ?? '0';
      _accumulator = prefs.getDouble(_calcAccumulatorKey) ?? 0;
      final String rawPending = prefs.getString(_calcPendingOpKey) ?? '';
      _pendingOp = rawPending.isEmpty ? null : rawPending;
      _replaceDisplay = prefs.getBool(_calcReplaceDisplayKey) ?? true;
      _lastExpression = prefs.getString(_calcLastExpressionKey) ?? '';
      _justEvaluated = prefs.getBool(_calcJustEvaluatedKey) ?? false;
    });
  }

  Future<void> _persistCalculatorState() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_calcDisplayKey, _display);
    await prefs.setDouble(_calcAccumulatorKey, _accumulator);
    await prefs.setString(_calcPendingOpKey, _pendingOp ?? '');
    await prefs.setBool(_calcReplaceDisplayKey, _replaceDisplay);
    await prefs.setString(_calcLastExpressionKey, _lastExpression);
    await prefs.setBool(_calcJustEvaluatedKey, _justEvaluated);
  }

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toStringAsFixed(0);
    }
    return value
        .toStringAsFixed(10)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  double _displayValue() => double.tryParse(_display) ?? 0;

  String _displayOp(String? op) {
    switch (op) {
      case 'x':
        return '×';
      default:
        return op ?? '';
    }
  }

  String _expressionText() {
    if (_pendingOp == null) return '';
    final String left = _formatNumber(_accumulator);
    final String op = _displayOp(_pendingOp);
    if (_replaceDisplay) return '\u200E$left $op\u200E';
    return '\u200E$left $op ${_formatNumber(_displayValue())}\u200E';
  }

  String _previewResultText() {
    if (_pendingOp == null || _replaceDisplay) return '';
    final double current = _displayValue();
    double result = _accumulator;
    switch (_pendingOp) {
      case '+':
        result += current;
        break;
      case '-':
        result -= current;
        break;
      case 'x':
        result *= current;
        break;
      case '/':
        result = current == 0 ? 0 : result / current;
        break;
    }
    return _formatNumber(result);
  }

  void _inputDigit(String digit) {
    setState(() {
      if (_replaceDisplay) {
        _display = digit;
        _replaceDisplay = false;
        _justEvaluated = false;
        return;
      }
      _display = _display == '0' ? digit : _display + digit;
      _justEvaluated = false;
    });
    _persistCalculatorState();
  }

  void _inputDot() {
    setState(() {
      if (_replaceDisplay) {
        _display = '0.';
        _replaceDisplay = false;
        _justEvaluated = false;
        return;
      }
      if (!_display.contains('.')) _display += '.';
      _justEvaluated = false;
    });
    _persistCalculatorState();
  }

  void _clearAll() {
    setState(() {
      _display = '0';
      _accumulator = 0;
      _pendingOp = null;
      _replaceDisplay = true;
      _lastExpression = '';
      _justEvaluated = false;
    });
    _persistCalculatorState();
  }

  void _toggleSign() {
    setState(() {
      if (_display == '0') return;
      _display = _display.startsWith('-')
          ? _display.substring(1)
          : '-$_display';
    });
    _persistCalculatorState();
  }

  void _percent() {
    setState(() {
      final double value = _displayValue() / 100;
      _display = _formatNumber(value);
      _replaceDisplay = true;
    });
    _persistCalculatorState();
  }

  void _backspace() {
    setState(() {
      if (_replaceDisplay) return;
      if (_display.length <= 1 ||
          (_display.length == 2 && _display.startsWith('-'))) {
        _display = '0';
      } else {
        _display = _display.substring(0, _display.length - 1);
      }
    });
    _persistCalculatorState();
  }

  void _applyPending(double current) {
    if (_pendingOp == null) {
      _accumulator = current;
      return;
    }
    switch (_pendingOp) {
      case '+':
        _accumulator += current;
        break;
      case '-':
        _accumulator -= current;
        break;
      case 'x':
        _accumulator *= current;
        break;
      case '/':
        _accumulator = current == 0 ? 0 : _accumulator / current;
        break;
    }
  }

  void _operator(String op) {
    setState(() {
      final double current = _displayValue();
      if (_pendingOp != null && !_replaceDisplay) {
        _applyPending(current);
        _display = _formatNumber(_accumulator);
      } else if (_pendingOp == null) {
        _accumulator = current;
      }
      _pendingOp = op;
      _replaceDisplay = true;
      _justEvaluated = false;
      _lastExpression = '';
    });
    _persistCalculatorState();
  }

  void _equals() {
    setState(() {
      if (_pendingOp == null) return;
      final String left = _formatNumber(_accumulator);
      final String right = _formatNumber(_displayValue());
      final String op = _displayOp(_pendingOp);
      _lastExpression = '\u200E$left $op $right\u200E';

      final double current = _displayValue();
      _applyPending(current);
      _display = _formatNumber(_accumulator);
      _pendingOp = null;
      _replaceDisplay = true;
      _justEvaluated = true;
    });
    _persistCalculatorState();
  }

  Widget _btn({
    required String label,
    required VoidCallback onTap,
    required Color bg,
    required Color fg,
    bool wide = false,
  }) {
    return Expanded(
      flex: wide ? 2 : 1,
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: AnimatedScaleTap(
          onTap: onTap,
          scaleTo: 0.94,
          haptics: false,
          child: Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: Theme.of(
                  context,
                ).colorScheme.outlineVariant.withValues(alpha: 0.3),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    final String primaryText = _justEvaluated
        ? _display
        : (_expressionText().isEmpty ? _display : _expressionText());
    final String secondaryText = _justEvaluated
        ? _lastExpression
        : _previewResultText();

    final Color operatorColor = gradients.primary.colors.first;
    final Color operatorTextColor = Colors.white;
    final Color functionBg = scheme.surfaceContainerHigh;
    final Color functionText = scheme.onSurface;
    final Color numberBg = scheme.surfaceContainerLow;
    final Color numberText = scheme.onSurface;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      backgroundColor: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 10, 10, 16),
              decoration: BoxDecoration(
                gradient: gradients.primary,
                borderRadius: BorderRadius.circular(22),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: operatorColor.withValues(alpha: 0.32),
                    blurRadius: 18,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Text(
                        'الحاسبة',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      AnimatedScaleTap(
                        onTap: () => Navigator.pop(context),
                        scaleTo: 0.9,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: Colors.white,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      primaryText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: _justEvaluated ? 44 : 34,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      secondaryText,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                _btn(
                  label: 'AC',
                  onTap: _clearAll,
                  bg: functionBg,
                  fg: functionText,
                ),
                _btn(
                  label: '+/-',
                  onTap: _toggleSign,
                  bg: functionBg,
                  fg: functionText,
                ),
                _btn(
                  label: '%',
                  onTap: _percent,
                  bg: functionBg,
                  fg: functionText,
                ),
                _btn(
                  label: '/',
                  onTap: () => _operator('/'),
                  bg: operatorColor,
                  fg: operatorTextColor,
                ),
              ],
            ),
            Row(
              children: <Widget>[
                _btn(
                  label: '7',
                  onTap: () => _inputDigit('7'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '8',
                  onTap: () => _inputDigit('8'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '9',
                  onTap: () => _inputDigit('9'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '×',
                  onTap: () => _operator('x'),
                  bg: operatorColor,
                  fg: operatorTextColor,
                ),
              ],
            ),
            Row(
              children: <Widget>[
                _btn(
                  label: '4',
                  onTap: () => _inputDigit('4'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '5',
                  onTap: () => _inputDigit('5'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '6',
                  onTap: () => _inputDigit('6'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '-',
                  onTap: () => _operator('-'),
                  bg: operatorColor,
                  fg: operatorTextColor,
                ),
              ],
            ),
            Row(
              children: <Widget>[
                _btn(
                  label: '1',
                  onTap: () => _inputDigit('1'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '2',
                  onTap: () => _inputDigit('2'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '3',
                  onTap: () => _inputDigit('3'),
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '+',
                  onTap: () => _operator('+'),
                  bg: operatorColor,
                  fg: operatorTextColor,
                ),
              ],
            ),
            Row(
              children: <Widget>[
                _btn(
                  label: '0',
                  onTap: () => _inputDigit('0'),
                  bg: numberBg,
                  fg: numberText,
                  wide: true,
                ),
                _btn(
                  label: '.',
                  onTap: _inputDot,
                  bg: numberBg,
                  fg: numberText,
                ),
                _btn(
                  label: '=',
                  onTap: _equals,
                  bg: gradients.secondary.colors.first,
                  fg: Colors.white,
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: SizedBox(
                width: double.infinity,
                child: TextButton.icon(
                  onPressed: _backspace,
                  icon: Icon(
                    Icons.backspace_outlined,
                    color: scheme.onSurfaceVariant,
                  ),
                  label: Text(
                    'حذف',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

bool hasValidProfileImage(String? path) {
  if (path == null || path.isEmpty) return false;
  try {
    return File(path).existsSync();
  } catch (_) {
    return false;
  }
}

ImageProvider? getValidProfileImage(String? path) {
  if (path == null || path.isEmpty) return null;
  try {
    final File file = File(path);
    if (file.existsSync()) return FileImage(file);
  } catch (_) {
    return null;
  }
  return null;
}
