import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../../core/services/invoice_qr.dart';
import '../../core/services/zatca_service.dart';
import '../common/formatters.dart';
import '../common/premium_widgets.dart';
import '../products/products_screen.dart';
import '../scanner/barcode_scanner_screen.dart';
import '../shop/shop_zatca_screen.dart';

String _money(double v) => '${v.toStringAsFixed(2)} ر.س';
String _qty(double v) =>
    v == v.roundToDouble() ? v.toInt().toString() : v.toString();
double _num(String v) =>
    double.tryParse(
      v
          .replaceAll('٫', '.')
          .replaceAll(',', '.')
          .replaceAllMapped(
            RegExp(r'[٠-٩]'),
            (Match m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}',
          )
          .trim(),
    ) ??
    0;

/// كمية الوزن من مبلغ البيع: 200 ريال ÷ 50/كجم = 4 كجم (3 خانات).
double quantityForAmount(double amount, double pricePerKg) {
  if (amount <= 0 || pricePerKg <= 0) return 0;
  return ((amount / pricePerKg) * 1000).round() / 1000;
}

/// مبلغ كمية وزن بسعر الكيلو، بنفس تقريب بنود الفاتورة.
double amountForQuantity(double quantity, double pricePerKg) {
  if (quantity <= 0 || pricePerKg <= 0) return 0;
  return minorToMoney(
    SaleItem(name: '', quantity: quantity, price: pricePerKg).lineTotalMinor,
  );
}

String saleInvoiceText(SaleInvoice s) {
  final StringBuffer b = StringBuffer()
    ..writeln('فاتورة مبيعات INV-${s.number}')
    ..writeln(
      'التاريخ: ${DateFormat('yyyy/MM/dd hh:mm a').format(s.createdAt)}',
    )
    ..writeln('العميل: ${s.clientName}')
    ..writeln('طريقة الدفع: ${s.paymentMethod.labelAr}')
    ..writeln('----------------');
  for (final SaleItem i in s.items) {
    b.writeln(
      '${i.name} × ${_qty(i.quantity)} ${i.unit} بسعر ${_money(i.price)} = ${_money(i.lineTotal)}',
    );
  }
  b
    ..writeln('----------------')
    ..writeln('المجموع (غير شامل الضريبة): ${_money(s.exVat)}')
    ..writeln('ضريبة (15%): ${_money(s.vat)}');
  if (s.discount > 0) b.writeln('الخصم: ${_money(s.discount)}');
  b.writeln('الإجمالي: ${_money(s.total)}');
  return b.toString();
}

/// نقطة بيع: شبكة منتجات ملونة + سلة + إتمام بيع، وسجل الفواتير بتبويب.
/// الحفظ نفسه كما كان (addSale: آجل→دين، مخزون، ZATCA، فاتورة).
class SalesScreen extends StatefulWidget {
  const SalesScreen({
    super.key,
    this.onCalculatorTap,
    this.initialShowInvoices = false,
  });

  /// فتح الحاسبة من زر بجانب البحث أعلى نقطة البيع.
  final VoidCallback? onCalculatorTap;

  /// فتح سجل الفواتير مباشرة (من بطاقة الفواتير في الرئيسية).
  final bool initialShowInvoices;
  @override
  State<SalesScreen> createState() => _SalesScreenState();
}

class _CartLine {
  _CartLine(this.product, this.quantity);
  final Product product;
  double quantity;
  SaleItem toSaleItem() => SaleItem(
    name: product.name,
    quantity: quantity,
    price: product.price,
    productId: product.id,
    unit: product.unit,
    cost: product.cost,
  );
}

/// هوية زمردية-ذهبية موحدة للسلة وحوار الكمية (v2.14.0) — نفس واجهات
/// بقية الصفحات، دون بنفسجي/أزرق/وردي صارخ.
const Color _emDeep = Color(0xFF063F2E);
const Color _emRich = Color(0xFF065F46);
const Color _em = Color(0xFF059669);
const Color _emTeal = Color(0xFF0F766E);
const Color _goldC = Color(0xFFC9A227);
const Color _goldDeepC = Color(0xFF8A6D1F);
const Color _goldLightC = Color(0xFFF3D27A);
const Color _cream = Color(0xFFFFF8E7);
const Color _mintTint = Color(0xFFE7F4EC);
const LinearGradient _emGoldGradient = LinearGradient(
  begin: Alignment.topRight,
  end: Alignment.bottomLeft,
  colors: <Color>[_emDeep, _emRich, _emTeal],
);
const LinearGradient _emGradient = LinearGradient(
  colors: <Color>[_emRich, _em],
);

/// عنوان حقل فوق الإطار (لا يتداخل مع حدود الحقل أبدًا).
Widget _fieldLabel(String label, IconData icon, Color color) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Row(
      children: <Widget>[
        Icon(icon, size: 17, color: color),
        const SizedBox(width: 6),
        Expanded(
          child: FitText(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
        ),
      ],
    ),
  );
}

