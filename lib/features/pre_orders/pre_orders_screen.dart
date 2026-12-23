import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../common/formatters.dart';
import '../common/premium_widgets.dart';

/// قسم الطلبات المسبقة (v2.9.0): ذبيحة/أصناف ليوم ووقت استلام،
/// عربون ومتبقٍ، حالات، تحويل الجاهز إلى بيع، تأكيد واتساب.
class PreOrdersScreen extends StatefulWidget {
  const PreOrdersScreen({super.key});

  @override
  State<PreOrdersScreen> createState() => _PreOrdersScreenState();
}

enum _DayFilter { all, today, tomorrow }

class _PreOrdersScreenState extends State<PreOrdersScreen> {
  String _query = '';
  _DayFilter _day = _DayFilter.all;
  PreOrderStatus? _status;

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final List<PreOrder> all = store.preOrders;
    final DateTime now = DateTime.now();
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    final String q = _query.trim();
    final List<PreOrder> shown = all.where((PreOrder o) {
      if (_status != null && o.status != _status) return false;
      if (_day == _DayFilter.today && !sameDay(o.pickupAt, now)) return false;
      if (_day == _DayFilter.tomorrow &&
          !sameDay(o.pickupAt, now.add(const Duration(days: 1)))) {
        return false;
      }
      if (q.isEmpty) return true;
      return o.clientName.contains(q) ||
          o.clientPhone.contains(q) ||
          '${o.number}'.contains(q) ||
          o.itemsSummary.contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'الطلبات المسبقة',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showForm(context),
        backgroundColor: AppTheme.emeraldRich,
        foregroundColor: Colors.white,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'طلب مسبق جديد',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
        children: <Widget>[
          _SummaryHeader(store: store),
          const SizedBox(height: 10),
          TextField(
            onChanged: (String v) => setState(() => _query = v),
            decoration: InputDecoration(
              hintText: 'ابحث باسم العميل أو الرقم أو الصنف...',
              prefixIcon: const Icon(Icons.search_rounded),
              filled: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _chip(
                  'الكل',
                  _day == _DayFilter.all,
                  () => setState(() => _day = _DayFilter.all),
                ),
                _chip(
                  'اليوم',
                  _day == _DayFilter.today,
                  () => setState(() => _day = _DayFilter.today),
                ),
                _chip(
                  'غدًا',
                  _day == _DayFilter.tomorrow,
                  () => setState(() => _day = _DayFilter.tomorrow),
                ),
                const SizedBox(width: 8),
                _chip(
                  'كل الحالات',
                  _status == null,
                  () => setState(() => _status = null),
                ),
                for (final PreOrderStatus st in PreOrderStatus.values)
                  _chip(
                    st.label,
                    _status == st,
                    () => setState(() => _status = st),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (shown.isEmpty)
            const LuxeCard(
              padding: EdgeInsets.all(24),
              child: Column(
                children: <Widget>[
                  Icon(
                    Icons.event_note_rounded,
                    size: 44,
                    color: AppTheme.gold,
                  ),
                  SizedBox(height: 10),
                  Text(
                    'لا توجد طلبات مسبقة هنا',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'أضف طلبًا مسبقًا: ذبيحة أو أصناف ليوم الاستلام مع عربون',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12.5),
                  ),
                ],
              ),
            )
          else
            for (int i = 0; i < shown.length; i++) ...<Widget>[
              FadeSlideIn(
                index: i,
                child: _OrderCard(
                  order: shown[i],
                  onTap: () => _showDetails(context, shown[i]),
                  onWhatsApp: () => _shareWhatsApp(context, shown[i]),
                  onEdit: () => _showForm(context, existing: shown[i]),
                  onDelete: () => _confirmDelete(context, shown[i]),
                  onConvert:
                      shown[i].status == PreOrderStatus.ready &&
                          shown[i].convertedSaleId == null
                      ? () => _convertDialog(context, shown[i])
                      : null,
                ),
              ),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 6),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        selectedColor: AppTheme.emeraldRich,
        labelStyle: TextStyle(
          color: selected ? Colors.white : null,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
        visualDensity: VisualDensity.compact,
      ),
    );
  }

  Future<void> _showForm(BuildContext context, {PreOrder? existing}) async {
    final DebtStore store = context.read<DebtStore>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) =>
          ChangeNotifierProvider<DebtStore>.value(
            value: store,
            child: _PreOrderForm(existing: existing),
          ),
    );
  }

  Future<void> _showDetails(BuildContext context, PreOrder order) async {
    final DebtStore store = context.read<DebtStore>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext sheetContext) =>
          ChangeNotifierProvider<DebtStore>.value(
            value: store,
            child: _OrderDetails(orderId: order.id),
          ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, PreOrder order) async {
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => AlertDialog(
        title: const Text('حذف الطلب المسبق؟'),
        content: Text(
          'سيتم حذف طلب #${order.number} لـ ${order.clientName} نهائيًا.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(d, true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.ruby),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<DebtStore>().deletePreOrder(order.id);
    }
  }

  Future<void> _convertDialog(BuildContext context, PreOrder order) async {
    PaymentMethod method = PaymentMethod.cash;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext d) => StatefulBuilder(
        builder: (BuildContext d, StateSetter setLocal) => AlertDialog(
          title: const Text('تحويل الطلب إلى بيع'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text('طلب #${order.number} — ${order.clientName}'),
              const SizedBox(height: 6),
              Text('الإجمالي: ${formatCurrency(order.total)}'),
              Text('العربون المدفوع: ${formatCurrency(order.deposit)}'),
              Text(
                'المتبقي: ${formatCurrency(order.remaining)}',
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const SizedBox(height: 10),
              const Text(
                'طريقة دفع المتبقي:',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: <Widget>[
                  for (final PaymentMethod m in <PaymentMethod>[
                    PaymentMethod.cash,
                    PaymentMethod.card,
                    PaymentMethod.credit,
                  ])
                    ChoiceChip(
                      label: Text(m.labelAr),
                      selected: method == m,
                      onSelected: (_) => setLocal(() => method = m),
                      selectedColor: AppTheme.emeraldRich,
                      labelStyle: TextStyle(
                        color: method == m ? Colors.white : null,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                ],
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.pop(d, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(d, true),
              style: FilledButton.styleFrom(
                backgroundColor: AppTheme.emeraldRich,
              ),
              child: const Text('إنشاء الفاتورة'),
            ),
          ],
        ),
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      final SaleInvoice invoice = await context
          .read<DebtStore>()
          .convertPreOrderToSale(order.id, paymentMethod: method);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('تم إنشاء فاتورة INV-${invoice.number} وخصم العربون ✅'),
        ),
      );
    } on StateError catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _shareWhatsApp(BuildContext context, PreOrder order) async {
    HapticFeedback.lightImpact();
    final DebtStore store = context.read<DebtStore>();
    final String text = order.toShareText(shopName: store.shopSettings.name);
    String phone = order.clientPhone.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (phone.startsWith('00')) phone = phone.substring(2);
    if (phone.startsWith('+')) phone = phone.substring(1);
    if (phone.startsWith('0')) phone = '966${phone.substring(1)}';
    if (phone.length >= 9) {
      final Uri uri = Uri.parse(
        'https://wa.me/$phone?text=${Uri.encodeComponent(text)}',
      );
      final bool launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    }
    await SharePlus.instance.share(
      ShareParams(text: text, subject: 'تأكيد طلب مسبق #${order.number}'),
    );
  }
}

Color statusColor(PreOrderStatus s) {
  switch (s) {
    case PreOrderStatus.newOrder:
      return const Color(0xFF2563EB);
    case PreOrderStatus.preparing:
      return const Color(0xFFD97706);
    case PreOrderStatus.ready:
      return AppTheme.emeraldRich;
    case PreOrderStatus.delivered:
      return const Color(0xFF64748B);
    case PreOrderStatus.cancelled:
      return AppTheme.ruby;
  }
}

String pickupLabel(DateTime t) {
  String two(int v) => v.toString().padLeft(2, '0');
  final int h12 = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final String period = t.hour < 12 ? 'ص' : 'م';
  final DateTime now = DateTime.now();
  final bool today =
      t.year == now.year && t.month == now.month && t.day == now.day;
  final DateTime tom = now.add(const Duration(days: 1));
  final bool tomorrow =
      t.year == tom.year && t.month == tom.month && t.day == tom.day;
  final String day = today
      ? 'اليوم'
      : tomorrow
      ? 'غدًا'
      : '${t.year}/${two(t.month)}/${two(t.day)}';
  return '$day $h12:${two(t.minute)} $period';
}

class _SummaryHeader extends StatelessWidget {
  const _SummaryHeader({required this.store});
  final DebtStore store;

  @override
  Widget build(BuildContext context) {
    final int today = store.todayPreOrders.length;
    final int ready = store.preOrders
        .where((PreOrder o) => o.status == PreOrderStatus.ready)
        .length;
    final double deposits = store.preOrders
        .where((PreOrder o) => o.isActive)
        .fold<double>(0, (double s, PreOrder o) => s + o.deposit);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppTheme.primaryGradient,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.goldBright.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: <Widget>[
          _summaryItem(Icons.event_available_rounded, 'طلبات اليوم', '$today'),
          _summaryItem(Icons.check_circle_rounded, 'جاهزة', '$ready'),
          _summaryItem(
            Icons.payments_rounded,
            'عربونات نشطة',
            formatCurrencyCompact(deposits),
          ),
        ],
      ),
    );
  }

  Widget _summaryItem(IconData icon, String label, String value) {
    return Expanded(
      child: Column(
        children: <Widget>[
          PressBounce(child: Icon(icon, color: AppTheme.goldBright, size: 24)),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.85),
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.onTap,
    required this.onWhatsApp,
    required this.onEdit,
    required this.onDelete,
    required this.onConvert,
  });

  final PreOrder order;
  final VoidCallback onTap;
  final VoidCallback onWhatsApp;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback? onConvert;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color sc = statusColor(order.status);
    return LuxeCard(
      glass: true,
      padding: const EdgeInsets.all(14),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: AppTheme.primaryGradient,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(
                    color: AppTheme.goldBright.withValues(alpha: 0.7),
                  ),
                ),
                child: Text(
                  '${order.number}',
                  style: const TextStyle(
                    color: AppTheme.goldBright,
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      order.clientName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      'الاستلام: ${pickupLabel(order.pickupAt)}'
                      '${order.clientPhone.isEmpty ? '' : ' • ${order.clientPhone}'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: sc.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: sc.withValues(alpha: 0.5)),
                ),
                child: Text(
                  order.status.label,
                  style: TextStyle(
                    color: sc,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            order.itemsSummary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          if (order.cuttingNote.trim().isNotEmpty)
            Text(
              '🔪 ${order.cuttingNote.trim()}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 11.5),
            ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              _moneyChip('الإجمالي', order.total, scheme.onSurface),
              _moneyChip('العربون', order.deposit, AppTheme.emeraldRich),
              _moneyChip('المتبقي', order.remaining, AppTheme.ruby),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              if (onConvert != null) ...<Widget>[
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onConvert,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.emeraldRich,
                      visualDensity: VisualDensity.compact,
                    ),
                    icon: const Icon(Icons.point_of_sale_rounded, size: 17),
                    label: const Text('تحويل لبيع'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              _iconBtn(
                Icons.chat_rounded,
                const Color(0xFF25D366),
                onWhatsApp,
                'واتساب',
              ),
              _iconBtn(Icons.edit_rounded, AppTheme.goldDeep, onEdit, 'تعديل'),
              _iconBtn(
                Icons.delete_outline_rounded,
                AppTheme.ruby,
                onDelete,
                'حذف',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _moneyChip(String label, double value, Color color) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700),
          ),
          Text(
            formatCurrency(value),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontSize: 13,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconBtn(IconData icon, Color color, VoidCallback onTap, String tip) {
    return IconButton(
      tooltip: tip,
      visualDensity: VisualDensity.compact,
      onPressed: onTap,
      icon: PressBounce(child: Icon(icon, color: color, size: 21)),
    );
  }
}

class _OrderDetails extends StatelessWidget {
  const _OrderDetails({required this.orderId});
  final String orderId;

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    PreOrder? order;
    for (final PreOrder o in store.preOrders) {
      if (o.id == orderId) order = o;
    }
    if (order == null) return const SizedBox.shrink();
    final PreOrder o = order;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'طلب مسبق #${o.number} — ${o.clientName}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              'الاستلام: ${pickupLabel(o.pickupAt)}'
              '${o.clientPhone.isEmpty ? '' : ' • ${o.clientPhone}'}',
              style: const TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 10),
            for (final PreOrderItem i in o.items)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.restaurant_rounded,
                      size: 17,
                      color: AppTheme.goldDeep,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${i.name} × ${i.quantity % 1 == 0 ? i.quantity.toInt() : i.quantity} ${i.unit}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(formatCurrency(i.lineTotal)),
                  ],
                ),
              ),
            if (o.cuttingNote.trim().isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text('🔪 ملاحظة التقطيع: ${o.cuttingNote.trim()}'),
            ],
            const Divider(height: 24),
            Text('الإجمالي: ${formatCurrency(o.total)}'),
            Text('العربون المدفوع: ${formatCurrency(o.deposit)}'),
            Text(
              'المتبقي: ${formatCurrency(o.remaining)}',
              style: const TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 10),
            const Text(
              'حالة الطلب:',
              style: TextStyle(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final PreOrderStatus st in PreOrderStatus.values)
                  ChoiceChip(
                    label: Text(st.label),
                    selected: o.status == st,
                    onSelected: (_) =>
                        context.read<DebtStore>().setPreOrderStatus(o.id, st),
                    selectedColor: statusColor(st),
                    labelStyle: TextStyle(
                      color: o.status == st ? Colors.white : null,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// نموذج إضافة/تعديل طلب مسبق
// ---------------------------------------------------------------------------

class _ItemRow {
  _ItemRow({PreOrderItem? item})
    : name = TextEditingController(text: item?.name ?? ''),
      qty = TextEditingController(
        text: item == null
            ? '1'
            : (item.quantity % 1 == 0
                  ? '${item.quantity.toInt()}'
                  : '${item.quantity}'),
      ),
      price = TextEditingController(
        text: item == null || item.price == 0 ? '' : '${item.price}',
      ),
      unit = item?.unit ?? 'حبة',
      productId = item?.productId;

  final TextEditingController name;
  final TextEditingController qty;
  final TextEditingController price;
  String unit;
  String? productId;

  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
  }
}

class _PreOrderForm extends StatefulWidget {
  const _PreOrderForm({this.existing});
  final PreOrder? existing;

  @override
  State<_PreOrderForm> createState() => _PreOrderFormState();
}

class _PreOrderFormState extends State<_PreOrderForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _cutting;
  late final TextEditingController _deposit;
  late DateTime _pickup;
  String? _clientId;
  late PreOrderStatus _status;
  late final List<_ItemRow> _rows;

  static const List<String> _units = <String>[
    'حبة',
    'كجم',
    'ذبيحة',
    'نصف',
    'ربع',
  ];

  @override
  void initState() {
    super.initState();
    final PreOrder? e = widget.existing;
    _name = TextEditingController(text: e?.clientName ?? '');
    _phone = TextEditingController(text: e?.clientPhone ?? '');
    _cutting = TextEditingController(text: e?.cuttingNote ?? '');
    _deposit = TextEditingController(
      text: e == null || e.deposit == 0 ? '' : '${e.deposit}',
    );
    _pickup =
        e?.pickupAt ??
        DateTime.now()
            .add(const Duration(days: 1))
            .copyWith(hour: 12, minute: 0);
    _clientId = e?.clientId;
    _status = e?.status ?? PreOrderStatus.newOrder;
    _rows = (e?.items ?? const <PreOrderItem>[])
        .map((PreOrderItem i) => _ItemRow(item: i))
        .toList();
    if (_rows.isEmpty) _rows.add(_ItemRow());
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _cutting.dispose();
    _deposit.dispose();
    for (final _ItemRow r in _rows) {
      r.dispose();
    }
    super.dispose();
  }

  double get _total {
    double sum = 0;
    for (final _ItemRow r in _rows) {
      final double q = double.tryParse(r.qty.text.trim()) ?? 0;
      final double p = double.tryParse(r.price.text.trim()) ?? 0;
      sum += q * p;
    }
    return sum;
  }

  double get _depositValue => double.tryParse(_deposit.text.trim()) ?? 0;

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final double total = _total;
    final double remaining = (total - _depositValue) < 0
        ? 0
        : total - _depositValue;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          left: 20,
          right: 20,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.existing == null
                      ? 'طلب مسبق جديد'
                      : 'تعديل الطلب #${widget.existing!.number}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 10),
                if (store.clients.isNotEmpty) ...<Widget>[
                  DropdownButtonFormField<String?>(
                    initialValue: _clientId,
                    decoration: const InputDecoration(
                      labelText: 'عميل من العملاء (اختياري)',
                      prefixIcon: Icon(Icons.people_alt_rounded),
                      border: OutlineInputBorder(),
                    ),
                    items: <DropdownMenuItem<String?>>[
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('اسم حر (بدون عميل مسجل)'),
                      ),
                      for (final Client c in store.clients)
                        DropdownMenuItem<String?>(
                          value: c.id,
                          child: Text(c.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (String? id) {
                      setState(() {
                        _clientId = id;
                        if (id != null) {
                          for (final Client c in store.clients) {
                            if (c.id == id) {
                              _name.text = c.name;
                              _phone.text = c.phone;
                            }
                          }
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(
                    labelText: 'اسم العميل *',
                    prefixIcon: Icon(Icons.person_rounded),
                    border: OutlineInputBorder(),
                  ),
                  validator: (String? v) => (v == null || v.trim().isEmpty)
                      ? 'اكتب اسم العميل'
                      : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(
                    labelText: 'رقم الجوال (للواتساب)',
                    prefixIcon: Icon(Icons.phone_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    const Expanded(
                      child: Text(
                        'الأصناف / الذبيحة',
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    if (store.products.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => _pickProduct(store),
                        icon: const Icon(Icons.inventory_2_rounded, size: 17),
                        label: const Text('من المنتجات'),
                      ),
                    TextButton.icon(
                      onPressed: () => setState(() => _rows.add(_ItemRow())),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: const Text('صنف'),
                    ),
                  ],
                ),
                for (int i = 0; i < _rows.length; i++) _itemRow(i),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _cutting,
                  decoration: const InputDecoration(
                    labelText: 'ملاحظة التقطيع (مثال: تقطيع ثلاجة، بدون كبدة)',
                    prefixIcon: Icon(Icons.content_cut_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_month_rounded),
                        label: Text(
                          '${_pickup.year}/${_pickup.month}/${_pickup.day}',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _pickTime,
                        icon: const Icon(Icons.schedule_rounded),
                        label: Text(
                          TimeOfDay.fromDateTime(_pickup).format(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _deposit,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'العربون المدفوع (ر.س)',
                    prefixIcon: Icon(Icons.payments_rounded),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<PreOrderStatus>(
                  initialValue: _status,
                  decoration: const InputDecoration(
                    labelText: 'حالة الطلب',
                    prefixIcon: Icon(Icons.flag_rounded),
                    border: OutlineInputBorder(),
                  ),
                  items: PreOrderStatus.values
                      .map(
                        (PreOrderStatus st) => DropdownMenuItem<PreOrderStatus>(
                          value: st,
                          child: Text(st.label),
                        ),
                      )
                      .toList(),
                  onChanged: (PreOrderStatus? v) {
                    if (v != null) setState(() => _status = v);
                  },
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.emeraldRich.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppTheme.gold.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Text('الإجمالي: ${formatCurrency(total)}'),
                      ),
                      Expanded(
                        child: Text(
                          'المتبقي: ${formatCurrency(remaining)}',
                          style: const TextStyle(fontWeight: FontWeight.w900),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppTheme.emeraldRich,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.save_rounded),
                    label: const Text(
                      'حفظ الطلب',
                      style: TextStyle(fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _itemRow(int i) {
    final _ItemRow r = _rows[i];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            flex: 4,
            child: TextFormField(
              controller: r.name,
              decoration: const InputDecoration(
                labelText: 'الصنف *',
                hintText: 'حاشي / خروف / لحم...',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              validator: (String? v) =>
                  (v == null || v.trim().isEmpty) ? 'اكتب الصنف' : null,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: TextFormField(
              controller: r.qty,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'الكمية',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 2,
            child: DropdownButtonFormField<String>(
              initialValue: _units.contains(r.unit) ? r.unit : 'حبة',
              decoration: const InputDecoration(
                labelText: 'الوحدة',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              items: _units
                  .map(
                    (String u) =>
                        DropdownMenuItem<String>(value: u, child: Text(u)),
                  )
                  .toList(),
              onChanged: (String? v) {
                if (v != null) setState(() => r.unit = v);
              },
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: TextFormField(
              controller: r.price,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              inputFormatters: <TextInputFormatter>[
                FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
              ],
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(
                labelText: 'سعر الوحدة',
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ),
          if (_rows.length > 1)
            IconButton(
              tooltip: 'حذف الصنف',
              onPressed: () => setState(() {
                _rows.removeAt(i).dispose();
              }),
              icon: const Icon(
                Icons.remove_circle_outline_rounded,
                color: AppTheme.ruby,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickProduct(DebtStore store) async {
    final Product? picked = await showModalBottomSheet<Product>(
      context: context,
      builder: (BuildContext sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: <Widget>[
            const ListTile(
              title: Text(
                'اختر منتجًا لإضافته للطلب',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            for (final Product p in store.products)
              ListTile(
                leading: const Icon(
                  Icons.inventory_2_rounded,
                  color: AppTheme.emeraldRich,
                ),
                title: Text(p.name),
                subtitle: Text('${formatCurrency(p.price)} / ${p.unit}'),
                onTap: () => Navigator.pop(sheet, p),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final _ItemRow row = _ItemRow(
        item: PreOrderItem(
          name: picked.name,
          quantity: 1,
          unit: _units.contains(picked.unit) ? picked.unit : 'كجم',
          price: picked.price,
          productId: picked.id,
        ),
      );
      if (_rows.length == 1 && _rows.first.name.text.trim().isEmpty) {
        _rows.first.dispose();
        _rows[0] = row;
      } else {
        _rows.add(row);
      }
    });
  }

  Future<void> _pickDate() async {
    final DateTime? d = await showDatePicker(
      context: context,
      initialDate: _pickup,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (d == null || !mounted) return;
    setState(() {
      _pickup = DateTime(d.year, d.month, d.day, _pickup.hour, _pickup.minute);
    });
  }

  Future<void> _pickTime() async {
    final TimeOfDay? t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_pickup),
    );
    if (t == null || !mounted) return;
    setState(() {
      _pickup = DateTime(
        _pickup.year,
        _pickup.month,
        _pickup.day,
        t.hour,
        t.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final PreOrder? e = widget.existing;
    final PreOrder order = PreOrder(
      id: e?.id ?? 'preorder-${DateTime.now().microsecondsSinceEpoch}',
      number: e?.number ?? 0,
      clientId: _clientId,
      clientName: _name.text.trim(),
      clientPhone: _phone.text.trim(),
      items: _rows
          .map(
            (_ItemRow r) => PreOrderItem(
              name: r.name.text.trim(),
              quantity: double.tryParse(r.qty.text.trim()) ?? 1,
              unit: r.unit,
              price: double.tryParse(r.price.text.trim()) ?? 0,
              productId: r.productId,
            ),
          )
          .toList(),
      cuttingNote: _cutting.text.trim(),
      pickupAt: _pickup,
      deposit: _depositValue,
      status: _status,
      createdAt: e?.createdAt ?? DateTime.now(),
      convertedSaleId: e?.convertedSaleId,
    );
    await context.read<DebtStore>().upsertPreOrder(order);
    if (!mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('تم حفظ الطلب المسبق ✅')));
  }
}
