import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../common/formatters.dart';

/// شاشة المصروفات والموردين: تبويبان، ملخص يومي، بحث،
/// إضافة/تعديل/حذف للمصروفات والموردين.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  String _expenseQuery = '';
  String _supplierQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final bool onExpensesTab = _tabController.index == 0;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'المصروفات والموردين',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppTheme.emeraldRich,
          unselectedLabelColor: AppTheme.textSecondary,
          indicatorColor: AppTheme.gold,
          indicatorWeight: 3,
          labelStyle: const TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w800,
          ),
          tabs: const <Widget>[
            Tab(
              icon: Icon(Icons.receipt_long_rounded, size: 19),
              text: 'المصروفات',
            ),
            Tab(
              icon: Icon(Icons.local_shipping_rounded, size: 19),
              text: 'الموردين',
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => onExpensesTab
            ? _showExpenseForm(context)
            : _showSupplierForm(context),
        backgroundColor: AppTheme.emeraldRich,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: Text(
          onExpensesTab ? 'إضافة مصروف' : 'إضافة مورد',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: <Widget>[
          _ExpensesTab(
            store: store,
            query: _expenseQuery,
            onQueryChanged: (String v) => setState(() => _expenseQuery = v),
            onEdit: (ExpenseEntry e) => _showExpenseForm(context, existing: e),
            onDelete: (ExpenseEntry e) => _confirmDeleteExpense(context, e),
          ),
          _SuppliersTab(
            store: store,
            query: _supplierQuery,
            onQueryChanged: (String v) => setState(() => _supplierQuery = v),
            onEdit: (Supplier s) => _showSupplierForm(context, existing: s),
            onDelete: (Supplier s) => _confirmDeleteSupplier(context, s),
          ),
        ],
      ),
    );
  }

  Future<void> _showExpenseForm(
    BuildContext context, {
    ExpenseEntry? existing,
  }) async {
    final DebtStore store = context.read<DebtStore>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) =>
          ChangeNotifierProvider<DebtStore>.value(
            value: store,
            child: _ExpenseForm(existing: existing),
          ),
    );
  }

  Future<void> _showSupplierForm(
    BuildContext context, {
    Supplier? existing,
  }) async {
    final DebtStore store = context.read<DebtStore>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) =>
          ChangeNotifierProvider<DebtStore>.value(
            value: store,
            child: _SupplierForm(existing: existing),
          ),
    );
  }

  Future<void> _confirmDeleteExpense(
    BuildContext context,
    ExpenseEntry entry,
  ) async {
    final bool? ok = await _confirmDialog(
      context,
      title: 'حذف المصروف؟',
      body:
          'سيتم حذف «${entry.category}» بمبلغ ${formatCurrency(entry.amount)} نهائيًا.',
    );
    if (ok == true && context.mounted) {
      await context.read<DebtStore>().deleteExpense(entry.id);
    }
  }

  Future<void> _confirmDeleteSupplier(
    BuildContext context,
    Supplier supplier,
  ) async {
    final bool? ok = await _confirmDialog(
      context,
      title: 'حذف المورد؟',
      body:
          'سيتم حذف المورد «${supplier.name}». المصروفات المسجلة تبقى كما هي.',
    );
    if (ok == true && context.mounted) {
      await context.read<DebtStore>().deleteSupplier(supplier.id);
    }
  }
}

Future<bool?> _confirmDialog(
  BuildContext context, {
  required String title,
  required String body,
}) {
  return showDialog<bool>(
    context: context,
    builder: (BuildContext dialogContext) => AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
      ),
      content: Text(body, style: const TextStyle(fontSize: 13.5, height: 1.6)),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          style: FilledButton.styleFrom(backgroundColor: AppTheme.ruby),
          child: const Text('حذف'),
        ),
      ],
    ),
  );
}

// ---------------------------------------------------------------------------
// تبويب المصروفات
// ---------------------------------------------------------------------------

class _ExpensesTab extends StatelessWidget {
  const _ExpensesTab({
    required this.store,
    required this.query,
    required this.onQueryChanged,
    required this.onEdit,
    required this.onDelete,
  });

