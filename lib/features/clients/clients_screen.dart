import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../common/formatters.dart';
import '../common/premium_widgets.dart';
import '../common/state_widgets.dart';
import 'add_client_screen.dart';
import 'client_details_screen.dart';

class ClientsScreen extends StatefulWidget {
  const ClientsScreen({super.key, this.onDrawerTap});
  final VoidCallback? onDrawerTap;

  @override
  State<ClientsScreen> createState() => _ClientsScreenState();
}

enum _DebtStateFilter { all, paid, unpaid, overdue }

extension _DebtStateFilterX on _DebtStateFilter {
  String get label {
    switch (this) {
      case _DebtStateFilter.all:
        return 'الكل';
      case _DebtStateFilter.paid:
        return 'مسدد';
      case _DebtStateFilter.unpaid:
        return 'غير مسدد';
      case _DebtStateFilter.overdue:
        return 'متأخر';
    }
  }
}

enum _ClientSort { outstandingDesc, nameAsc, recentDebt }

extension _ClientSortX on _ClientSort {
  String get label {
    switch (this) {
      case _ClientSort.outstandingDesc:
        return 'الأعلى مديونية';
      case _ClientSort.nameAsc:
        return 'الاسم (أ-ي)';
      case _ClientSort.recentDebt:
        return 'الأحدث';
    }
  }
}

class _ClientsScreenState extends State<ClientsScreen> {
  final TextEditingController _searchController = TextEditingController();
  bool _outstandingOnly = false;
  _DebtStateFilter _stateFilter = _DebtStateFilter.all;
  _ClientSort _clientSort = _ClientSort.outstandingDesc;
  DateTimeRange? _dueDateRange;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final List<Client> allClients = context.select<DebtStore, List<Client>>(
      (DebtStore s) => s.clients,
    );
    final String query = _searchController.text.trim().toLowerCase();

    final List<Client> clients = allClients
        .where((Client c) {
          final bool searchHit =
              query.isEmpty ||
              c.name.toLowerCase().contains(query) ||
              c.phone.contains(query);
          final bool outstandingHit =
              !_outstandingOnly || c.outstandingDebt > 0;
          final bool stateHit = _matchesStateFilter(c);
          final bool rangeHit = _matchesDueDateRange(c);
          return searchHit && outstandingHit && stateHit && rangeHit;
        })
        .toList(growable: false);
    final List<Client> sorted = _sorted(clients);

    final int active = allClients
        .where((Client c) => c.outstandingDebt > 0)
        .length;
    final int paid = allClients
        .where((Client c) => c.outstandingDebt <= 0)
        .length;