/// تبويب بالكيلو/بالسعر: المختار بتدرج زمردي وإطار ذهبي ونص أبيض واضح.
Widget _modeTab({
  required String label,
  required IconData icon,
  required bool selected,
  required VoidCallback onTap,
}) {
  return Expanded(
    child: Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          height: 50,
          decoration: BoxDecoration(
            gradient: selected ? _emGradient : null,
            color: selected ? null : _cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? _goldC : _goldC.withValues(alpha: 0.45),
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, size: 19, color: selected ? Colors.white : _emRich),
              const SizedBox(width: 6),
              Flexible(
                child: FitText(
                  label,
                  alignment: Alignment.center,
                  style: TextStyle(
                    color: selected ? Colors.white : _emDeep,
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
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

String _productEmoji(Product p) {
  final String s = '${p.name} ${p.category}';
  if (s.contains('حاشي') || s.contains('جمل')) return '🐪';
  if (s.contains('دجاج') || s.contains('دواجن') || s.contains('صدور')) {
    return '🍗';
  }
  if (s.contains('بهار')) return '🧂';
  if (s.contains('كوارع') || s.contains('عظم')) return '🦴';
  if (s.contains('عجل') || s.contains('بقر')) return '🐄';
  if (s.contains('غنم') || s.contains('خروف')) return '🐑';
  if (s.contains('كبد')) return '🥩';
  if (s.contains('لحم') || s.contains('مفروم') || s.contains('ريش')) {
    return '🥩';
  }
  if (s.contains('سمك')) return '🐟';
  if (s.contains('بيض')) return '🥚';
  if (s.contains('حليب') || s.contains('لبن') || s.contains('جبن')) {
    return '🥛';
  }
  return '🛒';
}

String _categoryEmoji(String c) {
  if (c.contains('لحم') || c.contains('لحوم')) return '🥩';
  if (c.contains('دواجن') || c.contains('دجاج')) return '🐔';
  if (c.contains('مشتق') || c.contains('ألبان')) return '🧀';
  if (c.contains('معجن') || c.contains('مخبز')) return '🥖';
  if (c.contains('مجهز') || c.contains('مجمد')) return '🧊';
  if (c.contains('بهار')) return '🧂';
  if (c.contains('سمك')) return '🐟';
  return '🛒';
}

class _SalesScreenState extends State<SalesScreen> {
  final TextEditingController _search = TextEditingController();
  final TextEditingController _invSearch = TextEditingController();
  String? _category;
  late bool _showInvoices = widget.initialShowInvoices;
  bool _todayOnly = false;
  bool _sending = false;
  final List<_CartLine> _cart = <_CartLine>[];

  @override
  void dispose() {
    _search.dispose();
    _invSearch.dispose();
    super.dispose();
  }

  int get _cartCount => _cart.length;
  int get _cartMinor => _cart.fold<int>(
    0,
    (int s, _CartLine l) => s + l.toSaleItem().lineTotalMinor,
  );

  _CartLine? _lineFor(String productId) {
    for (final _CartLine l in _cart) {
      if (l.product.id == productId) return l;
    }
    return null;
  }

  void _addToCart(Product p, double qty) {
    if (qty <= 0) return;
    setState(() {
      final _CartLine? line = _lineFor(p.id);
      if (line != null) {
        line.quantity = ((line.quantity + qty) * 1000).round() / 1000;
      } else {
        _cart.add(_CartLine(p, qty));
      }
    });
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('أُضيف ${p.name} (${_qty(qty)} ${p.unit}) إلى السلة'),
        duration: const Duration(milliseconds: 900),
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 86),
      ),
    );
  }

  Future<void> _tapProduct(Product p) async {
    if (p.unit == 'كجم') {
      final double? qty = await showModalBottomSheet<double>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => _WeightSheet(product: p),
      );
      if (qty != null && mounted) _addToCart(p, qty);
    } else {
      _addToCart(p, 1);
    }
  }

  void _onSearchSubmitted(String value) {
    final String q = value.trim();
    if (q.isEmpty) return;
    final DebtStore store = context.read<DebtStore>();
    for (final Product p in store.products) {
      if (p.active && p.barcode.isNotEmpty && p.barcode == q) {
        _tapProduct(p);
        _search.clear();
        setState(() {});
        return;
      }
    }
  }

  /// مسح باركود بالكاميرا: يملأ البحث ويضيف المنتج للسلة كالإدخال اليدوي.
  Future<void> _scanBarcode() async {
    final String? code = await Navigator.push<String>(
      context,
      MaterialPageRoute<String>(builder: (_) => const BarcodeScannerScreen()),
    );
    if (!mounted || code == null || code.trim().isEmpty) return;
    final String q = code.trim();
    setState(() => _search.text = q);
    final bool exists = context.read<DebtStore>().products.any(
      (Product p) => p.active && p.barcode.isNotEmpty && p.barcode == q,
    );
    if (!exists) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لا يوجد منتج بهذا الباركود'),
          behavior: SnackBarBehavior.floating,
          margin: EdgeInsets.fromLTRB(16, 0, 16, 86),
        ),
      );
      return;
    }
    _onSearchSubmitted(q);
  }

  Future<void> _openCheckout() async {
    if (_cart.isEmpty) return;
    final bool? saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) => _CartCheckoutScreen(
          cart: _cart,
          onCartChanged: () {
            if (mounted) setState(() {});
          },
        ),
      ),
    );
    if (saved == true && mounted) {
      setState(_cart.clear);
    } else if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    return Column(
      children: <Widget>[
        // صف علوي مدمج: البحث بجانب الآلة الحاسبة في رأس الصفحة.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Row(
            children: <Widget>[
              Expanded(
                child: _showInvoices
                    ? _invoiceSearchField()
                    : _posSearchField(),
              ),
              const SizedBox(width: 8),
              _calculatorButton(),
            ],
          ),
        ),
        // تبويبا نقطة البيع/الفواتير + شرائح التصنيفات في صف واحد قصير.
        SizedBox(
          height: 40,
          child: Row(
            children: <Widget>[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(12, 6, 0, 0),
                child: FittedBox(fit: BoxFit.scaleDown, child: _tabsToggle()),
              ),
              Expanded(
                child: _showInvoices
                    ? const SizedBox.shrink()
                    : _categoryChipsRow(store),
              ),
            ],
          ),
        ),
        Expanded(child: _showInvoices ? _invoicesView(store) : _posView(store)),
        if (!_showInvoices) _cartBar(),
      ],
    );
  }

  Widget _tabsToggle() {
    Widget tab(String label, IconData icon, bool value) {
      final bool selected = _showInvoices == value;
      return InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: () => setState(() => _showInvoices = value),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: selected
                ? const LinearGradient(
                    colors: <Color>[Color(0xFF065F46), Color(0xFF10B981)],
                  )
                : null,
            color: selected ? null : Colors.transparent,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Icon(
                  icon,
                  size: 14,
                  color: selected
                      ? const Color(0xFFF3D27A)
                      : const Color(0xFF475569),
                ),
                const SizedBox(width: 4),
                Text(
                  label,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: selected ? Colors.white : const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: const Color(0xFFE7C873)),
      ),
      padding: const EdgeInsets.all(3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          tab('نقطة البيع', Icons.point_of_sale_rounded, false),
          tab('الفواتير', Icons.receipt_long_rounded, true),
        ],
      ),
    );
  }

  Widget _calculatorButton() {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: widget.onCalculatorTap,
        child: Ink(
          width: 46,
          height: 46,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: <Color>[Color(0xFF063F2E), Color(0xFF059669)],
            ),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFF3D27A), width: 1.2),
          ),
          child: const Center(
            child: Icon(
              Icons.calculate_outlined,
              color: Color(0xFFF3D27A),
              size: 23,
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _searchDecoration(String hint, {Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 14),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      prefixIcon: const Icon(Icons.search_rounded, size: 21),
      suffixIcon: suffix,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: Color(0xFFF0DFA8)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: Color(0xFFF0DFA8)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(999),
        borderSide: const BorderSide(color: Color(0xFF065F46), width: 1.6),
      ),
    );
  }

  Widget _posSearchField() {
    final String q = _search.text.trim();
    return TextField(
      controller: _search,
      onChanged: (_) => setState(() {}),
      onSubmitted: _onSearchSubmitted,
      textInputAction: TextInputAction.search,
      decoration: _searchDecoration(
        'ابحث عن منتج أو باركود',
        suffix: q.isEmpty
            ? IconButton(
                icon: const Icon(Icons.qr_code_scanner_rounded, size: 21),
                tooltip: 'مسح الباركود بالكاميرا',
                onPressed: _scanBarcode,
              )
            : IconButton(
                icon: const Icon(Icons.clear_rounded, size: 20),
                onPressed: () => setState(_search.clear),
              ),
      ),
    );
  }

  Widget _invoiceSearchField() {
    return TextField(
      controller: _invSearch,
      onChanged: (_) => setState(() {}),
      textInputAction: TextInputAction.search,
      decoration: _searchDecoration('ابحث برقم الفاتورة أو العميل'),
    );
  }

  Widget _categoryChipsRow(DebtStore store) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsetsDirectional.fromSTEB(8, 6, 12, 0),
      child: Row(
        children: <Widget>[
          _categoryChip('الكل', _category == null, () {
            setState(() => _category = null);
          }, icon: '🐄'),
          _categoryChip('المفضلة', _category == '__fav__', () {
            setState(() => _category = '__fav__');
          }, icon: '⭐'),
          for (final String c in store.productCategories)
            _categoryChip(c, _category == c, () {
              setState(() => _category = c);
            }, icon: _categoryEmoji(c)),
        ],
      ),
    );
  }

  Widget _cartBar() {
    final bool empty = _cart.isEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 10),
      child: Material(
        borderRadius: BorderRadius.circular(999),
        elevation: empty ? 0 : 6,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: empty ? null : _openCheckout,
          child: Ink(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(999),
              gradient: empty
                  ? null
                  : const LinearGradient(
                      colors: <Color>[
                        Color(0xFF063F2E),
                        Color(0xFF065F46),
                        Color(0xFF059669),
                      ],
                    ),
              color: empty ? const Color(0xFFF1F5F9) : null,
              border: Border.all(
                color: empty
                    ? const Color(0xFFE7C873)
                    : const Color(0xFFF3D27A),
                width: 1.3,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      gradient: empty
                          ? null
                          : const LinearGradient(
                              colors: <Color>[
                                Color(0xFF9A7B1C),
                                Color(0xFFC9A227),
                              ],
                            ),
                      color: empty ? const Color(0xFFE2E8F0) : null,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: empty
                            ? const Color(0xFFE7C873)
                            : const Color(0xFFF3D27A),
                      ),
                    ),
                    child: Icon(
                      Icons.shopping_cart_rounded,
                      size: 18,
                      color: empty ? Colors.blueGrey : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FitText(
                      empty
                          ? 'السلة فارغة — اضغط منتجًا لإضافته'
                          : 'السلة • $_cartCount صنف',
                      style: TextStyle(
                        color: empty ? Colors.blueGrey : Colors.white,
                        fontWeight: FontWeight.w900,
                        fontSize: 15,
                      ),
                    ),
                  ),
                  if (!empty) ...<Widget>[
                    SizedBox(
                      width: 88,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerEnd,
                        child: currencyText(
                          minorToMoney(_cartMinor),
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 17,
                          ),
                          symbolColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    const Flexible(
                      child: FitText(
                        'إتمام البيع',
                        alignment: AlignmentDirectional.centerEnd,
                        style: TextStyle(
                          color: Color(0xFFF3D27A),
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_back_rounded,
                      color: Color(0xFFF3D27A),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _posView(DebtStore store) {
    final String q = _search.text.trim();
    final List<Product> products =
        store.products.where((Product p) {
          if (!p.active) return false;
          if (_category == '__fav__' && !p.favorite) return false;
          if (_category != null &&
              _category != '__fav__' &&
              p.category.trim() != _category) {
            return false;
          }
          if (q.isEmpty) return true;
          return p.name.contains(q) ||
              p.barcode.contains(q) ||
              p.category.contains(q);
        }).toList()..sort((Product a, Product b) {
          if (a.favorite != b.favorite) return a.favorite ? -1 : 1;
          final int c = a.category.compareTo(b.category);
          return c != 0 ? c : a.name.compareTo(b.name);
        });

    return products.isEmpty
        ? _emptyProducts(store)
        : LayoutBuilder(
            builder: (BuildContext ctx, BoxConstraints box) {
              // 3 أعمدة على الجوال حتى تظهر 6 منتجات (صفّان) دون تمرير.
              final int cols = box.maxWidth >= 1000
                  ? 6
                  : box.maxWidth >= 760
                  ? 5
                  : box.maxWidth >= 540
                  ? 4
                  : 3;
              return GridView.builder(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 7,
                  mainAxisSpacing: 8,
                  // أعرض وأقصر من 0.72: تبقى 6 منتجات ظاهرة (صفّان).
                  childAspectRatio: 0.80,
                ),
                itemCount: products.length,
                itemBuilder: (BuildContext ctx, int i) =>
                    FadeSlideIn(index: i, child: _productCard(products[i], i)),
              );
            },
          );
  }

  Widget _categoryChip(
    String label,
    bool selected,
    VoidCallback onTap, {
    String icon = '',
  }) {
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            gradient: selected
                ? const LinearGradient(
                    colors: <Color>[Color(0xFF065F46), Color(0xFF10B981)],
                  )
                : null,
            color: selected ? null : Colors.white,
            border: Border.all(
              color: selected
                  ? const Color(0xFFD4A017)
                  : const Color(0xFFE7C873),
            ),
          ),
          child: SizedBox(
            height: 32,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Center(
                widthFactor: 1,
                child: Text(
                  icon.isEmpty ? label : '$icon $label',
                  maxLines: 1,
                  textScaler: TextScaler.noScaling,
                  style: TextStyle(
                    color: selected ? Colors.white : const Color(0xFF334155),
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                    height: 1.1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _emptyProducts(DebtStore store) {
    final bool noneAtAll = store.products
        .where((Product p) => p.active)
        .isEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Text('🛒', style: TextStyle(fontSize: 54)),
            const SizedBox(height: 10),
            Text(
              noneAtAll
                  ? 'لا توجد منتجات بعد.\nأضف أول منتج لتظهر هنا في نقطة البيع.'
                  : 'لا توجد منتجات مطابقة لبحثك.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const ProductFormScreen(),
                ),
              ),
              icon: const Icon(Icons.add_rounded),
              label: const Text('إضافة منتج'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _productCard(Product p, int index) {
    final _CartLine? line = _lineFor(p.id);
    final bool out = p.stock <= 0;
    final String stockLabel = out
        ? 'نافد'
        : p.isLowStock
        ? 'منخفض'
        : 'متوفر';
    final Color stockColor = out
        ? const Color(0xFFDC2626)
        : p.isLowStock
        ? const Color(0xFFD97706)
        : const Color(0xFF16A34A);
    Uint8List? imageBytes;
    if (p.imageBase64.isNotEmpty) {
      try {
        imageBytes = base64Decode(p.imageBase64);
      } catch (_) {
        imageBytes = null;
      }
    }
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: const Color(0x33063F2E),
      borderRadius: BorderRadius.circular(22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _tapProduct(p),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: const Color(0xFFE7C873), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                key: const ValueKey<String>('product-image-area'),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    if (imageBytes != null)
                      Image.memory(
                        imageBytes,
                        fit: BoxFit.cover,
                        cacheWidth: 640,
                        errorBuilder: (_, _, _) => _cardFallback(p),
                      )
                    else
                      _cardFallback(p),
                    PositionedDirectional(
                      top: 3,
                      start: 3,
                      child: Container(
                        key: const ValueKey<String>('stock-badge'),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: stockColor.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 8,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 2),
                            Text(
                              stockLabel,
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                height: 1.1,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    PositionedDirectional(
                      top: 3,
                      end: 3,
                      child: Tooltip(
                        message: p.favorite
                            ? 'إزالة من المفضلة'
                            : 'إضافة للمفضلة',
                        child: Material(
                          color: Colors.white.withValues(alpha: 0.92),
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () => context
                                .read<DebtStore>()
                                .toggleProductFavorite(p.id),
                            child: SizedBox(
                              key: const ValueKey<String>('fav-star'),
                              width: 20,
                              height: 20,
                              child: Icon(
                                p.favorite
                                    ? Icons.star_rounded
                                    : Icons.star_border_rounded,
                                size: 12,
                                color: p.favorite
                                    ? const Color(0xFFD4A017)
                                    : const Color(0xFF64748B),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (line != null)
                      PositionedDirectional(
                        bottom: 5,
                        start: 5,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF065F46,
                            ).withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: const Color(0xFFF3D27A)),
                          ),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 92),
                            child: FitText(
                              'في السلة: ${_qty(line.quantity)} ${p.unit}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 11.5,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 4, 6, 5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      height: 17,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          p.name,
                          maxLines: 1,
                          softWrap: false,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 11.5,
                            height: 1.1,
                            color: Color(0xFF063F2E),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height: 22,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: currencyText(
                          p.price,
                          style: const TextStyle(
                            color: Color(0xFFDC2626),
                            fontWeight: FontWeight.w900,
                            fontSize: 16,
                          ),
                          symbolColor: const Color(0xFFDC2626),
                          symbolSize: 13,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFBF0D9),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          p.unit == 'كجم' ? '⚖ للكيلو' : 'للحبة',
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            color: Color(0xFF7C4A12),
                            fontSize: 10.5,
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
      ),
    );
  }

  Widget _cardFallback(Product p) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: <Color>[Color(0xFFECFDF5), Color(0xFFFAEFCB)],
        ),
      ),
      alignment: Alignment.center,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(_productEmoji(p), style: const TextStyle(fontSize: 58)),
      ),
    );
  }

  // هوية «سجلّي»: أخضر زمردي وذهبي مثل الشعار.
  static const Color _emerald = Color(0xFF065F46);
  static const Color _emeraldDark = Color(0xFF063F2E);
  static const Color _gold = Color(0xFFC9A227);
  static const Color _goldLight = Color(0xFFF3D27A);

  String _invTime(DateTime d) {
    final int h12 = d.hour % 12 == 0 ? 12 : d.hour % 12;
    final String period = d.hour < 12 ? 'ص' : 'م';
    final String minute = d.minute.toString().padLeft(2, '0');
    return '$h12:$minute $period • ${d.year}/${d.month.toString().padLeft(2, '0')}/${d.day.toString().padLeft(2, '0')}';
  }

  Widget _invoicesView(DebtStore store) {
    final DateTime now = DateTime.now();
    final String q = _invSearch.text.trim();
    final List<SaleInvoice> sales = store.sales.where((SaleInvoice s) {
      if (_todayOnly &&
          !(s.createdAt.year == now.year &&
              s.createdAt.month == now.month &&
              s.createdAt.day == now.day)) {
        return false;
      }
      if (q.isEmpty) return true;
      return s.number.toString().contains(q) ||
          s.clientName.contains(q) ||
          s.items.any((SaleItem i) => i.name.contains(q));
    }).toList();

    return Stack(
      children: <Widget>[
        ListView(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 96),
          children: <Widget>[
            // بطاقتا المبيعات الرئيسيتان: زمردي وذهبي.
            FadeSlideIn(
              index: 0,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _statCard(
                      'مبيعات اليوم',
                      store.salesTotalForDay(now),
                      Icons.trending_up_rounded,
                      const <Color>[_emerald, Color(0xFF10B981)],
                      big: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statCard(
                      'مبيعات الشهر',
                      store.salesTotalForMonth(now),
                      Icons.calendar_month_rounded,
                      const <Color>[Color(0xFF92400E), _gold],
                      big: true,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            // كاش/شبكة/آجل اليوم في بطاقات صغيرة ملونة.
            FadeSlideIn(
              index: 1,
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _statCard(
                      'كاش اليوم',
                      store.salesTotalByMethod(
                        PaymentMethod.cash,
                        todayOnly: true,
                      ),
                      Icons.payments_rounded,
                      const <Color>[Color(0xFF16A34A), Color(0xFF22C55E)],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statCard(
                      'شبكة اليوم',
                      store.salesTotalByMethod(
                        PaymentMethod.card,
                        todayOnly: true,
                      ),
                      Icons.credit_card_rounded,
                      const <Color>[Color(0xFF2563EB), Color(0xFF06B6D4)],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _statCard(
                      'آجل اليوم',
                      store.salesTotalByMethod(
                        PaymentMethod.credit,
                        todayOnly: true,
                      ),
                      Icons.schedule_rounded,
                      const <Color>[Color(0xFFEA580C), Color(0xFFF59E0B)],
                    ),
                  ),
                ],
              ),
            ),
            if (store.zatcaPendingCount > 0 ||
                store.zatcaAttentionCount > 0) ...<Widget>[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
                  ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _goldLight),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.cloud_upload_rounded,
                      color: Color(0xFF92400E),
                      size: 22,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'بانتظار الإرسال للهيئة: ${store.zatcaPendingCount}'
                        '${store.zatcaAttentionCount > 0 ? ' • متابعة: ${store.zatcaAttentionCount}' : ''}',
                        maxLines: 2,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                          color: Color(0xFF78350F),
                        ),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _emerald,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                      onPressed: _sending
                          ? null
                          : () async {
                              final bool? ok = await _confirm(
                                context,
                                'إرسال للهيئة؟',
                                'سيُرسل ${store.zatcaPendingCount} فاتورة معلّقة إلى هيئة الزكاة والضريبة الآن.',
                                'إرسال',
                              );
                              if (ok != true || !context.mounted) return;
                              setState(() => _sending = true);
                              final String? message = await store
                                  .sendPendingToZatca();
                              if (context.mounted) {
                                setState(() => _sending = false);
                                if (message != null) _msg(context, message);
                              }
                            },
                      child: Text(
                        _sending ? 'جارٍ…' : 'إرسال الآن',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                const Icon(
                  Icons.receipt_long_rounded,
                  size: 18,
                  color: _emerald,
                ),
                const SizedBox(width: 6),
                const Flexible(
                  child: FitText(
                    'سجل الفواتير',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: _emeraldDark,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFECFDF5),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: const Color(0xFFA7F3D0)),
                  ),
                  child: Text(
                    '${sales.length}',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w900,
                      color: _emerald,
                    ),
                  ),
                ),
                const Spacer(),
                _filterChip('الكل', !_todayOnly, () {
                  setState(() => _todayOnly = false);
                }),
                const SizedBox(width: 6),
                _filterChip('اليوم', _todayOnly, () {
                  setState(() => _todayOnly = true);
                }),
              ],
            ),
            const SizedBox(height: 10),
            if (sales.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 44),
                child: Column(
                  children: <Widget>[
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          colors: <Color>[_emerald, Color(0xFF10B981)],
                        ),
                      ),
                      child: const Icon(
                        Icons.receipt_long_rounded,
                        color: Colors.white,
                        size: 34,
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'لا توجد فواتير بعد',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: _emeraldDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'أول فاتورة تبيعها تظهر هنا مرتبة',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            for (int i = 0; i < sales.length; i++)
              FadeSlideIn(index: i, child: _invoiceRow(sales[i], store)),
          ],
        ),
        PositionedDirectional(
          end: 14,
          bottom: 14,
          child: Material(
            borderRadius: BorderRadius.circular(999),
            elevation: 6,
            shadowColor: const Color(0x66065F46),
            child: InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const NewSaleScreen()),
              ),
              child: Ink(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(999),
                  gradient: const LinearGradient(
                    colors: <Color>[_emeraldDark, _emerald, Color(0xFF10B981)],
                  ),
                  border: Border.all(color: _goldLight, width: 1.2),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 18, vertical: 13),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.edit_note_rounded,
                        color: _goldLight,
                        size: 21,
                      ),
                      SizedBox(width: 7),
                      Text(
                        'بيع يدوي',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _statCard(
    String label,
    double value,
    IconData icon,
    List<Color> colors, {
    bool big = false,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12, vertical: big ? 12 : 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _goldLight.withValues(alpha: 0.65)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: colors.first.withValues(alpha: 0.28),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: big ? 17 : 15, color: _goldLight),
              const SizedBox(width: 5),
              Expanded(
                child: FitText(
                  label,
                  style: TextStyle(
                    fontSize: big ? 12.5 : 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white.withValues(alpha: 0.92),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(
                    text: value.toStringAsFixed(2),
                    style: TextStyle(
                      fontSize: big ? 19 : 15.5,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                    ),
                  ),
                  const TextSpan(
                    text: ' ر.س',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: _goldLight,
                    ),
                  ),
                ],
              ),
              maxLines: 1,
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(999),
          gradient: selected
              ? const LinearGradient(
                  colors: <Color>[_emerald, Color(0xFF10B981)],
                )
              : null,
          color: selected ? null : Colors.white,
          border: Border.all(color: selected ? _gold : const Color(0xFFD1D5DB)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          child: Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w900,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }

  ({String label, IconData icon, Color fg, Color bg}) _paymentBadge(
    PaymentMethod m,
  ) {
    switch (m) {
      case PaymentMethod.cash:
        return (
          label: 'كاش',
          icon: Icons.payments_rounded,
          fg: const Color(0xFF15803D),
          bg: const Color(0xFFDCFCE7),
        );
      case PaymentMethod.card:
        return (
          label: 'شبكة',
          icon: Icons.credit_card_rounded,
          fg: const Color(0xFF1D4ED8),
          bg: const Color(0xFFDBEAFE),
        );
      case PaymentMethod.credit:
        return (
          label: 'آجل',
          icon: Icons.schedule_rounded,
          fg: const Color(0xFFC2410C),
          bg: const Color(0xFFFFEDD5),
        );
      case PaymentMethod.mixed:
        return (
          label: 'مختلط',
          icon: Icons.call_split_rounded,
          fg: const Color(0xFF7C3AED),
          bg: const Color(0xFFEDE9FE),
        );
    }
  }

  ({String label, IconData icon, Color fg, Color bg})? _zatcaBadge(
    SaleInvoice s,
    DebtStore store,
  ) {
    switch (s.zatcaStatus) {
      case ZatcaStatus.accepted:
        return (
          label: 'أُرسلت للهيئة',
          icon: Icons.verified_rounded,
          fg: const Color(0xFF047857),
          bg: const Color(0xFFD1FAE5),
        );
      case ZatcaStatus.pending:
        final bool overdue = s.isOverdue;
        return (
          label: overdue ? 'لم تُرسل +24 ساعة' : 'بانتظار الهيئة',
          icon: Icons.cloud_upload_rounded,
          fg: overdue ? const Color(0xFFB91C1C) : const Color(0xFF92400E),
          bg: overdue ? const Color(0xFFFEE2E2) : const Color(0xFFFEF3C7),
        );
      case ZatcaStatus.rejected:
        return (
          label: 'رفضتها الهيئة',
          icon: Icons.error_rounded,
          fg: const Color(0xFFB91C1C),
          bg: const Color(0xFFFEE2E2),
        );
      case ZatcaStatus.signError:
        return (
          label: 'تعذر التوقيع',
          icon: Icons.warning_amber_rounded,
          fg: const Color(0xFF92400E),
          bg: const Color(0xFFFEF3C7),
        );
      case ZatcaStatus.none:
        return null;
    }
  }

  Widget _badge(({String label, IconData icon, Color fg, Color bg}) b) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: b.bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(b.icon, size: 12, color: b.fg),
          const SizedBox(width: 3),
          Flexible(
            child: FitText(
              b.label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                color: b.fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _invoiceRow(SaleInvoice s, DebtStore store) {
    final ({String label, IconData icon, Color fg, Color bg})? zatca =
        _zatcaBadge(s, store);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.white,
        elevation: 1.5,
        shadowColor: const Color(0x22063F2E),
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => SaleDetailsScreen(saleId: s.id),
            ),
          ),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFF0DFA8)),
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[_emeraldDark, Color(0xFF10B981)],
                    ),
                  ),
                  child: Text(
                    '${s.number}',
                    style: const TextStyle(
                      color: _goldLight,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFECFDF5),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              'INV-${s.number}',
                              maxLines: 1,
                              softWrap: false,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w900,
                                color: _emerald,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: FitText(
                              s.clientName,
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF1F2937),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      FitText(
                        '${_invTime(s.createdAt)} • ${s.items.length} صنف',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: Color(0xFF64748B),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: <Widget>[
                          _badge(_paymentBadge(s.paymentMethod)),
                          if (zatca != null) _badge(zatca),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  width: 86,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text.rich(
                          TextSpan(
                            children: <InlineSpan>[
                              TextSpan(
                                text: s.total.toStringAsFixed(2),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w900,
                                  color: _emeraldDark,
                                ),
                              ),
                              const TextSpan(
                                text: ' ر.س',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w900,
                                  color: _gold,
                                ),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Icon(
                        Icons.chevron_left_rounded,
                        size: 18,
                        color: Color(0xFFCBD5E1),
                      ),
                    ],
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

/// إدخال منتج وزن بالكيلو أو بالسعر (ريال): 200 ÷ 50 = 4 كجم.
class _WeightSheet extends StatefulWidget {
  const _WeightSheet({required this.product});
  final Product product;
  @override
  State<_WeightSheet> createState() => _WeightSheetState();
}

class _WeightSheetState extends State<_WeightSheet> {
  final TextEditingController _qtyCtrl = TextEditingController(text: '1');
  final TextEditingController _amountCtrl = TextEditingController();
  bool _byPrice = false;

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  double get _quantity => _byPrice
      ? quantityForAmount(_num(_amountCtrl.text), widget.product.price)
      : ((_num(_qtyCtrl.text) * 1000).round() / 1000);

  void _setByPrice(bool v) {
    final double currentQty = _quantity;
    setState(() {
      _byPrice = v;
      if (v && _amountCtrl.text.trim().isEmpty) {
        final double a = amountForQuantity(currentQty, widget.product.price);
        if (a > 0) _amountCtrl.text = _qtyText(a);
      }
      if (!v && currentQty > 0) _qtyCtrl.text = _qtyText(currentQty);
    });
  }

  String _qtyText(double v) =>
      v == v.roundToDouble() ? v.toInt().toString() : v.toString();

  Widget _quickButton({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            height: 46,
            decoration: BoxDecoration(
              gradient: selected ? _emGradient : null,
              color: selected ? null : _mintTint,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected ? _goldC : _em.withValues(alpha: 0.30),
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(icon, size: 17, color: selected ? Colors.white : _emRich),
                const SizedBox(width: 5),
                Flexible(
                  child: FitText(
                    label,
                    alignment: Alignment.center,
                    style: TextStyle(
                      color: selected ? Colors.white : _emDeep,
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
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

  Widget _infoChip(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: FitText(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final Product p = widget.product;
    final double qty = _quantity;
    final double total = amountForQuantity(qty, p.price);
    Uint8List? imageBytes;
    if (p.imageBase64.isNotEmpty) {
      try {
        imageBytes = base64Decode(p.imageBase64);
      } catch (_) {
        imageBytes = null;
      }
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        4,
        14,
        16 + MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Header: product image/icon, name, price and stock in one row.
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: <Color>[_cream, _mintTint],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: _goldC.withValues(alpha: 0.55),
                width: 1.2,
              ),
            ),
            child: Row(
              children: <Widget>[
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: SizedBox(
                    width: 56,
                    height: 56,
                    child: imageBytes != null
                        ? Image.memory(
                            imageBytes,
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: Colors.white,
                              alignment: Alignment.center,
                              child: Text(
                                _productEmoji(p),
                                style: const TextStyle(fontSize: 32),
                              ),
                            ),
                          )
                        : Container(
                            color: Colors.white,
                            alignment: Alignment.center,
                            child: Text(
                              _productEmoji(p),
                              style: const TextStyle(fontSize: 32),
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
                        p.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 19,
                          color: _emDeep,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: <Widget>[
                          _infoChip(
                            Icons.sell_rounded,
                            '${_money(p.price)} / كجم',
                            _goldDeepC,
                          ),
                          _infoChip(
                            Icons.inventory_2_rounded,
                            'المخزون ${_qty(p.stock)} كجم',
                            _emRich,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                  color: _emRich,
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              _modeTab(
                label: 'بالكيلو',
                icon: Icons.scale_rounded,
                selected: !_byPrice,
                onTap: () => _setByPrice(false),
              ),
              const SizedBox(width: 8),
              _modeTab(
                label: 'بالسعر (ريال)',
                icon: Icons.payments_rounded,
                selected: _byPrice,
                onTap: () => _setByPrice(true),
              ),
            ],
          ),
          const SizedBox(height: 13),
          Row(
            children: <Widget>[
              Icon(
                _byPrice ? Icons.payments_rounded : Icons.bolt_rounded,
                size: 19,
                color: _goldC,
              ),
              const SizedBox(width: 6),
              Text(
                _byPrice ? 'مبالغ سريعة' : 'كميات سريعة',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w900,
                  color: _emDeep,
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          if (!_byPrice) ...<Widget>[
            Row(
              children: <Widget>[
                for (final double v in <double>[0.25, 0.5, 1]) ...<Widget>[
                  _quickButton(
                    label: '${_qty(v)} كجم',
                    icon: Icons.scale_rounded,
                    selected: qty == v,
                    onTap: () => setState(() => _qtyCtrl.text = _qty(v)),
                  ),
                  if (v != 1) const SizedBox(width: 8),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                for (final double v in <double>[2, 3, 5]) ...<Widget>[
                  _quickButton(
                    label: '${_qty(v)} كجم',
                    icon: Icons.scale_rounded,
                    selected: qty == v,
                    onTap: () => setState(() => _qtyCtrl.text = _qty(v)),
                  ),
                  if (v != 5) const SizedBox(width: 8),
                ],
              ],
            ),
          ] else
            Row(
              children: <Widget>[
                for (final double v in <double>[50, 100, 200]) ...<Widget>[
                  _quickButton(
                    label: '${_qty(v)} ريال',
                    icon: Icons.payments_rounded,
                    selected: _num(_amountCtrl.text) == v,
                    onTap: () => setState(() => _amountCtrl.text = _qty(v)),
                  ),
                  if (v != 200) const SizedBox(width: 8),
                ],
              ],
            ),
          const SizedBox(height: 10),
          _fieldLabel(
            _byPrice
                ? 'المبلغ بالريال (مثال: 200)'
                : 'الكمية بالكيلو (مثال: 0.75)',
            _byPrice ? Icons.payments_rounded : Icons.scale_rounded,
            _emRich,
          ),
          TextField(
            controller: _byPrice ? _amountCtrl : _qtyCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: _emDeep,
            ),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              prefixIcon: Icon(
                _byPrice ? Icons.payments_rounded : Icons.scale_rounded,
                color: _emRich,
              ),
              suffixText: _byPrice ? 'ريال' : 'كجم',
              suffixStyle: const TextStyle(
                fontWeight: FontWeight.w900,
                color: _goldDeepC,
              ),
              filled: true,
              fillColor: _cream,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _goldC.withValues(alpha: 0.45)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _goldC.withValues(alpha: 0.45)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: _emRich, width: 1.6),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: <Color>[_mintTint, _cream],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _goldC.withValues(alpha: 0.5)),
            ),
            child: Row(
              children: <Widget>[
                const Icon(Icons.shopping_basket_rounded, color: _emRich),
                const SizedBox(width: 8),
                Expanded(
                  child: FitText(
                    qty > 0
                        ? (_byPrice
                              ? 'الكمية المحسوبة: ${_qty(qty)} كجم'
                              : 'الكمية: ${_qty(qty)} كجم')
                        : 'أدخل الكمية أو المبلغ',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 15,
                      color: _emDeep,
                    ),
                  ),
                ),
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerEnd,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          'المجموع ',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: _emDeep,
                          ),
                        ),
                        currencyText(
                          total,
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 21,
                            color: _emRich,
                          ),
                          symbolColor: _goldDeepC,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: qty > 0 ? () => Navigator.pop(context, qty) : null,
              borderRadius: BorderRadius.circular(18),
              child: Ink(
                height: 54,
                decoration: BoxDecoration(
                  gradient: qty > 0
                      ? _emGoldGradient
                      : const LinearGradient(
                          colors: <Color>[Color(0xFF94A3B8), Color(0xFF64748B)],
                        ),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _goldC, width: 1.2),
                  boxShadow: const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x33063F2E),
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(Icons.add_shopping_cart_rounded, color: _goldLightC),
                    SizedBox(width: 9),
                    Flexible(
                      child: FitText(
                        'إضافة إلى السلة',
                        alignment: Alignment.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// تعديل كمية سطر السلة بالكيلو أو بالسعر لمنتجات الوزن.
class _EditQtyDialog extends StatefulWidget {
  const _EditQtyDialog({required this.line});
  final _CartLine line;
  @override
  State<_EditQtyDialog> createState() => _EditQtyDialogState();
}

class _EditQtyDialogState extends State<_EditQtyDialog> {
  late final TextEditingController _ctrl = TextEditingController(
    text: _qty(widget.line.quantity),
  );
  bool _byPrice = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final _CartLine line = widget.line;
    final bool isWeight = line.product.unit == 'كجم';
    final double entered = _num(_ctrl.text);
    final double qty = _byPrice
        ? quantityForAmount(entered, line.product.price)
        : ((entered * 1000).round() / 1000);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: _goldC.withValues(alpha: 0.55)),
      ),
      title: Row(
        children: <Widget>[
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              gradient: _emGradient,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: _goldC.withValues(alpha: 0.7)),
            ),
            child: const Icon(Icons.tune_rounded, color: _goldLightC, size: 20),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: FitText(
              'كمية ${line.product.name}',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w900,
                color: _emDeep,
              ),
            ),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          if (isWeight) ...<Widget>[
            Row(
              children: <Widget>[
                _modeTab(
                  label: 'بالكيلو',
                  icon: Icons.scale_rounded,
                  selected: !_byPrice,
                  onTap: () => setState(() {
                    _byPrice = false;
                    _ctrl.text = _qty(line.quantity);
                  }),
                ),
                const SizedBox(width: 8),
                _modeTab(
                  label: 'بالسعر (ريال)',
                  icon: Icons.payments_rounded,
                  selected: _byPrice,
                  onTap: () => setState(() {
                    _byPrice = true;
                    _ctrl.text = _qty(
                      amountForQuantity(line.quantity, line.product.price),
                    );
                  }),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          _fieldLabel(
            _byPrice ? 'المبلغ بالريال' : 'الكمية (${line.product.unit})',
            _byPrice ? Icons.payments_rounded : Icons.scale_rounded,
            _emRich,
          ),
          TextField(
            controller: _ctrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: _emDeep,
            ),
            decoration: InputDecoration(
              prefixIcon: Icon(
                _byPrice ? Icons.payments_rounded : Icons.scale_rounded,
                color: _emRich,
              ),
              suffixText: _byPrice ? 'ريال' : line.product.unit,
              suffixStyle: const TextStyle(
                fontWeight: FontWeight.w900,
                color: _goldDeepC,
              ),
              filled: true,
              fillColor: _cream,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _goldC.withValues(alpha: 0.45)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide(color: _goldC.withValues(alpha: 0.45)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: const BorderSide(color: _emRich, width: 1.6),
              ),
            ),
          ),
          if (isWeight) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[_mintTint, _cream],
                ),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _goldC.withValues(alpha: 0.5)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  const Icon(
                    Icons.shopping_basket_rounded,
                    size: 19,
                    color: _emRich,
                  ),
                  const SizedBox(width: 7),
                  Flexible(
                    child: FitText(
                      'الكمية: ${_qty(qty)} كجم • المجموع ${_money(amountForQuantity(qty, line.product.price))}',
                      alignment: Alignment.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        color: _emDeep,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(context),
          style: TextButton.styleFrom(foregroundColor: _goldDeepC),
          child: const Text(
            'إلغاء',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
        FilledButton.icon(
          onPressed: () => Navigator.pop(context, qty),
          icon: const Icon(Icons.check_rounded, color: _goldLightC),
          label: const Text(
            'حفظ',
            style: TextStyle(fontWeight: FontWeight.w900),
          ),
          style: FilledButton.styleFrom(
            backgroundColor: _emRich,
            foregroundColor: Colors.white,
            side: const BorderSide(color: _goldC),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
        ),
      ],
    );
  }
}

/// السلة وإتمام البيع: تعديل كمية/حذف/خصم، عميل، دفع، مدفوع ومتبقي.
class _CartCheckoutScreen extends StatefulWidget {
  const _CartCheckoutScreen({required this.cart, required this.onCartChanged});
  final List<_CartLine> cart;
  final VoidCallback onCartChanged;
  @override
  State<_CartCheckoutScreen> createState() => _CartCheckoutScreenState();
}

class _CartCheckoutScreenState extends State<_CartCheckoutScreen> {
  final TextEditingController _discount = TextEditingController(text: '0');
  final TextEditingController _cashPart = TextEditingController();
  final TextEditingController _newName = TextEditingController();
  final TextEditingController _newPhone = TextEditingController();
  PaymentMethod _method = PaymentMethod.cash;
  String? _clientId;
  bool _newClient = false;
  bool _saving = false;

  @override
  void dispose() {
    _discount.dispose();
    _cashPart.dispose();
    _newName.dispose();
    _newPhone.dispose();
    super.dispose();
  }

  List<SaleItem> get _items =>
      widget.cart.map((_CartLine l) => l.toSaleItem()).toList();
  int get _itemsMinor =>
      _items.fold<int>(0, (int s, SaleItem i) => s + i.lineTotalMinor);
  int get _totalMinor {
    final int d = moneyToMinor(_num(_discount.text));
    final int capped = d < 0 ? 0 : (d > _itemsMinor ? _itemsMinor : d);
    return _itemsMinor - capped;
  }

  double get _total => minorToMoney(_totalMinor);
  VatSplit get _vat => splitVatInclusive(_totalMinor);
  double get _paid => _method == PaymentMethod.credit ? 0 : _total;
  double get _remaining => _method == PaymentMethod.credit ? _total : 0;

  void _changeQty(_CartLine line, double delta) {
    setState(() {
      line.quantity = ((line.quantity + delta) * 1000).round() / 1000;
      if (line.quantity <= 0) widget.cart.remove(line);
    });
    widget.onCartChanged();
  }

  Future<void> _editQty(_CartLine line) async {
    final double? value = await showDialog<double>(
      context: context,
      builder: (_) => _EditQtyDialog(line: line),
    );
    if (value == null || !mounted) return;
    setState(() {
      if (value <= 0) {
        widget.cart.remove(line);
      } else {
        line.quantity = (value * 1000).round() / 1000;
      }
    });
    widget.onCartChanged();
  }

  Future<void> _save() async {
    final DebtStore store = context.read<DebtStore>();
    if (_items.isEmpty) {
      _msg(context, 'السلة فارغة');
      return;
    }
    if (_method == PaymentMethod.mixed) {
      final double cash = _num(_cashPart.text);
      if (cash <= 0 || cash >= _total) {
        _msg(
          context,
          'الدفع المختلط: أدخل مبلغ الكاش أقل من الإجمالي والباقي شبكة',
        );
        return;
      }
    }
    Client? client;
    if (_method == PaymentMethod.credit) {
      if (_newClient) {
        if (_newName.text.trim().isEmpty) {
          _msg(context, 'أدخل اسم العميل الجديد');
          return;
        }
      } else {
        client = store.clients.cast<Client?>().firstWhere(
          (Client? c) => c?.id == _clientId,
          orElse: () => null,
        );
        if (client == null) {
          _msg(context, 'اختر عميلًا للبيع الآجل أو أضف عميلًا جديدًا');
          return;
        }
      }
    } else if (_clientId != null) {
      client = store.clients.cast<Client?>().firstWhere(
        (Client? c) => c?.id == _clientId,
        orElse: () => null,
      );
    }
    setState(() => _saving = true);
    try {
      final SaleInvoice invoice = await store.addSale(
        items: _items,
        discount: _num(_discount.text),
        paymentMethod: _method,
        client: client,
        newClientName: _newClient ? _newName.text : null,
        newClientPhone: _newClient ? _newPhone.text : null,
        cashPart: _method == PaymentMethod.mixed ? _num(_cashPart.text) : null,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
      Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SaleDetailsScreen(saleId: invoice.id),
        ),
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg(context, e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg(context, 'تعذر الحفظ: $e');
      }
    }
  }

  /// زخرفة حقل بلا عنوان عائم: العنوان فوق الإطار بـ [_fieldLabel]
  /// فلا يتداخل مع الحدود أبدًا (v2.14.0).
  InputDecoration _fieldDecoration({
    required IconData icon,
    required Color color,
    String? suffix,
    String? hint,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: color),
      suffixText: suffix,
      suffixStyle: const TextStyle(
        fontWeight: FontWeight.w900,
        color: _goldDeepC,
      ),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _goldC.withValues(alpha: 0.45)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _goldC.withValues(alpha: 0.45)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: color, width: 1.6),
      ),
    );
  }

  Widget _sectionTitle(IconData icon, String title, List<Color> colors) {
    return Row(
      children: <Widget>[
        Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _goldC.withValues(alpha: 0.65)),
          ),
          child: Icon(icon, color: Colors.white, size: 19),
        ),
        const SizedBox(width: 9),
        Expanded(
          child: FitText(
            title,
            style: const TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w900,
              color: _emDeep,
            ),
          ),
        ),
      ],
    );
  }

  Widget _paymentButton(
    PaymentMethod method,
    IconData icon,
    List<Color> colors,
  ) {
    final bool selected = _method == method;
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => setState(() => _method = method),
          borderRadius: BorderRadius.circular(18),
          child: Ink(
            height: 52,
            decoration: BoxDecoration(
              gradient: selected ? LinearGradient(colors: colors) : null,
              color: selected ? null : colors.first.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: selected ? _goldC : colors.first.withValues(alpha: 0.38),
                width: selected ? 1.4 : 1,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                Icon(
                  icon,
                  size: 21,
                  color: selected ? Colors.white : colors.first,
                ),
                const SizedBox(width: 7),
                Flexible(
                  child: FitText(
                    method.labelAr,
                    alignment: Alignment.center,
                    style: TextStyle(
                      color: selected ? Colors.white : colors.first,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                if (selected) ...<Widget>[
                  const SizedBox(width: 5),
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Row(
          children: <Widget>[
            Icon(Icons.shopping_cart_checkout_rounded),
            SizedBox(width: 8),
            Flexible(
              child: FitText(
                'السلة وإتمام البيع',
                style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 8, 16, 14),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _saving || widget.cart.isEmpty ? null : _save,
            borderRadius: BorderRadius.circular(20),
            child: Ink(
              height: 56,
              decoration: BoxDecoration(
                gradient: _saving || widget.cart.isEmpty
                    ? const LinearGradient(
                        colors: <Color>[Color(0xFF94A3B8), Color(0xFF64748B)],
                      )
                    : _emGoldGradient,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: _goldC, width: 1.2),
                boxShadow: const <BoxShadow>[
                  BoxShadow(
                    color: Color(0x33063F2E),
                    blurRadius: 16,
                    offset: Offset(0, 7),
                  ),
                ],
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (_saving)
                    const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 2.5,
                        color: Colors.white,
                      ),
                    )
                  else
                    const Icon(Icons.receipt_long_rounded, color: _goldLightC),
                  const SizedBox(width: 9),
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        _saving ? 'جارٍ الحفظ…' : 'حفظ الفاتورة وإتمام البيع',
                        maxLines: 1,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
        children: <Widget>[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            decoration: BoxDecoration(
              gradient: _emGoldGradient,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: _goldC, width: 1.2),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x33063F2E),
                  blurRadius: 16,
                  offset: Offset(0, 7),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: _goldLightC.withValues(alpha: 0.7),
                    ),
                  ),
                  child: const Icon(
                    Icons.shopping_basket_rounded,
                    color: _goldLightC,
                    size: 26,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FitText(
                        '${widget.cart.length} صنف في السلة',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const FitText(
                        'راجع الأصناف واختر طريقة الدفع',
                        style: TextStyle(color: Colors.white70, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                FitText(
                  _money(_total),
                  alignment: AlignmentDirectional.centerEnd,
                  style: const TextStyle(
                    color: _goldLightC,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),
          _sectionTitle(
            Icons.shopping_bag_rounded,
            'أصناف السلة',
            const <Color>[_goldDeepC, _goldC],
          ),
          const SizedBox(height: 9),
          if (widget.cart.isEmpty)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 36),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: const Column(
                children: <Widget>[
                  Icon(
                    Icons.shopping_cart_outlined,
                    size: 46,
                    color: Color(0xFF94A3B8),
                  ),
                  SizedBox(height: 10),
                  Text('السلة فارغة. ارجع وأضف منتجات.'),
                ],
              ),
            ),
          for (int i = 0; i < widget.cart.length; i++)
            _lineCard(widget.cart[i], i),
          const SizedBox(height: 6),
          _fieldLabel(
            'خصم على الفاتورة (ر.س)',
            Icons.percent_rounded,
            _goldDeepC,
          ),
          TextField(
            controller: _discount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontWeight: FontWeight.w900, color: _emDeep),
            decoration: _fieldDecoration(
              icon: Icons.percent_rounded,
              color: _goldDeepC,
              suffix: 'ر.س',
            ),
          ),
          const SizedBox(height: 10),
          _sectionTitle(Icons.payments_rounded, 'طريقة الدفع', const <Color>[
            _emRich,
            _em,
          ]),
          const SizedBox(height: 9),
          Row(
            children: <Widget>[
              _paymentButton(
                PaymentMethod.cash,
                Icons.payments_rounded,
                const <Color>[_emRich, _em],
              ),
              const SizedBox(width: 8),
              _paymentButton(
                PaymentMethod.card,
                Icons.credit_card_rounded,
                const <Color>[Color(0xFF115E59), _emTeal],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              _paymentButton(
                PaymentMethod.credit,
                Icons.schedule_rounded,
                const <Color>[_goldDeepC, _goldC],
              ),
              const SizedBox(width: 8),
              _paymentButton(
                PaymentMethod.mixed,
                Icons.pie_chart_rounded,
                const <Color>[Color(0xFF92400E), Color(0xFFD97706)],
              ),
            ],
          ),
          if (_method == PaymentMethod.mixed) ...<Widget>[
            const SizedBox(height: 11),
            _fieldLabel(
              'مبلغ الكاش (ر.س) — الباقي شبكة: '
              '${_money((_total - _num(_cashPart.text)).clamp(0, _total))}',
              Icons.payments_rounded,
              _emRich,
            ),
            TextField(
              controller: _cashPart,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              style: const TextStyle(
                fontWeight: FontWeight.w900,
                color: _emDeep,
              ),
              decoration: _fieldDecoration(
                icon: Icons.payments_rounded,
                color: _emRich,
                suffix: 'ر.س',
              ),
            ),
          ],
          const SizedBox(height: 10),
          _sectionTitle(Icons.person_rounded, 'العميل', const <Color>[
            _emTeal,
            _em,
          ]),
          const SizedBox(height: 9),
          _fieldLabel(
            _method == PaymentMethod.credit
                ? 'العميل (لازم للآجل)'
                : 'العميل (اختياري)',
            Icons.person_rounded,
            _emRich,
          ),
          DropdownButtonFormField<String?>(
            initialValue: _newClient ? '__new__' : _clientId,
            isExpanded: true,
            decoration: _fieldDecoration(
              icon: Icons.person_rounded,
              color: _emRich,
            ),
            items: <DropdownMenuItem<String?>>[
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('عميل نقدي'),
              ),
              for (final Client c in store.clients)
                DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
              const DropdownMenuItem<String?>(
                value: '__new__',
                child: Text('＋ عميل جديد'),
              ),
            ],
            onChanged: (String? v) => setState(() {
              _newClient = v == '__new__';
              _clientId = _newClient ? null : v;
            }),
          ),
          if (_newClient) ...<Widget>[
            const SizedBox(height: 11),
            _fieldLabel(
              'اسم العميل الجديد',
              Icons.person_add_alt_1_rounded,
              _emRich,
            ),
            TextField(
              controller: _newName,
              decoration: _fieldDecoration(
                icon: Icons.person_add_alt_1_rounded,
                color: _emRich,
              ),
            ),
            const SizedBox(height: 11),
            _fieldLabel(
              'رقم الجوال (اختياري)',
              Icons.phone_iphone_rounded,
              _emRich,
            ),
            TextField(
              controller: _newPhone,
              keyboardType: TextInputType.phone,
              decoration: _fieldDecoration(
                icon: Icons.phone_iphone_rounded,
                color: _emRich,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _sectionTitle(
            Icons.receipt_long_rounded,
            'ملخص الفاتورة',
            const <Color>[_emDeep, _emRich],
          ),
          const SizedBox(height: 9),
          Container(
            padding: const EdgeInsets.fromLTRB(13, 9, 13, 13),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: _goldC.withValues(alpha: 0.5)),
              boxShadow: const <BoxShadow>[
                BoxShadow(
                  color: Color(0x140F172A),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              children: <Widget>[
                _totalRow(
                  'مجموع الأصناف (شامل الضريبة)',
                  _money(minorToMoney(_itemsMinor)),
                  icon: Icons.shopping_bag_rounded,
                  color: _goldDeepC,
                ),
                if (_num(_discount.text) > 0)
                  _totalRow(
                    'الخصم',
                    '- ${_money(_num(_discount.text))}',
                    icon: Icons.percent_rounded,
                    color: _goldDeepC,
                  ),
                _totalRow(
                  'المجموع (غير شامل الضريبة)',
                  _money(minorToMoney(_vat.exVatMinor)),
                  icon: Icons.calculate_rounded,
                  color: _emTeal,
                ),
                _totalRow(
                  'ضريبة (15%)',
                  _money(minorToMoney(_vat.vatMinor)),
                  icon: Icons.account_balance_rounded,
                  color: _goldDeepC,
                ),
                const Divider(height: 18),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    gradient: _emGoldGradient,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _goldC, width: 1.1),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.receipt_long_rounded,
                        color: _goldLightC,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: FitText(
                          'الإجمالي',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FitText(
                        _money(_total),
                        alignment: AlignmentDirectional.centerEnd,
                        style: const TextStyle(
                          color: _goldLightC,
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _totalRow(
                  'المدفوع',
                  _money(_paid),
                  icon: Icons.check_circle_rounded,
                  color: _emRich,
                ),
                _totalRow(
                  'المتبقي (آجل)',
                  _money(_remaining),
                  icon: Icons.schedule_rounded,
                  color: _goldDeepC,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _lineCard(_CartLine line, int index) {
    final Product p = line.product;
    // تدرجات متناسقة زمردية-ذهبية بالتناوب (v2.14.0) بدل ألوان صارخة.
    const List<List<Color>> accents = <List<Color>>[
      <Color>[_emRich, _em],
      <Color>[_goldDeepC, _goldC],
      <Color>[_emTeal, _em],
      <Color>[_emDeep, _emRich],
    ];
    final List<Color> colors = accents[index % accents.length];
    final double step = p.unit == 'كجم' ? 0.5 : 1;
    Uint8List? imageBytes;
    if (p.imageBase64.isNotEmpty) {
      try {
        imageBytes = base64Decode(p.imageBase64);
      } catch (_) {
        imageBytes = null;
      }
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(21),
        border: Border.all(color: _goldC.withValues(alpha: 0.5)),
        boxShadow: const <BoxShadow>[
          BoxShadow(
            color: Color(0x120F172A),
            blurRadius: 14,
            offset: Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(17),
              gradient: LinearGradient(colors: colors),
              border: Border.all(color: _goldC.withValues(alpha: 0.55)),
            ),
            clipBehavior: Clip.antiAlias,
            child: imageBytes != null
                ? Image.memory(
                    imageBytes,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Center(
                      child: Text(
                        _productEmoji(p),
                        style: const TextStyle(fontSize: 30),
                      ),
                    ),
                  )
                : Center(
                    child: Text(
                      _productEmoji(p),
                      style: const TextStyle(fontSize: 30),
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FitText(
                  p.name,
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15.5,
                    color: _emDeep,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.first.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: colors.first.withValues(alpha: 0.28),
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(Icons.sell_rounded, size: 14, color: colors.first),
                        const SizedBox(width: 4),
                        Text(
                          '${_money(p.price)} / ${p.unit}',
                          style: TextStyle(
                            color: colors.first,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 7),
                Row(
                  children: <Widget>[
                    Flexible(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Container(
                          decoration: BoxDecoration(
                            color: _mintTint,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: _goldC.withValues(alpha: 0.45),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'إنقاص الكمية',
                                icon: const Icon(
                                  Icons.remove_circle_rounded,
                                  color: _goldDeepC,
                                ),
                                onPressed: () => _changeQty(line, -step),
                              ),
                              InkWell(
                                onTap: () => _editQty(line),
                                borderRadius: BorderRadius.circular(999),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                    vertical: 5,
                                  ),
                                  child: Text(
                                    '${_qty(line.quantity)} ${p.unit}',
                                    maxLines: 1,
                                    softWrap: false,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                      color: _emDeep,
                                    ),
                                  ),
                                ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                tooltip: 'زيادة الكمية',
                                icon: const Icon(
                                  Icons.add_circle_rounded,
                                  color: _emRich,
                                ),
                                onPressed: () => _changeQty(line, step),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'تعديل الكمية',
                      icon: const Icon(Icons.tune_rounded, color: _emRich),
                      onPressed: () => _editQty(line),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              currencyText(
                line.toSaleItem().lineTotal,
                style: const TextStyle(
                  color: _emRich,
                  fontWeight: FontWeight.w900,
                  fontSize: 17,
                ),
                symbolColor: _goldDeepC,
              ),
              const SizedBox(height: 6),
              Material(
                color: const Color(0xFFFEE2E2),
                shape: const CircleBorder(),
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'حذف الصنف',
                  icon: const Icon(
                    Icons.delete_outline_rounded,
                    color: Color(0xFFDC2626),
                  ),
                  onPressed: () {
                    setState(() => widget.cart.remove(line));
                    widget.onCartChanged();
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _totalRow(
    String label,
    String value, {
    required IconData icon,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FitText(
              label,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Color(0xFF475569),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 104,
            child: FitText(
              value,
              alignment: AlignmentDirectional.centerEnd,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w900,
                color: _emDeep,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Future<bool?> _confirm(
  BuildContext context,
  String title,
  String body,
  String action,
) {
  return showDialog<bool>(
    context: context,
    builder: (BuildContext ctx) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(action),
        ),
      ],
    ),
  );
}

void _msg(BuildContext context, String m) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

class _ItemRow {
  _ItemRow([SaleItem? item]) {
    if (item != null) {
      name.text = item.name;
      qty.text = _qty(item.quantity);
      price.text = _qty(item.price);
      productId = item.productId;
      unit = item.unit;
      cost = item.cost;
    }
  }
  final TextEditingController name = TextEditingController();
  final TextEditingController qty = TextEditingController(text: '1');
  final TextEditingController price = TextEditingController();
  String? productId;
  String unit = 'حبة';
  double cost = 0;
  void dispose() {
    name.dispose();
    qty.dispose();
    price.dispose();
  }
}

/// New sale, or edit when [existing] is given (same form, ramz rules
/// enforced by the store).
class NewSaleScreen extends StatefulWidget {
  const NewSaleScreen({super.key, this.existing});
  final SaleInvoice? existing;
  @override
  State<NewSaleScreen> createState() => _NewSaleScreenState();
}

class _NewSaleScreenState extends State<NewSaleScreen> {
  late final List<_ItemRow> _rows;
  final TextEditingController _discount = TextEditingController(text: '0');
  final TextEditingController _cashPart = TextEditingController();
  final TextEditingController _newName = TextEditingController();
  final TextEditingController _newPhone = TextEditingController();
  final TextEditingController _productSearch = TextEditingController();
  PaymentMethod _method = PaymentMethod.cash;
  String? _clientId;
  bool _newClient = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final SaleInvoice? e = widget.existing;
    if (e != null) {
      _rows = e.items.map(_ItemRow.new).toList();
      _discount.text = _qty(e.discount);
      _method = e.paymentMethod;
      _clientId = e.clientId;
      if (e.paymentMethod == PaymentMethod.mixed) {
        _cashPart.text = _qty(e.cashAmount);
      }
    } else {
      _rows = <_ItemRow>[];
    }
  }

  @override
  void dispose() {
    for (final _ItemRow r in _rows) {
      r.dispose();
    }
    _discount.dispose();
    _cashPart.dispose();
    _newName.dispose();
    _newPhone.dispose();
    _productSearch.dispose();
    super.dispose();
  }

  List<SaleItem> get _items => _rows
      .where((_ItemRow r) => r.name.text.trim().isNotEmpty)
      .map(
        (_ItemRow r) => SaleItem(
          name: r.name.text.trim(),
          quantity: _num(r.qty.text),
          price: _num(r.price.text),
          productId: r.productId,
          unit: r.unit,
          cost: r.cost,
        ),
      )
      .toList();

  int get _itemsMinor =>
      _items.fold<int>(0, (int s, SaleItem i) => s + i.lineTotalMinor);
  int get _totalMinor {
    final int d = moneyToMinor(_num(_discount.text));
    final int capped = d < 0 ? 0 : (d > _itemsMinor ? _itemsMinor : d);
    return _itemsMinor - capped;
  }

  double get _total => minorToMoney(_totalMinor);
  VatSplit get _vat => splitVatInclusive(_totalMinor);

  void _addProduct(Product p) {
    final int index = _rows.indexWhere((_ItemRow r) => r.productId == p.id);
    setState(() {
      if (index >= 0) {
        final _ItemRow r = _rows[index];
        r.qty.text = _qty(_num(r.qty.text) + (p.unit == 'كجم' ? 0.5 : 1));
      } else {
        _rows.add(
          _ItemRow(
            SaleItem(
              name: p.name,
              quantity: p.unit == 'كجم' ? 0.5 : 1,
              price: p.price,
              productId: p.id,
              unit: p.unit,
              cost: p.cost,
            ),
          ),
        );
      }
    });
  }

  Future<void> _save() async {
    final DebtStore store = context.read<DebtStore>();
    if (_items.isEmpty || _items.any((SaleItem i) => i.quantity <= 0)) {
      _msg(context, 'أدخل صنفًا واحدًا على الأقل بكمية صحيحة');
      return;
    }
    if (_method == PaymentMethod.mixed) {
      final double cash = _num(_cashPart.text);
      if (cash <= 0 || cash >= _total) {
        _msg(
          context,
          'الدفع المختلط: أدخل مبلغ الكاش أقل من الإجمالي والباقي شبكة',
        );
        return;
      }
    }
    Client? client;
    if (_method == PaymentMethod.credit) {
      if (_newClient) {
        if (_newName.text.trim().isEmpty) {
          _msg(context, 'أدخل اسم العميل الجديد');
          return;
        }
      } else {
        client = store.clients.cast<Client?>().firstWhere(
          (Client? c) => c?.id == _clientId,
          orElse: () => null,
        );
        if (client == null) {
          _msg(context, 'اختر عميلًا للبيع الآجل أو أضف عميلًا جديدًا');
          return;
        }
      }
    } else if (_clientId != null) {
      client = store.clients.cast<Client?>().firstWhere(
        (Client? c) => c?.id == _clientId,
        orElse: () => null,
      );
    }
    setState(() => _saving = true);
    try {
      final SaleInvoice invoice;
      if (widget.existing != null) {
        invoice = await store.updateSale(
          saleId: widget.existing!.id,
          items: _items,
          discount: _num(_discount.text),
          paymentMethod: _method,
          client: client,
          newClientName: _newClient ? _newName.text : null,
          newClientPhone: _newClient ? _newPhone.text : null,
          cashPart: _method == PaymentMethod.mixed
              ? _num(_cashPart.text)
              : null,
        );
      } else {
        invoice = await store.addSale(
          items: _items,
          discount: _num(_discount.text),
          paymentMethod: _method,
          client: client,
          newClientName: _newClient ? _newName.text : null,
          newClientPhone: _newClient ? _newPhone.text : null,
          cashPart: _method == PaymentMethod.mixed
              ? _num(_cashPart.text)
              : null,
        );
      }
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute<void>(
          builder: (_) => SaleDetailsScreen(saleId: invoice.id),
        ),
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg(context, e.message);
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _msg(context, 'تعذر الحفظ: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final String pq = _productSearch.text.trim();
    final List<Product> products = store.products
        .where(
          (Product p) =>
              p.active &&
              (pq.isEmpty ||
                  p.name.contains(pq) ||
                  p.barcode.contains(pq) ||
                  p.category.contains(pq)),
        )
        .toList();
    final bool isEdit = widget.existing != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          isEdit ? 'تعديل فاتورة INV-${widget.existing!.number}' : 'بيع جديد',
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          if (store.products.isNotEmpty) ...<Widget>[
            const Text(
              'اختيار سريع من المنتجات',
              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _productSearch,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'ابحث عن منتج أو باركود',
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final Product p in products)
                  ActionChip(
                    avatar: p.imageBase64.isEmpty
                        ? null
                        : CircleAvatar(
                            backgroundImage: MemoryImage(
                              base64Decode(p.imageBase64),
                            ),
                          ),
                    label: Text(
                      '${p.name} • ${_money(p.price)}/${p.unit} • مخزون ${_qty(p.stock)}',
                    ),
                    onPressed: () => _addProduct(p),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          for (int i = 0; i < _rows.length; i++) _itemCard(i),
          OutlinedButton.icon(
            onPressed: () => setState(() => _rows.add(_ItemRow())),
            icon: const Icon(Icons.add_rounded),
            label: const Text('إضافة صنف يدوي'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _discount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'خصم على الفاتورة (ر.س)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'طريقة الدفع',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final PaymentMethod m in PaymentMethod.values)
                ChoiceChip(
                  label: Text(m.labelAr),
                  selected: _method == m,
                  onSelected: (_) => setState(() => _method = m),
                ),
            ],
          ),
          if (_method == PaymentMethod.mixed) ...<Widget>[
            const SizedBox(height: 10),
            TextField(
              controller: _cashPart,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText:
                    'مبلغ الكاش (ر.س) — الباقي شبكة: '
                    '${_money((_total - _num(_cashPart.text)).clamp(0, _total))}',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 10),
          DropdownButtonFormField<String?>(
            initialValue: _newClient ? '__new__' : _clientId,
            decoration: InputDecoration(
              labelText: _method == PaymentMethod.credit
                  ? 'العميل (لازم للآجل)'
                  : 'العميل (اختياري)',
              border: const OutlineInputBorder(),
            ),
            items: <DropdownMenuItem<String?>>[
              const DropdownMenuItem<String?>(
                value: null,
                child: Text('عميل نقدي'),
              ),
              for (final Client c in store.clients)
                DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
              const DropdownMenuItem<String?>(
                value: '__new__',
                child: Text('＋ عميل جديد'),
              ),
            ],
            onChanged: (String? v) => setState(() {
              _newClient = v == '__new__';
              _clientId = _newClient ? null : v;
            }),
          ),
          if (_newClient) ...<Widget>[
            const SizedBox(height: 10),
            TextField(
              controller: _newName,
              decoration: const InputDecoration(
                labelText: 'اسم العميل الجديد',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _newPhone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'رقم الجوال (اختياري)',
                border: OutlineInputBorder(),
              ),
            ),
          ],
          const SizedBox(height: 10),
          _totalRow(
            'مجموع الأصناف (شامل الضريبة)',
            _money(minorToMoney(_itemsMinor)),
          ),
          _totalRow(
            'المجموع (غير شامل الضريبة)',
            _money(minorToMoney(_vat.exVatMinor)),
          ),
          _totalRow('ضريبة (15%)', _money(minorToMoney(_vat.vatMinor))),
          _totalRow('الإجمالي', _money(_total), bold: true),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_rounded),
            label: Text(
              _saving
                  ? 'جارٍ الحفظ…'
                  : (isEdit ? 'حفظ التعديل' : 'حفظ الفاتورة'),
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 54),
            ),
          ),
        ],
      ),
    );
  }

  Widget _totalRow(String label, String value, {bool bold = false}) {
    final TextStyle style = TextStyle(
      fontSize: bold ? 20 : 15,
      fontWeight: bold ? FontWeight.w900 : FontWeight.w600,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(value, style: style),
        ],
      ),
    );
  }

  Widget _itemCard(int i) {
    final _ItemRow r = _rows[i];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: r.name,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'اسم الصنف',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () => setState(() {
                    _rows.removeAt(i).dispose();
                  }),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: r.qty,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'الكمية (${r.unit}) — عشرية للوزن',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: r.price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'السعر شامل الضريبة (ر.س)',
                      border: OutlineInputBorder(),
                    ),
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

class SaleDetailsScreen extends StatefulWidget {
  const SaleDetailsScreen({super.key, required this.saleId});
  final String saleId;
  @override
  State<SaleDetailsScreen> createState() => _SaleDetailsScreenState();
}

class _SaleDetailsScreenState extends State<SaleDetailsScreen> {
  bool _busy = false;
  Future<Uint8List>? _imageFuture;
  String _imageKey = '';

  Future<File> _writeTemp(String name, Uint8List bytes) async {
    final Directory dir = await getTemporaryDirectory();
    final File file = File('${dir.path}/$name');
    await file.writeAsBytes(bytes, flush: true);
    return file;
  }

  /// Receipt image with the Saudi QR barcode INSIDE the invoice, below
  /// the totals/payment and above the thanks footer (reference layout).
  Future<Uint8List> _receiptPngWithQr(DebtStore store, SaleInvoice s) async {
    final Uint8List png = await ZatcaChannel.instance.receiptPng(
      store.shopSettings,
      s,
    );
    return insertInvoiceQrIntoReceiptPng(
      png,
      invoiceQrPayload(store.shopSettings, s),
    );
  }

  /// One-page A4 PDF of the same invoice image (barcode inside), built in
  /// Dart so the QR can never silently disappear from PDF/print.
  Future<Uint8List> _receiptPdfWithQr(DebtStore store, SaleInvoice s) async {
    final Uint8List png = await _receiptPngWithQr(store, s);
    final pw.Document doc = pw.Document();
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(36),
        build: (pw.Context context) => pw.Center(
          child: pw.Image(pw.MemoryImage(png), fit: pw.BoxFit.contain),
        ),
      ),
    );
    return doc.save();
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final SaleInvoice? s = store.saleById(widget.saleId);
    if (s == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('فاتورة')),
        body: const Center(child: Text('الفاتورة غير موجودة')),
      );
    }
    final String statusLabel = zatcaStatusLabel(s, store.zatcaConfig);
    final String? editBlock = saleEditBlockReason(
      s,
      store.zatcaConfig,
      store.sales,
    );
    final String? deleteBlock = saleDeleteBlockReason(
      s,
      store.zatcaConfig,
      store.sales,
    );
    final String imageKey =
        '${s.id}-${s.grandTotalMinor}-${s.zatcaHash}-${store.shopSettings.name}';
    if (_imageKey != imageKey) {
      _imageKey = imageKey;
      _imageFuture = _receiptPngWithQr(store, s);
    }

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: <Color>[
                Color(0xFF063F2E),
                Color(0xFF065F46),
                Color(0xFF059669),
              ],
            ),
            border: Border(
              bottom: BorderSide(color: Color(0xFFC9A227), width: 2),
            ),
          ),
        ),
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(7),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: <Color>[Color(0xFF9A7B1C), Color(0xFFC9A227)],
                ),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFF3D27A)),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Flexible(
              child: FitText(
                'فاتورة INV-${s.number}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
        actions: <Widget>[
          IconButton(
            tooltip: editBlock == null ? 'تعديل الفاتورة' : 'التعديل مقفل',
            icon: Icon(
              Icons.edit_rounded,
              color: editBlock == null
                  ? const Color(0xFFF3D27A)
                  : Colors.white38,
            ),
            onPressed: () {
              if (editBlock != null) {
                _msg(context, editBlock);
                return;
              }
              Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => NewSaleScreen(existing: s),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            tooltip: 'خيارات الفاتورة',
            icon: const Icon(Icons.more_vert_rounded, color: Color(0xFFF3D27A)),
            onSelected: (String v) {
              if (v == 'delete') _deleteInvoice(store, s, deleteBlock);
            },
            itemBuilder: (BuildContext ctx) => <PopupMenuEntry<String>>[
              PopupMenuItem<String>(
                value: 'delete',
                child: Row(
                  children: <Widget>[
                    Icon(
                      Icons.delete_outline_rounded,
                      color: deleteBlock == null
                          ? const Color(0xFFDC2626)
                          : Colors.black38,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      deleteBlock == null
                          ? 'حذف / إلغاء الفاتورة'
                          : 'الحذف مقفل',
                      style: TextStyle(
                        color: deleteBlock == null
                            ? const Color(0xFFDC2626)
                            : Colors.black38,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          if (statusLabel.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: s.zatcaStatus == ZatcaStatus.accepted
                      ? const <Color>[Color(0xFF065F46), Color(0xFF10B981)]
                      : s.zatcaStatus == ZatcaStatus.rejected
                      ? const <Color>[Color(0xFF9F1239), Color(0xFFE11D48)]
                      : const <Color>[Color(0xFF9A7B1C), Color(0xFFC9A227)],
                ),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFF3D27A), width: 1.3),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: const Color(0xFF063F2E).withValues(alpha: 0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(9),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFF3D27A).withValues(alpha: 0.8),
                      ),
                    ),
                    child: Icon(
                      s.zatcaStatus == ZatcaStatus.accepted
                          ? Icons.cloud_done_rounded
                          : s.zatcaStatus == ZatcaStatus.rejected
                          ? Icons.cloud_off_rounded
                          : Icons.cloud_upload_rounded,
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
                          statusLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        if (s.zatcaError.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 3),
                          Text(
                            s.zatcaError,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.88),
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.verified_rounded,
                    color: Color(0xFFF3D27A),
                    size: 20,
                  ),
                ],
              ),
            ),
          // The invoice exactly as printed/shared (native single source).
          Card(
            elevation: 6,
            shadowColor: const Color(0x33063F2E),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Color(0xFFC9A227), width: 1.6),
            ),
            clipBehavior: Clip.antiAlias,
            child: FutureBuilder<Uint8List>(
              future: _imageFuture,
              builder: (BuildContext ctx, AsyncSnapshot<Uint8List> snap) {
                if (snap.hasData) {
                  return Image.memory(snap.data!, fit: BoxFit.contain);
                }
                if (snap.hasError) {
                  return Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('تعذر عرض صورة الفاتورة: ${snap.error}'),
                  );
                }
                return const Padding(
                  padding: EdgeInsets.all(48),
                  child: Center(child: CircularProgressIndicator()),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          Text(
            invoiceQrIsPhase2(s)
                ? 'باركود الفاتورة السعودية داخل الفاتورة — مرحلة ثانية مربوطة مع الهيئة'
                : 'باركود الفاتورة السعودية داخل الفاتورة — مرحلة أولى، وتظهر مرحلة ثانية بعد الربط مع الهيئة',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54, fontSize: 12.5),
          ),
          if (invoiceQrNeedsShopData(store.shopSettings, s)) ...<Widget>[
            const SizedBox(height: 8),
            const Text(
              'استكمل اسم المحل والرقم الضريبي من إعدادات المحل ليكون الباركود مطابقًا تمامًا لمواصفات الفاتورة السعودية.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.deepOrange, fontSize: 12.5),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              icon: const Icon(Icons.storefront_rounded),
              label: const Text('استكمال إعدادات المحل'),
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => const ShopZatcaScreen(),
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          if (s.zatcaStatus == ZatcaStatus.pending)
            _action(
              icon: Icons.send_rounded,
              label: 'إرسال للهيئة الآن',
              filled: true,
              color: const Color(0xFF065F46),
              onPressed: _busy
                  ? null
                  : () async {
                      final bool? ok = await _confirm(
                        context,
                        'إرسال للهيئة؟',
                        'ستُرسل الفاتورة INV-${s.number} إلى هيئة الزكاة والضريبة الآن. بعد الإرسال لا يمكن تعديلها أو حذفها.',
                        'إرسال',
                      );
                      if (ok != true || !context.mounted) return;
                      setState(() => _busy = true);
                      final String? message = await store.sendPendingToZatca();
                      if (context.mounted) {
                        setState(() => _busy = false);
                        if (message != null) _msg(context, message);
                      }
                    },
            ),
          // Colourful share + direct print side by side; image/PDF/WhatsApp
          // still live in the share sheet so the page stays tidy.
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    key: const ValueKey<String>('invoice-share-button'),
                    onPressed: _busy ? null : () => _showShareSheet(store, s),
                    icon: const Icon(Icons.share_rounded),
                    label: const Text(
                      'مشاركة الفاتورة',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF065F46),
                      foregroundColor: Colors.white,
                      elevation: 6,
                      shadowColor: const Color(0x66063F2E),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(
                          color: Color(0xFFF3D27A),
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    key: const ValueKey<String>('invoice-print-button'),
                    onPressed: _busy ? null : () => _printInvoice(store, s),
                    icon: const Icon(Icons.print_rounded),
                    label: const Text(
                      'طباعة',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFC9A227),
                      foregroundColor: const Color(0xFF063F2E),
                      elevation: 6,
                      shadowColor: const Color(0x66C9A227),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                        side: const BorderSide(
                          color: Color(0xFFF3D27A),
                          width: 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _deleteInvoice(
    DebtStore store,
    SaleInvoice s,
    String? deleteBlock,
  ) async {
    if (deleteBlock != null) {
      _msg(context, deleteBlock);
      return;
    }
    final bool? ok = await _confirm(
      context,
      'حذف الفاتورة؟',
      s.debtAmount > 0
          ? 'سيُحذف مبلغها الآجل من دين العميل ويرجع المخزون.'
          : 'سيُحذف سجل هذه الفاتورة ويرجع المخزون.',
      'حذف',
    );
    if (ok != true || !mounted) return;
    try {
      await store.deleteSale(s.id);
      if (mounted) Navigator.pop(context);
    } on StateError catch (e) {
      if (mounted) _msg(context, e.message);
    }
  }

  /// Direct Android system print of the same one-page PDF that is shared,
  /// built from the invoice image with the Saudi QR barcode inside it.
  Future<void> _printInvoice(DebtStore store, SaleInvoice s) async {
    setState(() => _busy = true);
    try {
      final Uint8List pdf = await _receiptPdfWithQr(store, s);
      await ZatcaChannel.instance.printPdf(
        pdf,
        'INV-${s.number} — ${store.shopSettings.name}',
      );
    } catch (e) {
      if (mounted) _msg(context, 'تعذرت الطباعة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareFile(
    DebtStore store,
    SaleInvoice s, {
    required bool pdf,
    required bool whatsapp,
  }) async {
    setState(() => _busy = true);
    try {
      final Uint8List bytes = pdf
          ? await _receiptPdfWithQr(store, s)
          : await _receiptPngWithQr(store, s);
      final File file = await _writeTemp(
        'INV-${s.number}.${pdf ? 'pdf' : 'png'}',
        bytes,
      );
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path)],
          text: whatsapp
              ? saleInvoiceText(s)
              : 'فاتورة INV-${s.number} — ${store.shopSettings.name}',
        ),
      );
    } catch (e) {
      if (mounted) _msg(context, 'تعذرت المشاركة: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _showShareSheet(DebtStore store, SaleInvoice s) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
      ),
      builder: (BuildContext ctx) {
        Widget option(
          IconData icon,
          String label,
          String subtitle,
          Color color,
          VoidCallback onTap,
        ) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: color.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(18),
              child: ListTile(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
                leading: CircleAvatar(
                  backgroundColor: color,
                  foregroundColor: Colors.white,
                  child: Icon(icon),
                ),
                title: Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
                subtitle: Text(subtitle),
                onTap: () {
                  Navigator.pop(ctx);
                  onTap();
                },
              ),
            ),
          );
        }

        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                const Text(
                  'مشاركة الفاتورة',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.w900),
                ),
                const SizedBox(height: 10),
                option(
                  Icons.image_rounded,
                  'مشاركة كصورة',
                  'صورة الفاتورة مع الباركود داخلها',
                  const Color(0xFF065F46),
                  () => _shareFile(store, s, pdf: false, whatsapp: false),
                ),
                option(
                  Icons.picture_as_pdf_rounded,
                  'مشاركة PDF',
                  'صفحة واحدة مع الباركود داخل الفاتورة',
                  const Color(0xFFDC2626),
                  () => _shareFile(store, s, pdf: true, whatsapp: false),
                ),
                option(
                  Icons.print_rounded,
                  'طباعة',
                  'طباعة مباشرة بنظام أندرويد مع الباركود داخل الفاتورة',
                  const Color(0xFF9A7B1C),
                  () => _printInvoice(store, s),
                ),
                option(
                  Icons.chat_rounded,
                  'مشاركة واتساب',
                  'صورة الفاتورة مع الباركود ونصها',
                  const Color(0xFF16A34A),
                  () => _shareFile(store, s, pdf: false, whatsapp: true),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _action({
    required IconData icon,
    required String label,
    required VoidCallback? onPressed,
    bool filled = false,
    Color? color,
  }) {
    final Widget button = filled
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              backgroundColor: color,
              foregroundColor: color == null ? null : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
            ),
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon),
            label: Text(label),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
            ),
          );
    return Padding(padding: const EdgeInsets.only(bottom: 10), child: button);
  }
}
