import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../../core/services/zatca_service.dart';

/// إعدادات المحل (ترويسة الفاتورة) + الربط مع هيئة الزكاة والضريبة (ZATCA).
class ShopZatcaScreen extends StatefulWidget {
  const ShopZatcaScreen({super.key});
  @override
  State<ShopZatcaScreen> createState() => _ShopZatcaScreenState();
}

class _ShopZatcaScreenState extends State<ShopZatcaScreen> {
  // Shop
  late final TextEditingController _shopName;
  late final TextEditingController _shopNameEn;
  late final TextEditingController _shopAddress;
  late final TextEditingController _shopPhone;
  late final TextEditingController _shopVat;
  // ZATCA form
  String _env = 'PRODUCTION';
  late final TextEditingController _orgName;
  late final TextEditingController _vatNumber;
  late final TextEditingController _crNumber;
  late final TextEditingController _street;
  late final TextEditingController _building;
  late final TextEditingController _district;
  late final TextEditingController _city;
  late final TextEditingController _postal;
  late final TextEditingController _activity;
  late final TextEditingController _deviceName;
  final TextEditingController _otp = TextEditingController();
  bool _busy = false;
  String _step = '';
  String _error = '';
  bool _seeded = false;

  @override
  void initState() {
    super.initState();
    final DebtStore store = context.read<DebtStore>();
    final ShopSettings shop = store.shopSettings;
    _shopName = TextEditingController(text: shop.name);
    _shopNameEn = TextEditingController(text: shop.nameEn);
    _shopAddress = TextEditingController(text: shop.address);
    _shopPhone = TextEditingController(text: shop.phone);
    _shopVat = TextEditingController(text: shop.vatNumber);
    _orgName = TextEditingController();
    _vatNumber = TextEditingController();
    _crNumber = TextEditingController();
    _street = TextEditingController();
    _building = TextEditingController();
    _district = TextEditingController();
    _city = TextEditingController();
    _postal = TextEditingController();
    _activity = TextEditingController();
    _deviceName = TextEditingController();
    ZatcaChannel.instance.onOnboardStep = (String step) {
      if (mounted) setState(() => _step = step);
    };
    store.refreshZatcaConfig().then((_) {
      if (mounted) _seedFromConfig();
    });
  }

  void _seedFromConfig() {
    if (_seeded) return;
    _seeded = true;
    final DebtStore store = context.read<DebtStore>();
    final ZatcaConfigInfo? cfg = store.zatcaConfig;
    setState(() {
      _env = cfg?.env ?? 'PRODUCTION';
      _orgName.text = (cfg?.orgName.isNotEmpty ?? false)
          ? cfg!.orgName
          : store.shopSettings.name;
      _vatNumber.text = (cfg?.vatNumber.isNotEmpty ?? false)
          ? cfg!.vatNumber
          : store.shopSettings.vatNumber;
      _crNumber.text = cfg?.crNumber ?? '';
      _street.text = cfg?.street ?? '';
      _building.text = cfg?.buildingNumber ?? '';
      _district.text = cfg?.district ?? '';
      _city.text = cfg?.city ?? '';
      _postal.text = cfg?.postalZone ?? '';
      _activity.text = cfg?.businessCategory ?? '';
      _deviceName.text = cfg?.deviceName ?? '';
    });
  }

