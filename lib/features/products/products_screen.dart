import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/services/error_log.dart';
import '../../core/models.dart';
import '../common/premium_widgets.dart';
import '../scanner/barcode_scanner_screen.dart';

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

/// فكّ صورة منتج بأمان: أي بيانات تالفة ترجع null بدل انهيار الواجهة.
Uint8List? decodeProductImage(String base64) {
  if (base64.isEmpty) return null;
  try {
    final Uint8List bytes = base64Decode(base64);
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}

/// تصغير آمن للصورة داخل Dart بمفكّك المحرك (فكّ مصغّر من المصدر)،
/// بدل مصغّر image_picker الأصلي الذي يفكّ الصورة كاملة الحجم في الذاكرة
/// (يحسب inSampleSize من أبعاد غير مقروءة) فيقتل العملية مع الصور الكبيرة.
Future<Uint8List> downscaleProductImage(Uint8List bytes) async {
  for (final int width in <int>[720, 540, 400]) {
    final ui.Codec codec = await ui.instantiateImageCodec(
      bytes,
      targetWidth: width,
    );
    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      try {
        final ByteData? data = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (data == null) throw StateError('تعذّر ترميز الصورة');
        final Uint8List out = data.buffer.asUint8List();
        if (out.length <= 700 * 1024 || width == 400) return out;
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  }
  throw StateError('تعذّر تصغير الصورة');
}

class ProductsScreen extends StatefulWidget {
  const ProductsScreen({super.key});
  @override
  State<ProductsScreen> createState() => _ProductsScreenState();
}

class _ProductsScreenState extends State<ProductsScreen> {
  final TextEditingController _search = TextEditingController();
  String? _category;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final String q = _search.text.trim();
    final List<Product> products = store.products.where((Product p) {
      if (_category != null && p.category.trim() != _category) return false;
      if (q.isEmpty) return true;
      return p.name.contains(q) ||
          p.barcode.contains(q) ||
          p.category.contains(q);
    }).toList()..sort((Product a, Product b) => a.name.compareTo(b.name));
    final List<Product> low = store.lowStockProducts;

    return Scaffold(
      body: ListView(
        // v2.13.0: بطاقات أعرض وأقصر مثل الرئيسية المرتبة.
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 24),
        children: <Widget>[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              gradient: AppTheme.sectionGradients[3],
              borderRadius: BorderRadius.circular(22),
              border: Border.all(
                color: AppTheme.goldBright.withValues(alpha: 0.65),
                width: 1.2,
              ),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: const Color(0xFF0B7656).withValues(alpha: 0.32),
                  blurRadius: 18,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.goldBright.withValues(alpha: 0.7),
                    ),
                  ),
                  child: const Icon(
                    Icons.inventory_2_rounded,
                    color: Colors.white,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      FitText(
                        '${store.products.length} منتج',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      FitText(
                        low.isEmpty
                            ? 'المخزون سليم'
                            : '${low.length} مخزون منخفض يحتاج متابعة',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.88),
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: AppTheme.goldBright,
                  size: 20,
                ),
              ],
            ),
          ),
          if (low.isNotEmpty)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              child: ListTile(
                leading: const Icon(Icons.warning_amber_rounded),
                title: Text(
                  '⚠️ مخزون منخفض: ${low.length} منتج',
                  style: const TextStyle(fontWeight: FontWeight.w900),
                ),
                subtitle: Text(
                  low
                      .map(
                        (Product p) => '${p.name} (${_qty(p.stock)} ${p.unit})',
                      )
                      .join('، '),
                ),
              ),
            ),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: 'ابحث بالاسم أو الباركود',
                    hintStyle: const TextStyle(fontSize: 13),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: AppTheme.emeraldRich,
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(
                        color: AppTheme.gold.withValues(alpha: 0.55),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: BorderSide(
                        color: AppTheme.gold.withValues(alpha: 0.55),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(999),
                      borderSide: const BorderSide(
                        color: AppTheme.emeraldRich,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.icon(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const ProductFormScreen(),
                  ),
                ),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'منتج جديد',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
                ),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  backgroundColor: const Color(0xFF0B7656),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(999),
                    side: BorderSide(
                      color: AppTheme.goldBright.withValues(alpha: 0.8),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: <Widget>[
              ChoiceChip(
                label: const Text('الكل'),
                selected: _category == null,
                onSelected: (_) => setState(() => _category = null),
              ),
              for (final String c in store.productCategories)
                ChoiceChip(
                  label: Text(c, maxLines: 1, softWrap: false),
                  selected: _category == c,
                  onSelected: (_) => setState(() => _category = c),
                ),
            ],
          ),
          const SizedBox(height: 10),
          if (products.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: Text('لا توجد منتجات بعد. أضف أول منتج.')),
            ),
          for (int i = 0; i < products.length; i++)
            FadeSlideIn(index: i, child: _productCard(context, products[i])),
        ],
      ),
    );
  }

  Widget _productCard(BuildContext context, Product p) {
    final bool out = p.stock <= 0;
    final Color stockColor = out
        ? AppTheme.ruby
        : p.isLowStock
        ? const Color(0xFFD97706)
        : const Color(0xFF16A34A);
    final String stockLabel = out
        ? 'نافد'
        : p.isLowStock
        ? 'مخزون منخفض'
        : 'متوفر';
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: p.isLowStock
              ? stockColor.withValues(alpha: 0.55)
              : AppTheme.gold.withValues(alpha: 0.4),
          width: p.isLowStock ? 1.3 : 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.emeraldDeep.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => ProductFormScreen(product: p),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
            child: Row(
              children: <Widget>[
                _productAvatar(p),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: FitText(
                              p.name,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          if (p.favorite)
                            Container(
                              width: 20,
                              height: 20,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: AppTheme.gold.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: AppTheme.gold.withValues(alpha: 0.55),
                                ),
                              ),
                              child: const Icon(
                                Icons.star_rounded,
                                color: AppTheme.gold,
                                size: 12,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 5),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: <Widget>[
                          _pill(
                            Icons.inventory_2_rounded,
                            'المخزون: ${_qty(p.stock)} ${p.unit}',
                            stockColor,
                          ),
                          _pill(
                            out
                                ? Icons.remove_shopping_cart_rounded
                                : Icons.check_circle_rounded,
                            stockLabel,
                            stockColor,
                          ),
                          if (p.category.isNotEmpty)
                            _pill(
                              Icons.category_rounded,
                              p.category,
                              const Color(0xFF0B7656),
                            ),
                          if (p.isLowStock)
                            _pill(
                              Icons.warning_amber_rounded,
                              'الحد ${_qty(p.lowThreshold)}',
                              const Color(0xFFD97706),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 94,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: <Color>[AppTheme.emeraldDeep, Color(0xFF059669)],
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.goldBright.withValues(alpha: 0.75),
                    ),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _money(p.price),
                          maxLines: 1,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                      Text(
                        '/ ${p.unit}',
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                        ),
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

  Widget _pill(IconData icon, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _productAvatar(Product p) {
    final Uint8List? bytes = decodeProductImage(p.imageBase64);
    if (bytes != null) {
      return Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: AppTheme.goldBright.withValues(alpha: 0.8),
            width: 1.4,
          ),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(15),
          child: Image.memory(
            bytes,
            width: 68,
            height: 54,
            fit: BoxFit.cover,
            cacheWidth: 160,
            errorBuilder: (_, _, _) => _letterAvatar(p),
          ),
        ),
      );
    }
    return _letterAvatar(p);
  }

  Widget _letterAvatar(Product p) => Container(
    width: 68,
    height: 54,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      gradient: AppTheme.sectionGradients[3],
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: AppTheme.goldBright.withValues(alpha: 0.8),
        width: 1.4,
      ),
    ),
    child: Text(
      p.name.isEmpty ? '؟' : p.name[0],
      style: const TextStyle(
        color: Colors.white,
        fontSize: 22,
        fontWeight: FontWeight.w900,
      ),
    ),
  );
}