  final DebtStore store;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<ExpenseEntry> onEdit;
  final ValueChanged<ExpenseEntry> onDelete;

  @override
  Widget build(BuildContext context) {
    final String q = query.trim();
    final List<ExpenseEntry> items =
        store.expenses.where((ExpenseEntry e) {
            if (q.isEmpty) return true;
            return e.category.contains(q) ||
                e.supplierName.contains(q) ||
                e.note.contains(q);
          }).toList()
          ..sort((ExpenseEntry a, ExpenseEntry b) => b.date.compareTo(a.date));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: _SummaryCard(
                icon: Icons.point_of_sale_rounded,
                label: 'مبيعات اليوم',
                value: store.todaySalesTotal,
                color: AppTheme.emeraldRich,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SummaryCard(
                icon: Icons.receipt_long_rounded,
                label: 'مصروفات اليوم',
                value: store.todayExpensesTotal,
                color: AppTheme.ruby,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _SummaryCard(
                icon: Icons.trending_up_rounded,
                label: 'ربح اليوم',
                value: store.todayProfit,
                color: AppTheme.goldDeep,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        _SearchField(
          hint: 'ابحث بالتصنيف أو المورد أو الملاحظة…',
          onChanged: onQueryChanged,
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          const _EmptyState(
            icon: Icons.receipt_long_rounded,
            text: 'لا توجد مصروفات بعد\nاضغط «إضافة مصروف» لتسجيل أول عملية',
          )
        else
          for (final ExpenseEntry entry in items) ...<Widget>[
            _ExpenseTile(
              entry: entry,
              onTap: () => onEdit(entry),
              onDelete: () => onDelete(entry),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

class _ExpenseTile extends StatelessWidget {
  const _ExpenseTile({
    required this.entry,
    required this.onTap,
    required this.onDelete,
  });

  final ExpenseEntry entry;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final bool isPurchase = entry.type == ExpenseType.purchase;
    final Color color = isPurchase ? AppTheme.emeraldRich : AppTheme.amber;
    final String supplier = entry.supplierName.trim();
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.gold.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  isPurchase
                      ? Icons.shopping_cart_rounded
                      : Icons.payments_rounded,
                  color: color,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      supplier.isEmpty
                          ? entry.category
                          : '${entry.category} • $supplier',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF1F2937),
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${entry.type.label} • ${DateFormat('yyyy/MM/dd').format(entry.date)} • ${entry.paymentLabel}'
                      '${entry.note.trim().isEmpty ? '' : ' • ${entry.note.trim()}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppTheme.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '- ${formatCurrency(entry.amount)}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ruby,
                ),
              ),
              IconButton(
                tooltip: 'حذف',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 20,
                  color: AppTheme.textSecondary,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// تبويب الموردين
// ---------------------------------------------------------------------------

class _SuppliersTab extends StatelessWidget {
  const _SuppliersTab({
    required this.store,
    required this.query,
    required this.onQueryChanged,
    required this.onEdit,
    required this.onDelete,
  });

  final DebtStore store;
  final String query;
  final ValueChanged<String> onQueryChanged;
  final ValueChanged<Supplier> onEdit;
  final ValueChanged<Supplier> onDelete;

  @override
  Widget build(BuildContext context) {
    final String q = query.trim();
    final List<Supplier> items = store.suppliers.where((Supplier s) {
      if (q.isEmpty) return true;
      return s.name.contains(q) || s.phone.contains(q) || s.note.contains(q);
    }).toList()..sort((Supplier a, Supplier b) => a.name.compareTo(b.name));

    double purchasesOf(String supplierId) => store.expenses
        .where(
          (ExpenseEntry e) =>
              e.supplierId == supplierId && e.type == ExpenseType.purchase,
        )
        .fold<double>(0, (double sum, ExpenseEntry e) => sum + e.amount);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
      children: <Widget>[
        _SearchField(
          hint: 'ابحث باسم المورد أو هاتفه…',
          onChanged: onQueryChanged,
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          const _EmptyState(
            icon: Icons.local_shipping_rounded,
            text: 'لا يوجد موردون بعد\nاضغط «إضافة مورد» لتسجيل أول مورد',
          )
        else
          for (final Supplier supplier in items) ...<Widget>[
            Material(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                onTap: () => onEdit(supplier),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.gold.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          gradient: AppTheme.secondaryGradient,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.local_shipping_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              supplier.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              <String>[
                                if (supplier.phone.trim().isNotEmpty)
                                  supplier.phone.trim(),
                                if (supplier.note.trim().isNotEmpty)
                                  supplier.note.trim(),
                              ].join(' • '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppTheme.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          const Text(
                            'مشترياته',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: AppTheme.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            formatCurrency(purchasesOf(supplier.id)),
                            style: const TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.emeraldRich,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        tooltip: 'حذف',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 20,
                          color: AppTheme.textSecondary,
                        ),
                        onPressed: () => onDelete(supplier),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// عناصر مشتركة
// ---------------------------------------------------------------------------

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 20, color: color),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatCurrency(value),
              style: TextStyle(
                fontSize: 14.5,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.hint, required this.onChanged});

  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return TextField(
      onChanged: onChanged,
      style: const TextStyle(fontSize: 13.5),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 12.5),
        prefixIcon: const Icon(Icons.search_rounded, size: 20),
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AppTheme.gold.withValues(alpha: 0.4)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: BorderSide(color: AppTheme.gold.withValues(alpha: 0.4)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: AppTheme.emeraldRich, width: 1.6),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 56),
      child: Column(
        children: <Widget>[
          Icon(icon, size: 52, color: AppTheme.gold),
          const SizedBox(height: 10),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              height: 1.7,
              color: AppTheme.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نموذج مصروف
// ---------------------------------------------------------------------------

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({this.existing});

  final ExpenseEntry? existing;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late ExpenseType _type;
  String? _category;
  String? _supplierId;
  String _paymentMethod = 'cash';
  late DateTime _date;
  bool _saving = false;

  late final TextEditingController _customCategoryController;
  late final TextEditingController _freeSupplierController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  List<String> get _categories =>
      _type == ExpenseType.purchase ? kPurchaseCategories : kExpenseCategories;

  @override
  void initState() {
    super.initState();
    final ExpenseEntry? e = widget.existing;
    _type = e?.type ?? ExpenseType.purchase;
    _category = e?.category;
    _supplierId = e?.supplierId;
    _paymentMethod = e?.paymentMethod ?? 'cash';
    _date = e?.date ?? DateTime.now();
    _customCategoryController = TextEditingController(
      text: (e != null && !_categories.contains(e.category)) ? e.category : '',
    );
    if (e != null && !_categories.contains(e.category)) {
      _category = null;
    }
    _freeSupplierController = TextEditingController(
      text: (e != null && e.supplierId == null) ? e.supplierName : '',
    );
    _amountController = TextEditingController(
      text: e == null
          ? ''
          : (e.amount == e.amount.roundToDouble()
                ? e.amount.toInt().toString()
                : e.amount.toString()),
    );
    _noteController = TextEditingController(text: e?.note ?? '');
  }

  @override
  void dispose() {
    _customCategoryController.dispose();
    _freeSupplierController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  double? _parseAmount(String raw) {
    const String arabicDigits = '٠١٢٣٤٥٦٧٨٩';
    String normalized = raw.trim().replaceAll(',', '.').replaceAll('٬', '');
    for (int i = 0; i < arabicDigits.length; i++) {
      normalized = normalized.replaceAll(arabicDigits[i], '$i');
    }
    return double.tryParse(normalized);
  }

  Future<void> _pickDate() async {
    final DateTime now = DateTime.now();
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 5),
      lastDate: DateTime(now.year + 1),
      helpText: 'اختر التاريخ',
      cancelText: 'إلغاء',
      confirmText: 'تم',
    );
    if (picked != null && mounted) setState(() => _date = picked);
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final String customCategory = _customCategoryController.text.trim();
    final String category = customCategory.isNotEmpty
        ? customCategory
        : (_category ?? '');
    if (category.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('اختر تصنيفًا أو اكتب تصنيفًا جديدًا')),
      );
      return;
    }

    final DebtStore store = context.read<DebtStore>();
    String supplierName = '';
    if (_supplierId != null) {
      for (final Supplier s in store.suppliers) {
        if (s.id == _supplierId) {
          supplierName = s.name;
        }
      }
    } else if (_freeSupplierController.text.trim().isNotEmpty) {
      supplierName = _freeSupplierController.text.trim();
    }

    setState(() => _saving = true);
    try {
      await store.upsertExpense(
        ExpenseEntry(
          id:
              widget.existing?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          type: _type,
          category: category,
          supplierId: _supplierId,
          supplierName: supplierName,
          amount: _parseAmount(_amountController.text) ?? 0,
          date: _date,
          note: _noteController.text.trim(),
          paymentMethod: _paymentMethod,
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ المصروف، حاول مرة أخرى')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final bool editing = widget.existing != null;
    // إن كان المورد المحفوظ محذوفًا، نرجع لخيار «بدون مورد».
    final String? effectiveSupplierId =
        (_supplierId != null &&
            store.suppliers.any((Supplier s) => s.id == _supplierId))
        ? _supplierId
        : null;

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 26),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                editing ? 'تعديل مصروف' : 'إضافة مصروف',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.emeraldDeep,
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<ExpenseType>(
                segments: const <ButtonSegment<ExpenseType>>[
                  ButtonSegment<ExpenseType>(
                    value: ExpenseType.purchase,
                    icon: Icon(Icons.shopping_cart_rounded, size: 17),
                    label: Text('مشتريات'),
                  ),
                  ButtonSegment<ExpenseType>(
                    value: ExpenseType.expense,
                    icon: Icon(Icons.payments_rounded, size: 17),
                    label: Text('مصروف'),
                  ),
                ],
                selected: <ExpenseType>{_type},
                onSelectionChanged: (Set<ExpenseType> selected) {
                  setState(() {
                    _type = selected.first;
                    if (_category != null && !_categories.contains(_category)) {
                      _category = null;
                    }
                  });
                },
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppTheme.emeraldRich,
                  selectedForegroundColor: Colors.white,
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 18),
              const _FieldLabel('التصنيف'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final String category in _categories)
                    ChoiceChip(
                      label: Text(category),
                      selected:
                          _category == category &&
                          _customCategoryController.text.trim().isEmpty,
                      onSelected: (_) => setState(() {
                        _category = category;
                        _customCategoryController.clear();
                      }),
                      selectedColor: AppTheme.emeraldRich,
                      labelStyle: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color:
                            _category == category &&
                                _customCategoryController.text.trim().isEmpty
                            ? Colors.white
                            : AppTheme.emeraldDeep,
                      ),
                      side: BorderSide(
                        color: AppTheme.gold.withValues(alpha: 0.55),
                      ),
                      backgroundColor: Colors.white,
                      showCheckmark: false,
                    ),
                ],
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _customCategoryController,
                style: const TextStyle(fontSize: 13.5),
                decoration: const InputDecoration(
                  labelText: 'أو اكتب تصنيفًا جديدًا',
                  prefixIcon: Icon(Icons.edit_note_rounded, size: 20),
                ),
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String?>(
                initialValue: effectiveSupplierId,
                decoration: const InputDecoration(
                  labelText: 'المورد',
                  prefixIcon: Icon(Icons.local_shipping_rounded, size: 20),
                ),
                items: <DropdownMenuItem<String?>>[
                  const DropdownMenuItem<String?>(
                    value: null,
                    child: Text('بدون مورد'),
                  ),
                  for (final Supplier supplier in store.suppliers)
                    DropdownMenuItem<String?>(
                      value: supplier.id,
                      child: Text(supplier.name),
                    ),
                ],
                onChanged: (String? value) =>
                    setState(() => _supplierId = value),
              ),
              if (effectiveSupplierId == null) ...<Widget>[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _freeSupplierController,
                  style: const TextStyle(fontSize: 13.5),
                  decoration: const InputDecoration(
                    labelText: 'اسم مورد حر (اختياري)',
                    prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Expanded(
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: <TextInputFormatter>[
                        FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9٠-٩.,]'),
                        ),
                      ],
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'المبلغ (ر.س)',
                        prefixIcon: Icon(Icons.attach_money_rounded, size: 20),
                      ),
                      validator: (String? value) {
                        final double? amount = _parseAmount(value ?? '');
                        if (amount == null) return 'أدخل مبلغًا صحيحًا';
                        if (amount <= 0) {
                          return 'المبلغ يجب أن يكون أكبر من صفر';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_month_rounded, size: 18),
                      label: Text(
                        DateFormat('yyyy/MM/dd').format(_date),
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(56),
                        foregroundColor: AppTheme.emeraldRich,
                        side: BorderSide(
                          color: AppTheme.gold.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const _FieldLabel('طريقة الدفع'),
              SegmentedButton<String>(
                segments: const <ButtonSegment<String>>[
                  ButtonSegment<String>(
                    value: 'cash',
                    icon: Icon(Icons.payments_rounded, size: 16),
                    label: Text('كاش'),
                  ),
                  ButtonSegment<String>(
                    value: 'card',
                    icon: Icon(Icons.credit_card_rounded, size: 16),
                    label: Text('شبكة'),
                  ),
                  ButtonSegment<String>(
                    value: 'transfer',
                    icon: Icon(Icons.account_balance_rounded, size: 16),
                    label: Text('تحويل'),
                  ),
                ],
                selected: <String>{_paymentMethod},
                onSelectionChanged: (Set<String> selected) =>
                    setState(() => _paymentMethod = selected.first),
                style: SegmentedButton.styleFrom(
                  selectedBackgroundColor: AppTheme.gold,
                  selectedForegroundColor: AppTheme.emeraldDeep,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteController,
                style: const TextStyle(fontSize: 13.5),
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 19),
                label: Text(editing ? 'حفظ التعديل' : 'إضافة المصروف'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.emeraldRich,
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نموذج مورد
// ---------------------------------------------------------------------------

class _SupplierForm extends StatefulWidget {
  const _SupplierForm({this.existing});

  final Supplier? existing;

  @override
  State<_SupplierForm> createState() => _SupplierFormState();
}

class _SupplierFormState extends State<_SupplierForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _noteController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.existing?.name ?? '');
    _phoneController = TextEditingController(
      text: widget.existing?.phone ?? '',
    );
    _noteController = TextEditingController(text: widget.existing?.note ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _saving = true);
    try {
      await context.read<DebtStore>().upsertSupplier(
        Supplier(
          id:
              widget.existing?.id ??
              DateTime.now().microsecondsSinceEpoch.toString(),
          name: _nameController.text.trim(),
          phone: _phoneController.text.trim(),
          note: _noteController.text.trim(),
          createdAt: widget.existing?.createdAt ?? DateTime.now(),
        ),
      );
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذّر حفظ المورد، حاول مرة أخرى')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool editing = widget.existing != null;
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 26),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Text(
                editing ? 'تعديل مورد' : 'إضافة مورد',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.emeraldDeep,
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _nameController,
                style: const TextStyle(fontSize: 13.5),
                decoration: const InputDecoration(
                  labelText: 'اسم المورد',
                  prefixIcon: Icon(Icons.local_shipping_rounded, size: 20),
                ),
                validator: (String? value) =>
                    (value == null || value.trim().isEmpty)
                    ? 'أدخل اسم المورد'
                    : null,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                style: const TextStyle(fontSize: 13.5),
                decoration: const InputDecoration(
                  labelText: 'الهاتف (اختياري)',
                  prefixIcon: Icon(Icons.phone_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _noteController,
                style: const TextStyle(fontSize: 13.5),
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'ملاحظة (اختياري)',
                  prefixIcon: Icon(Icons.sticky_note_2_outlined, size: 20),
                ),
              ),
              const SizedBox(height: 10),
              FilledButton.icon(
                onPressed: _saving ? null : _save,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.4,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 19),
                label: Text(editing ? 'حفظ التعديل' : 'إضافة المورد'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppTheme.emeraldRich,
                  minimumSize: const Size.fromHeight(52),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 12.5,
          fontWeight: FontWeight.w800,
          color: AppTheme.emeraldDeep,
        ),
      ),
    );
  }
}