  @override
  void dispose() {
    ZatcaChannel.instance.onOnboardStep = null;
    for (final TextEditingController c in <TextEditingController>[
      _shopName,
      _shopNameEn,
      _shopAddress,
      _shopPhone,
      _shopVat,
      _orgName,
      _vatNumber,
      _crNumber,
      _street,
      _building,
      _district,
      _city,
      _postal,
      _activity,
      _deviceName,
      _otp,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  void _msg(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _saveShop() async {
    await context.read<DebtStore>().saveShopSettings(
      ShopSettings(
        name: _shopName.text.trim(),
        nameEn: _shopNameEn.text.trim(),
        address: _shopAddress.text.trim(),
        phone: _shopPhone.text.trim(),
        vatNumber: _shopVat.text.trim(),
      ),
    );
    if (mounted) _msg('حُفظت إعدادات المحل ✅');
  }

  Future<void> _onboard() async {
    setState(() {
      _busy = true;
      _error = '';
      _step = '';
    });
    try {
      await context.read<DebtStore>().onboardZatca(
        form: <String, dynamic>{
          'env': _env,
          'orgName': _orgName.text.trim(),
          'vatNumber': _vatNumber.text.trim(),
          'crNumber': _crNumber.text.trim(),
          'street': _street.text.trim(),
          'buildingNumber': _building.text.trim(),
          'district': _district.text.trim(),
          'city': _city.text.trim(),
          'postalZone': _postal.text.trim(),
          'businessCategory': _activity.text.trim(),
          'deviceName': _deviceName.text.trim(),
        },
        otp: _otp.text.trim(),
      );
      if (!mounted) return;
      setState(() {
        _step =
            '✅ تم الربط مع الهيئة — الفواتير القادمة تُوقَّع وتُرسل تلقائيًا';
        _otp.clear();
      });
      _msg('تم الربط مع هيئة الزكاة والضريبة ✅');
    } on PlatformException catch (e) {
      if (mounted) {
        setState(() {
          _error = e.message ?? 'تعذر الربط مع الهيئة';
          _step = '';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '$e';
          _step = '';
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final ZatcaConfigInfo? cfg = store.zatcaConfig;
    final String status = cfg?.status ?? 'NOT_LINKED';
    final bool linked = status == 'PRODUCTION';

    return Scaffold(
      appBar: AppBar(title: const Text('المحل والربط مع الهيئة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: <Widget>[
          _sectionTitle('إعدادات المحل (تظهر في الفاتورة)'),
          _field(_shopName, 'اسم المحل'),
          _field(_shopNameEn, 'اسم المحل بالإنجليزي'),
          _field(_shopAddress, 'العنوان'),
          _field(_shopPhone, 'رقم الجوال', number: true),
          _field(_shopVat, 'الرقم الضريبي (15 رقمًا)', number: true),
          FilledButton.icon(
            onPressed: _saveShop,
            icon: const Icon(Icons.save_rounded),
            label: const Text('حفظ إعدادات المحل'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
            ),
          ),
          const SizedBox(height: 28),
          _sectionTitle('الربط مع هيئة الزكاة والضريبة والجمارك (ZATCA)'),
          Text(switch (status) {
            'PRODUCTION' when cfg?.enabled == true =>
              '✅ مربوط ومفعّل (${cfg!.envLabelAr}) — كل فاتورة تُوقَّع إلكترونيًا وتُرسل للهيئة تلقائيًا عند توفر النت، ورمز QR مرحلة ثانية.',
            'PRODUCTION' =>
              'الشهادة جاهزة لكن الإرسال موقوف من الزر تحت — فعّله حتى تُوقَّع الفواتير وتُرسل.',
            'COMPLIANCE' =>
              'بدأ الربط وحصلنا على شهادة الامتثال، وبقيت فحوصات الامتثال وشهادة الإنتاج. اضغط «إكمال الربط» (لا يحتاج OTP جديد).',
            'NEEDS_RELINK' =>
              '⚠️ هذه البيانات مستعادة من نسخة احتياطية. المفتاح الخاص لا يدخل النسخة الاحتياطية أمانًا، فالربط يحتاج OTP جديد من بوابة فاتورة. سلسلة الفواتير (العدّاد والهاش) محفوظة وتكمل من حيث وقفت.',
            _ =>
              'المرحلة الثانية (الربط والتكامل): الفواتير المبسطة تُوقَّع بختم تشفيري وتُبلَّغ للهيئة خلال 24 ساعة. البيع ما يوقف عند انقطاع النت — الفاتورة تُحفظ وتُرسل تلقائيًا عند عودة الاتصال.',
          }),
          if (store.zatcaAttentionCount > 0) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              '⚠️ عندك ${store.zatcaAttentionCount} فاتورة تحتاج متابعة مع الهيئة'
              '${store.sales.where((SaleInvoice s) => s.isOverdue).isNotEmpty ? '، منها ${store.sales.where((SaleInvoice s) => s.isOverdue).length} تجاوزت 24 ساعة بدون إرسال!' : '.'}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
          if ((cfg?.lastError.isNotEmpty ?? false) &&
              _error.isEmpty) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              cfg!.lastError,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'البيئة',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: <Widget>[
              for (final (String, String) e in <(String, String)>[
                ('SANDBOX', 'تجريبي (Sandbox)'),
                ('SIMULATION', 'محاكاة (Simulation)'),
                ('PRODUCTION', 'إنتاج (Production)'),
              ])
                ChoiceChip(
                  label: Text(e.$2),
                  selected: _env == e.$1,
                  onSelected: _busy ? null : (_) => setState(() => _env = e.$1),
                ),
            ],
          ),
          if (_env != 'PRODUCTION') ...<Widget>[
            const SizedBox(height: 8),
            const Text(
              'هذه البيئة للتجربة فقط — فواتيرها لا تُحتسب عند الهيئة. للربط الحقيقي اختر «إنتاج».',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
          const SizedBox(height: 10),
          _field(_orgName, 'اسم المنشأة الرسمي (كما في السجل)'),
          Row(
            children: <Widget>[
              Expanded(
                child: _field(
                  _vatNumber,
                  'الرقم الضريبي (15 رقمًا)',
                  number: true,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _field(_crNumber, 'السجل التجاري', number: true)),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(child: _field(_street, 'الشارع')),
              const SizedBox(width: 10),
              Expanded(
                child: _field(_building, 'رقم المبنى (4 أرقام)', number: true),
              ),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(child: _field(_district, 'الحي')),
              const SizedBox(width: 10),
              Expanded(child: _field(_city, 'المدينة')),
              const SizedBox(width: 10),
              Expanded(child: _field(_postal, 'الرمز البريدي', number: true)),
            ],
          ),
          Row(
            children: <Widget>[
              Expanded(
                child: _field(_activity, 'نوع النشاط (مثل: تجارة اللحوم)'),
              ),
              const SizedBox(width: 10),
              Expanded(child: _field(_deviceName, 'اسم الجهاز/الوحدة')),
            ],
          ),
          if (status != 'COMPLIANCE') ...<Widget>[
            _field(_otp, 'رمز OTP من بوابة فاتورة (6 أرقام)', number: true),
            const Text(
              'من أين تجيب OTP؟ ادخل بوابة فاتورة (fatoora.zatca.gov.sa) بحساب المنشأة ← «إعدادات الأجهزة» / Onboard new solution unit ← أنشئ رمز OTP جديدًا وأدخله هنا ثم اضغط بدء الربط مباشرة (الرمز يُستخدم مرة واحدة وصالح ساعة). لا تشارك الرمز مع أحد — يُدخل داخل التطبيق فقط.',
            ),
            const SizedBox(height: 10),
          ],
          if (_step.isNotEmpty) ...<Widget>[
            Row(
              children: <Widget>[
                if (_busy) ...<Widget>[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Text(
                    _step,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          if (_error.isNotEmpty) ...<Widget>[
            Text(
              _error,
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
          ],
          FilledButton.icon(
            onPressed: _busy ? null : _onboard,
            icon: const Icon(Icons.link_rounded),
            label: Text(
              _busy
                  ? 'جارٍ الربط مع الهيئة…'
                  : switch (status) {
                      'COMPLIANCE' =>
                        'إكمال الربط (فحوصات الامتثال + شهادة الإنتاج)',
                      'PRODUCTION' => 'إعادة الربط بـ OTP جديد',
                      _ => 'بدء الربط مع الهيئة',
                    },
            ),
            style: FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 54),
            ),
          ),
          if (linked) ...<Widget>[
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('توقيع الفواتير وإرسالها للهيئة تلقائيًا'),
              subtitle: const Text(
                'إيقافه يعني فواتير بدون ختم تشفيري ولا إبلاغ — لا توقفه إلا لسبب واضح.',
              ),
              value: cfg?.enabled ?? false,
              onChanged: (bool v) => store.setZatcaEnabled(v),
            ),
            OutlinedButton.icon(
              onPressed: () async {
                final String? message = await store.sendPendingToZatca();
                if (context.mounted && message != null) _msg(message);
              },
              icon: const Icon(Icons.send_rounded),
              label: Text(
                'إرسال الفواتير المعلّقة الآن (${store.zatcaPendingCount})',
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'عدّاد الفواتير الإلكترونية (ICV): ${cfg?.lastIcv ?? 0} · البيئة: ${cfg?.envLabelAr ?? ''}',
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            'المفتاح الخاص وسر الشهادة مشفّرة بمفتاح الجهاز (Android Keystore) ولا تدخل النسخة الاحتياطية ولا نسخة أندرويد الاحتياطية.',
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        text,
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
      ),
    );
  }

  Widget _field(TextEditingController c, String label, {bool number = false}) {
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
        ),
      ),
    );
  }
}