    return ListView(
      // v2.13.0: بطاقات أعرض (حشوة جانبية أقل) مثل الرئيسية المرتبة.
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 120),
      physics: const BouncingScrollPhysics(),
      children: <Widget>[
        _SearchField(
          controller: _searchController,
          onChanged: (_) => setState(() {}),
          onClear: () {
            _searchController.clear();
            setState(() {});
          },
        ),
        const SizedBox(height: 10),
        _FilterRow(
          totalCount: allClients.length,
          activeCount: active,
          paidCount: paid,
          outstandingOnly: _outstandingOnly,
          onSelectAll: () {
            HapticFeedback.selectionClick();
            setState(() => _outstandingOnly = false);
          },
          onSelectActive: () {
            HapticFeedback.selectionClick();
            setState(() => _outstandingOnly = true);
          },
          onAdvanced: _openAdvancedFilters,
        ),
        const SizedBox(height: 10),
        _ResultsHeader(
          count: sorted.length,
          sort: _clientSort,
          onChangeSort: () => _openSortSheet(),
        ),
        const SizedBox(height: 8),
        if (sorted.isEmpty)
          LuxeCard(
            padding: const EdgeInsets.all(20),
            child: AppEmptyState(
              title: query.isEmpty ? 'لا يوجد عملاء' : 'لا توجد نتائج',
              subtitle: query.isEmpty
                  ? 'ابدأ بإضافة عميل جديد من زر +'
                  : 'جرّب تعديل البحث أو الفلاتر المطبّقة',
              icon: Icons.people_outline_rounded,
              action: query.isEmpty
                  ? FilledButton.icon(
                      onPressed: () => _openAdd(context),
                      icon: const Icon(Icons.person_add_alt_1_rounded),
                      label: const Text('إضافة عميل'),
                    )
                  : null,
            ),
          )
        else
          for (int i = 0; i < sorted.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: FadeSlideIn(
                index: i,
                child: _ClientCard(
                  client: sorted[i],
                  onTap: () => _navigateToDetails(sorted[i]),
                  onEdit: () => _navigateToEdit(sorted[i]),
                  onDelete: () => _confirmDelete(sorted[i]),
                ),
              ),
            ),
      ],
    );
  }

  void _openAdd(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(builder: (_) => const AddClientScreen()),
    );
  }

  void _navigateToDetails(Client client) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => ClientDetailsScreen(clientId: client.id),
        transitionsBuilder: (_, Animation<double> a, _, Widget child) {
          return FadeTransition(
            opacity: a,
            child: ScaleTransition(
              scale: Tween<double>(
                begin: 0.96,
                end: 1.0,
              ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
              child: child,
            ),
          );
        },
        transitionDuration: const Duration(milliseconds: 320),
      ),
    );
  }

  void _navigateToEdit(Client client) {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => AddClientScreen(editingClient: client),
        transitionsBuilder: (_, Animation<double> a, _, Widget child) {
          return SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 1),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutCubic)),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 360),
      ),
    );
  }

  bool _matchesStateFilter(Client client) {
    switch (_stateFilter) {
      case _DebtStateFilter.all:
        return true;
      case _DebtStateFilter.paid:
        return client.outstandingDebt <= 0;
      case _DebtStateFilter.unpaid:
        return client.outstandingDebt > 0;
      case _DebtStateFilter.overdue:
        final DateTime now = DateTime.now();
        return client.debts.any(
          (DebtEntry d) => !d.isPaid && d.dueDate.isBefore(now),
        );
    }
  }

  bool _matchesDueDateRange(Client client) {
    if (_dueDateRange == null) return true;
    final DateTime start = DateTime(
      _dueDateRange!.start.year,
      _dueDateRange!.start.month,
      _dueDateRange!.start.day,
    );
    final DateTime end = DateTime(
      _dueDateRange!.end.year,
      _dueDateRange!.end.month,
      _dueDateRange!.end.day,
      23,
      59,
      59,
    );
    return client.debts.any(
      (DebtEntry d) => !d.dueDate.isBefore(start) && !d.dueDate.isAfter(end),
    );
  }

  List<Client> _sorted(List<Client> clients) {
    final List<Client> list = List<Client>.of(clients);
    switch (_clientSort) {
      case _ClientSort.nameAsc:
        list.sort((Client a, Client b) => a.name.compareTo(b.name));
        return list;
      case _ClientSort.outstandingDesc:
        list.sort(
          (Client a, Client b) =>
              b.outstandingDebt.compareTo(a.outstandingDebt),
        );
        return list;
      case _ClientSort.recentDebt:
        list.sort((Client a, Client b) {
          final DateTime aD = a.debts.isEmpty
              ? DateTime.fromMillisecondsSinceEpoch(0)
              : a.debts
                    .map((DebtEntry d) => d.createdAt)
                    .reduce((DateTime x, DateTime y) => x.isAfter(y) ? x : y);
          final DateTime bD = b.debts.isEmpty
              ? DateTime.fromMillisecondsSinceEpoch(0)
              : b.debts
                    .map((DebtEntry d) => d.createdAt)
                    .reduce((DateTime x, DateTime y) => x.isAfter(y) ? x : y);
          return bD.compareTo(aD);
        });
        return list;
    }
  }

  Future<void> _openSortSheet() async {
    HapticFeedback.lightImpact();
    final _ClientSort? picked = await showModalBottomSheet<_ClientSort>(
      context: context,
      builder: (BuildContext context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 8, 20, 8),
                child: Text(
                  'ترتيب القائمة',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                ),
              ),
              for (final _ClientSort s in _ClientSort.values)
                ListTile(
                  leading: Icon(
                    _clientSort == s
                        ? Icons.check_circle_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: _clientSort == s
                        ? Theme.of(context).colorScheme.primary
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  title: Text(
                    s.label,
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onTap: () => Navigator.pop(context, s),
                ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
    if (picked != null && picked != _clientSort) {
      setState(() => _clientSort = picked);
    }
  }

  Future<void> _openAdvancedFilters() async {
    HapticFeedback.lightImpact();
    DateTimeRange? draftRange = _dueDateRange;
    _DebtStateFilter draftState = _stateFilter;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) {
        final ColorScheme scheme = Theme.of(context).colorScheme;
        return StatefulBuilder(
          builder: (BuildContext context, void Function(void Function()) setSheet) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'فلترة متقدمة',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'حالة المديونية',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _DebtStateFilter.values
                        .map(
                          (_DebtStateFilter v) => LuxeChip(
                            label: v.label,
                            selected: draftState == v,
                            onTap: () => setSheet(() => draftState = v),
                          ),
                        )
                        .toList(growable: false),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'نطاق تاريخ الاستحقاق',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: scheme.outlineVariant),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          Icons.event_rounded,
                          color: scheme.onSurfaceVariant,
                          size: 18,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            draftRange == null
                                ? 'بدون نطاق محدد'
                                : 'من ${draftRange!.start.day}/${draftRange!.start.month} إلى ${draftRange!.end.day}/${draftRange!.end.month}',
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            final DateTimeRange? picked =
                                await showDateRangePicker(
                                  context: context,
                                  firstDate: DateTime(2020),
                                  lastDate: DateTime(2100),
                                  initialDateRange: draftRange,
                                );
                            if (picked != null) {
                              setSheet(() => draftRange = picked);
                            }
                          },
                          child: const Text('اختيار'),
                        ),
                        if (draftRange != null)
                          IconButton(
                            tooltip: 'إزالة النطاق',
                            onPressed: () => setSheet(() => draftRange = null),
                            icon: const Icon(Icons.close_rounded),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              _stateFilter = _DebtStateFilter.all;
                              _clientSort = _ClientSort.outstandingDesc;
                              _dueDateRange = null;
                            });
                            Navigator.pop(context);
                          },
                          child: const Text('إعادة تعيين'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            setState(() {
                              _stateFilter = draftState;
                              _dueDateRange = draftRange;
                            });
                            Navigator.pop(context);
                          },
                          child: const Text('تطبيق'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDelete(Client client) async {
    HapticFeedback.mediumImpact();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        icon: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.error.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.delete_rounded, color: scheme.error),
        ),
        title: const Text('حذف العميل؟'),
        content: Text(
          'سيتم حذف "${client.name}" مع كل البيانات والمديونيات المرتبطة به. لا يمكن التراجع عن هذا الإجراء.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (!mounted || ok != true) return;
    HapticFeedback.heavyImpact();
    context.read<DebtStore>().deleteClient(client.id);
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.gold.withValues(alpha: 0.45)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        decoration: InputDecoration(
          hintText: 'بحث بالاسم أو الرقم',
          hintStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: ShaderMask(
            shaderCallback: (Rect r) => gradients.primary.createShader(r),
            child: const Icon(
              Icons.search_rounded,
              color: Colors.white,
              size: 22,
            ),
          ),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                  onPressed: onClear,
                )
              : null,
          filled: false,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 16,
          ),
        ),
      ),
    );
  }
}

