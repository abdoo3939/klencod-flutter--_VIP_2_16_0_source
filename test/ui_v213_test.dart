import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/clients/clients_screen.dart';
import 'package:app/features/common/premium_widgets.dart';
import 'package:app/features/products/products_screen.dart';
import 'package:app/features/reports/reports_screen.dart';
import 'package:app/features/sales/sales_screen.dart';
import 'package:app/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v2.13.0: كل الصفحات بنفس أسلوب الرئيسية المرتبة v2.11.0 —
/// نصوص كاملة لا تُقصّ بنقاط بعرض 360 وخط أكبر (1.3)، وبطاقات أعرض وأقصر.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  const String longClient = 'عبدالرحمن محمد عبدالله القاضي الطويل جدًا';
  const String longProduct = 'لحم حاشي بلدي فاخر جدًا من المزرعة';

  Future<void> pump360(
    WidgetTester tester,
    DebtStore store,
    Widget page,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: MaterialApp(
          theme: AppTheme.light(),
          builder: (BuildContext c, Widget? child) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: page),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  }

  void expectNoEllipsis(WidgetTester tester) {
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      // نص تلميح حقل البحث يضبطه إطار Flutter نفسه بـ ellipsis؛
      // التلميحات قُصّرت في التطبيق لتظهر كاملة، والفحص لبقية النصوص.
      if ((t.data ?? '').startsWith('ابحث') ||
          (t.data ?? '').startsWith('بحث بالاسم')) {
        continue;
      }
      expect(
        t.overflow,
        isNot(TextOverflow.ellipsis),
        reason: 'نص مقصوص بنقاط: ${t.data}',
      );
    }
  }

  Client overdueClient() => Client(
    id: 'c1',
    ledgerNumber: '1',
    pageNumber: '1',
    name: longClient,
    phone: '0500000000',
    debtStartDate: DateTime.now().subtract(const Duration(days: 40)),
    salaryType: SalaryType.privateSector,
    deliveryDate: DateTime.now().subtract(const Duration(days: 10)),
    debts: <DebtEntry>[
      DebtEntry(
        id: 'd1',
        description: 'لحم',
        amount: 12345,
        createdAt: DateTime.now().subtract(const Duration(days: 40)),
        dueDate: DateTime.now().subtract(const Duration(days: 10)),
      ),
    ],
  );

  testWidgets('FitText: long text shrinks, never ellipsizes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 90,
            child: FitText(
              longClient,
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w900),
            ),
          ),
        ),
      ),
    );
    final Text t = tester.widget<Text>(find.text(longClient));
    expect(t.overflow, isNot(TextOverflow.ellipsis));
    expect(tester.getSize(find.byType(FitText)).width, lessThanOrEqualTo(90));
    expect(tester.takeException(), isNull);
  });

  testWidgets('clients 360+big font: full name/phone/balance, overdue badge', (
    WidgetTester tester,
  ) async {
    final DebtStore store = DebtStore();
    await tester.runAsync(() => store.upsertClient(overdueClient()));
    await pump360(tester, store, const ClientsScreen());
    expect(find.text(longClient), findsOneWidget);
    expect(find.text('0500000000'), findsOneWidget);
    expect(find.text('متأخر'), findsOneWidget);
    expect(find.text('المتبقي'), findsOneWidget);
    expect(find.text('الإجمالي'), findsOneWidget);
    expect(find.text('المدفوع'), findsOneWidget);
    expectNoEllipsis(tester);
  });

  testWidgets('products 360+big font: full name/price/stock, small star', (
    WidgetTester tester,
  ) async {
    final DebtStore store = DebtStore();
    await tester.runAsync(
      () => store.upsertProduct(
        Product(
          id: '',
          name: longProduct,
          price: 1234.5,
          unit: 'كجم',
          stock: 2,
          lowThreshold: 5,
          category: 'لحوم بلدية فاخرة',
          favorite: true,
        ),
      ),
    );
    await pump360(tester, store, const ProductsScreen());
    expect(find.text(longProduct), findsOneWidget);
    expect(find.textContaining('المخزون: 2 كجم'), findsOneWidget);
    expect(find.text('مخزون منخفض'), findsWidgets);
    expect(find.textContaining('1234.50'), findsWidgets);
    final Icon star = tester.widget<Icon>(find.byIcon(Icons.star_rounded));
    expect(star.size, 12, reason: 'النجمة صغيرة لا تغطي الصورة');
    expectNoEllipsis(tester);
  });

  testWidgets('POS 360+big font: 6 visible, search by calculator, cart bar', (
    WidgetTester tester,
  ) async {
    final DebtStore store = DebtStore();
    await tester.runAsync(() async {
      for (int i = 0; i < 8; i++) {
        await store.upsertProduct(
          Product(
            id: '',
            name: i == 0 ? longProduct : 'منتج رقم $i للبيع بالكيلو',
            price: 50 + i.toDouble(),
            unit: 'كجم',
            stock: 20,
            category: 'لحوم',
            favorite: i == 0,
          ),
        );
      }
    });
    await pump360(tester, store, SalesScreen(onCalculatorTap: () {}));
    // البحث بجانب الحاسبة في صف واحد.
    expect(find.byIcon(Icons.calculate_outlined), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    final double searchY = tester.getCenter(find.byType(TextField)).dy;
    final double calcY = tester
        .getCenter(find.byIcon(Icons.calculate_outlined))
        .dy;
    expect((searchY - calcY).abs(), lessThan(4));
    // 6 منتجات على الأقل ظاهرة كاملة داخل الشاشة دون تمرير.
    expect(find.text(longProduct), findsOneWidget);
    int visible = 0;
    for (final Element e in find.byType(FadeSlideIn).evaluate()) {
      final Rect r = tester.getRect(find.byWidget(e.widget));
      if (r.top >= 0 && r.bottom <= 740) visible++;
    }
    expect(visible, greaterThanOrEqualTo(6));
    expect(find.textContaining('السلة فارغة'), findsOneWidget);
    expect(find.text('متوفر'), findsWidgets);
    expectNoEllipsis(tester);

    // حوار الكمية: لا كيبورد تلقائي، ونص المختار أبيض واضح.
    await tester.tap(find.text(longProduct));
    await tester.pumpAndSettle();
    expect(find.text('بالكيلو'), findsOneWidget);
    expect(find.text('بالسعر (ريال)'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.text('0.5 كجم'));
    await tester.pumpAndSettle();
    final Text picked = tester.widget<Text>(find.text('0.5 كجم'));
    expect(picked.style?.color, Colors.white);
    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.text('إضافة إلى السلة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('السلة • 1 صنف'), findsOneWidget);
    expect(find.text('إتمام البيع'), findsOneWidget);
    expectNoEllipsis(tester);
  });

  testWidgets('invoices 360+big font: colored stats, full rows', (
    WidgetTester tester,
  ) async {
    final DebtStore store = DebtStore();
    await tester.runAsync(() async {
      await store.addSale(
        items: <SaleItem>[
          SaleItem(name: longProduct, quantity: 2, price: 50, unit: 'كجم'),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.cash,
        newClientName: longClient,
      );
      await store.addSale(
        items: <SaleItem>[
          SaleItem(name: 'دجاج', quantity: 1, price: 18, unit: 'حبة'),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.card,
      );
    });
    await pump360(tester, store, const SalesScreen());
    await tester.tap(find.text('الفواتير'));
    await tester.pumpAndSettle();
    for (final String label in <String>[
      'مبيعات اليوم',
      'مبيعات الشهر',
      'كاش اليوم',
      'شبكة اليوم',
      'آجل اليوم',
      'سجل الفواتير',
      'INV-1',
      'INV-2',
      'كاش',
      'شبكة',
      'بيع يدوي',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text(longClient), findsOneWidget);
    expectNoEllipsis(tester);
  });

  testWidgets('reports 360+big font: colored stats, full labels/names', (
    WidgetTester tester,
  ) async {
    final DebtStore store = DebtStore();
    await tester.runAsync(() => store.upsertClient(overdueClient()));
    await pump360(tester, store, const ReportsScreen());
    for (final String label in <String>[
      'التقارير',
      'إجمالي الديون',
      'المدفوع',
      'المتبقي',
      'أعلى مديونية',
      'مصروفات اليوم',
      'ربح اليوم (مبيعات − مصروفات)',
      'الإغلاق اليومي',
      'المصروفات والموردين',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expectNoEllipsis(tester);
    await tester.scrollUntilVisible(
      find.text('أعلى العملاء مديونية'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    // اسم العميل كامل في الرسم (لا قصّ بـ substring) وفي الترتيب.
    expect(find.text(longClient), findsWidgets);
    expectNoEllipsis(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings 360+big font: colored sections, full texts, v2.13.0', (
    WidgetTester tester,
  ) async {
    final DebtStore store = DebtStore();
    await tester.runAsync(
      () => store.saveShopSettings(
        const ShopSettings(name: 'ملحمة رمز الميعاد التجارية الكبيرة'),
      ),
    );
    await pump360(tester, store, const SettingsScreen());
    expect(find.text('الحساب'), findsOneWidget);
    expect(find.text('تعديل الملف الشخصي'), findsOneWidget);
    expectNoEllipsis(tester);

    await tester.scrollUntilVisible(
      find.text('اسم المحل أعلى الشاشة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('المحل والمبيعات'), findsOneWidget);
    expect(find.text('ملحمة رمز الميعاد التجارية الكبيرة'), findsOneWidget);
    expect(find.text('إعدادات المحل والربط مع الهيئة'), findsOneWidget);
    expectNoEllipsis(tester);

    await tester.scrollUntilVisible(
      find.text('حجم الخط'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('المظهر والخط'), findsOneWidget);
    expect(find.text('الوضع الليلي الفاخر'), findsOneWidget);
    expect(find.text('حسب الجهاز'), findsWidgets);
    expect(find.text('ليلي زمردي'), findsOneWidget);
    expect(find.text('كبير جدًا'), findsOneWidget);
    expectNoEllipsis(tester);

    await tester.scrollUntilVisible(
      find.text('الإصدار 2.16.0'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('عن التطبيق'), findsOneWidget);
    expect(find.text('الإصدار 2.16.0'), findsOneWidget);
    expectNoEllipsis(tester);
    expect(tester.takeException(), isNull);
  });
}