class ProductFormScreen extends StatefulWidget {
  const ProductFormScreen({super.key, this.product});
  final Product? product;
  @override
  State<ProductFormScreen> createState() => _ProductFormScreenState();
}

class _ProductFormScreenState extends State<ProductFormScreen> {
  late final TextEditingController _name;
  late final TextEditingController _price;
  late final TextEditingController _cost;
  late final TextEditingController _stock;
  late final TextEditingController _threshold;
  late final TextEditingController _barcode;
  late final TextEditingController _category;
  String _unit = 'كجم';
  String _imageBase64 = '';
  bool _saving = false;
  bool _picking = false;
  bool _favorite = false;

  @override
  void initState() {
    super.initState();
    final Product? p = widget.product;
    _name = TextEditingController(text: p?.name ?? '');
    _price = TextEditingController(text: p == null ? '' : _qty(p.price));
    _cost = TextEditingController(text: p == null ? '0' : _qty(p.cost));
    _stock = TextEditingController(text: p == null ? '0' : _qty(p.stock));
    _threshold = TextEditingController(
      text: p == null ? '5' : _qty(p.lowThreshold),
    );
    _barcode = TextEditingController(text: p?.barcode ?? '');
    _category = TextEditingController(text: p?.category ?? '');
    _unit = p?.unit ?? 'كجم';
    _imageBase64 = p?.imageBase64 ?? '';
    _favorite = p?.favorite ?? false;
    _restoreLostImage();
  }