class _FilterRow extends StatelessWidget {
  const _FilterRow({
    required this.totalCount,
    required this.activeCount,
    required this.paidCount,
    required this.outstandingOnly,
    required this.onSelectAll,
    required this.onSelectActive,
    required this.onAdvanced,
  });

  final int totalCount;
  final int activeCount;
  final int paidCount;
  final bool outstandingOnly;
  final VoidCallback onSelectAll;
  final VoidCallback onSelectActive;
  final VoidCallback onAdvanced;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                LuxeChip(
                  label: 'الكل',
                  count: totalCount,
                  selected: !outstandingOnly,
                  onTap: onSelectAll,
                  icon: Icons.people_alt_rounded,
                ),
                const SizedBox(width: 8),
                LuxeChip(
                  label: 'مديونيات نشطة',
                  count: activeCount,
                  selected: outstandingOnly,
                  onTap: onSelectActive,
                  icon: Icons.pending_actions_rounded,
                ),
                const SizedBox(width: 8),
                LuxeChip(
                  label: 'مسددون',
                  count: paidCount,
                  selected: false,
                  onTap: onSelectAll,
                  icon: Icons.check_circle_rounded,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        AnimatedScaleTap(
          onTap: onAdvanced,
          scaleTo: 0.92,
          child: Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: scheme.primary.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.primary.withValues(alpha: 0.20)),
            ),
            child: Icon(Icons.tune_rounded, color: scheme.primary, size: 22),
          ),
        ),
      ],
    );
  }
}

class _ResultsHeader extends StatelessWidget {
  const _ResultsHeader({
    required this.count,
    required this.sort,
    required this.onChangeSort,
  });