  /// أندرويد قد يقتل العملية أثناء منتقي الصور؛ نستعيد الصورة عند العودة.
  Future<void> _restoreLostImage() async {
    try {
      final LostDataResponse lost = await ImagePicker().retrieveLostData();
      final XFile? file = lost.file;
      if (file != null && mounted) await _applyPicked(file);
    } catch (e, st) {
      await ErrorLog.record('استعادة صورة مفقودة', e, st);
    }
  }

  @override
  void dispose() {
    for (final TextEditingController c in <TextEditingController>[
      _name,
      _price,
      _cost,
      _stock,
      _threshold,
      _barcode,
      _category,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickImage() async {
    if (_picking) return;
    setState(() => _picking = true);
    try {
      // منتقي صور النظام (Photo Picker) بدل ACTION_GET_CONTENT،
      // وبدون maxWidth/imageQuality حتى لا يعمل مصغّر الإضافة الأصلي
      // الذي يفكّ الصورة كاملة الحجم ويقتل العملية مع الصور الكبيرة.
      final ImagePickerPlatform platform = ImagePickerPlatform.instance;
      if (platform is ImagePickerAndroid) {
        platform.useAndroidPhotoPicker = true;
      }
      final XFile? file = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        requestFullMetadata: false,
      );
      if (file == null || !mounted) return;
      await _applyPicked(file);
    } on PlatformException catch (e, st) {
      await ErrorLog.record('اختيار صورة منتج', e, st);
      if (mounted) _msg('تعذّر فتح معرض الصور، حاول مرة أخرى');
    } catch (e, st) {
      await ErrorLog.record('اختيار صورة منتج', e, st);
      if (mounted) _msg('تعذّرت إضافة الصورة، جرّب صورة أخرى');
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _applyPicked(XFile file) async {
    try {
      final Uint8List bytes = await file.readAsBytes();
      if (bytes.isEmpty) {
        if (mounted) _msg('الصورة فارغة، جرّب صورة أخرى');
        return;
      }
      if (bytes.length > 30 * 1024 * 1024) {
        if (mounted) _msg('الصورة كبيرة جدًا، جرّب صورة أصغر');
        return;
      }
      final Uint8List small = await downscaleProductImage(bytes);
      if (!mounted) return;
      setState(() => _imageBase64 = base64Encode(small));
      _msg('أُضيفت صورة المنتج ✅');
    } catch (e, st) {
      await ErrorLog.record('معالجة صورة منتج', e, st);
      if (mounted) _msg('هذه الصورة غير مدعومة، جرّب صورة JPG أو PNG');
    }
  }

  Future<void> _save() async {
    if (_name.text.trim().isEmpty) {
      _msg('أدخل اسم المنتج');
      return;
    }
    setState(() => _saving = true);
    try {
      await context.read<DebtStore>().upsertProduct(
        Product(
          id: widget.product?.id ?? '',
          name: _name.text.trim(),
          price: _num(_price.text),
          cost: _num(_cost.text),
          unit: _unit,
          stock: _num(_stock.text),
          lowThreshold: _num(_threshold.text),
          barcode: _barcode.text.trim(),
          category: _category.text.trim(),
          imageBase64: _imageBase64,
          favorite: _favorite,
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        _msg('تعذّر حفظ المنتج، حاول مرة أخرى');
      }
    }
  }

  /// مسح باركود بالكاميرا وملء حقل الباركود بالنتيجة.
  Future<void> _scanBarcode() async {
    final String? code = await Navigator.push<String>(
      context,
      MaterialPageRoute<String>(builder: (_) => const BarcodeScannerScreen()),
    );
    if (!mounted || code == null || code.trim().isEmpty) return;
    setState(() => _barcode.text = code.trim());
  }

  void _msg(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Widget _preview() {
    final Uint8List? bytes = decodeProductImage(_imageBase64);
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: BoxFit.cover,
        cacheWidth: 540,
        errorBuilder: (_, _, _) => _previewPlaceholder(),
      );
    }
    return _previewPlaceholder();
  }

  Widget _previewPlaceholder() => Container(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        colors: <Color>[Color(0xFFECFDF5), Color(0xFFFAEFCB)],
      ),
    ),
    alignment: Alignment.center,
    child: const Icon(
      Icons.add_a_photo_rounded,
      size: 38,
      color: AppTheme.emeraldRich,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final bool isNew = widget.product == null;
    return Scaffold(
      appBar: AppBar(title: Text(isNew ? 'منتج جديد' : 'تعديل منتج')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: <Widget>[
          Center(
            child: GestureDetector(
              onTap: _picking ? null : _pickImage,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: SizedBox(width: 180, height: 135, child: _preview()),
              ),
            ),
          ),
          const SizedBox(height: 6),
          Center(
            child: Text(
              _picking ? 'جارٍ فتح الصور…' : 'اضغط لإضافة صورة (اختياري)',
            ),
          ),
          if (_imageBase64.isNotEmpty)
            Center(
              child: TextButton.icon(
                onPressed: () => setState(() => _imageBase64 = ''),
                icon: const Icon(Icons.delete_outline_rounded),
                label: const Text('حذف الصورة'),
              ),
            ),
          const SizedBox(height: 10),
          _field(_name, 'اسم المنتج'),
          _field(_price, 'السعر شامل الضريبة (ر.س)', number: true),
          _field(_cost, 'التكلفة (ر.س)', number: true),
          const Text(
            'الوحدة',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final String u in <String>['كجم', 'حبة'])
                ChoiceChip(
                  label: Text(u),
                  selected: _unit == u,
                  onSelected: (_) => setState(() => _unit = u),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(child: _field(_stock, 'المخزون', number: true)),
              const SizedBox(width: 10),
              Expanded(
                child: _field(_threshold, 'حد تنبيه المخزون', number: true),
              ),
            ],
          ),
          _field(
            _barcode,
            'الباركود (اختياري)',
            suffix: IconButton(
              icon: const Icon(Icons.qr_code_scanner_rounded),
              tooltip: 'مسح الباركود بالكاميرا',
              onPressed: _scanBarcode,
            ),
          ),
          _field(_category, 'التصنيف (اختياري)'),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('⭐ منتج مفضّل'),
            value: _favorite,
            onChanged: (bool v) => setState(() => _favorite = v),
          ),
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_rounded),
            label: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ المنتج'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 54),
            ),
          ),
          if (!isNew) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () async {
                final bool? ok = await showDialog<bool>(
                  context: context,
                  builder: (BuildContext ctx) => AlertDialog(
                    title: const Text('حذف المنتج؟'),
                    content: Text(
                      'سيُحذف «${widget.product!.name}» من المنتجات.',
                    ),
                    actions: <Widget>[
                      TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('إلغاء'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('حذف'),
                      ),
                    ],
                  ),
                );
                if (ok == true && context.mounted) {
                  await context.read<DebtStore>().deleteProduct(
                    widget.product!.id,
                  );
                  if (context.mounted) Navigator.pop(context);
                }
              },
              icon: const Icon(Icons.delete_outline_rounded),
              label: const Text('حذف المنتج'),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 52),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    bool number = false,
    Widget? suffix,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          suffixIcon: suffix,
        ),
      ),
    );
  }
}