  final int count;
  final _ClientSort sort;
  final VoidCallback onChangeSort;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Expanded(
          child: FitText(
            '$count نتيجة',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Flexible(
          child: AnimatedScaleTap(
            onTap: onChangeSort,
            scaleTo: 0.96,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.sort_rounded, color: scheme.primary, size: 16),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FitText(
                      sort.label,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({
    required this.client,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  final Client client;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  Color _statusColor() {
    if (client.outstandingDebt <= 0) return AppTheme.emerald;
    if (client.paidDebt > 0) return AppTheme.amber;
    return AppTheme.ruby;
  }

  String _statusText() {
    if (client.outstandingDebt <= 0) return 'مسدد بالكامل';
    if (client.paidDebt > 0) return 'سداد جزئي';
    return 'متبقي كاملًا';
  }

  bool get _isOverdue =>
      client.outstandingDebt > 0 &&
      client.debts.any(
        (DebtEntry d) => !d.isPaid && d.dueDate.isBefore(DateTime.now()),
      );

  Gradient _statusGradient(AppGradients g) {
    if (client.outstandingDebt <= 0) return g.paidStatus;
    if (client.paidDebt > 0) return g.partialStatus;
    return g.overdueStatus;
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    final Color statusColor = _statusColor();
    final Gradient statusGradient = _statusGradient(gradients);

    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.98,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: _isOverdue
                ? AppTheme.ruby.withValues(alpha: 0.55)
                : AppTheme.gold.withValues(alpha: 0.4),
            width: _isOverdue ? 1.3 : 1,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: statusColor.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: statusGradient,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppTheme.goldBright.withValues(alpha: 0.7),
                        width: 1.2,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: statusColor.withValues(alpha: 0.32),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Text(
                      client.name.isNotEmpty ? client.name[0] : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 22,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        // الاسم كامل دائمًا: يصغّر نفسه بدل القص بنقاط.
                        FitText(
                          client.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.phone_iphone_rounded,
                              size: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: FitText(
                                client.phone.isEmpty ? '—' : client.phone,
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: statusColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(
                                  color: statusColor.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: <Widget>[
                                  Icon(
                                    client.outstandingDebt <= 0
                                        ? Icons.check_circle_rounded
                                        : Icons.schedule_rounded,
                                    color: statusColor,
                                    size: 12,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: FitText(
                                      _statusText(),
                                      style: TextStyle(
                                        color: statusColor,
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (_isOverdue)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  gradient: gradients.overdueStatus,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: AppTheme.goldBright.withValues(
                                      alpha: 0.7,
                                    ),
                                  ),
                                ),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: <Widget>[
                                    Icon(
                                      Icons.warning_amber_rounded,
                                      color: Colors.white,
                                      size: 13,
                                    ),
                                    SizedBox(width: 4),
                                    Flexible(
                                      child: FitText(
                                        'متأخر',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 98,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        FitText(
                          'المتبقي',
                          alignment: AlignmentDirectional.centerEnd,
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: statusColor.withValues(alpha: 0.3),
                            ),
                          ),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: currencyText(
                              client.outstandingDebt,
                              symbolColor: statusColor,
                              symbolSize: 11,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            AnimatedScaleTap(
                              onTap: onEdit,
                              scaleTo: 0.9,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: scheme.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.edit_rounded,
                                  size: 16,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            AnimatedScaleTap(
                              onTap: onDelete,
                              scaleTo: 0.9,
                              child: Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: scheme.error.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  Icons.delete_rounded,
                                  size: 16,
                                  color: scheme.error,
                                ),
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
            // bottom info strip
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Row(
                children: <Widget>[
                  _MetaPill(
                    icon: Icons.summarize_rounded,
                    label: 'الإجمالي',
                    valueWidget: currencyText(
                      client.totalDebt,
                      symbolColor: scheme.onSurfaceVariant,
                      symbolSize: 10,
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _MetaPill(
                    icon: Icons.check_circle_rounded,
                    label: 'المدفوع',
                    valueWidget: currencyText(
                      client.paidDebt,
                      symbolColor: AppTheme.emerald,
                      symbolSize: 10,
                      style: const TextStyle(
                        color: AppTheme.emerald,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _MetaPill(
                    icon: Icons.receipt_long_rounded,
                    label: 'العدد',
                    valueWidget: Text(
                      '${client.debts.length}',
                      style: TextStyle(
                        color: scheme.onSurface,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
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

class _MetaPill extends StatelessWidget {
  const _MetaPill({
    required this.icon,
    required this.label,
    required this.valueWidget,
  });

  final IconData icon;
  final String label;
  final Widget valueWidget;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Icon(icon, size: 12, color: scheme.onSurfaceVariant),
                const SizedBox(width: 4),
                Expanded(
                  child: FitText(
                    label,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: valueWidget,
            ),
          ],
        ),
      ),
    );
  }
}
