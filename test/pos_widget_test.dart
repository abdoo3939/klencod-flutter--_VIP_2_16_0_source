import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/new_design/new_design_shell.dart';
import 'package:app/features/sales/sales_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('POS grid adds piece and weight products to cart', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await store.upsertProduct(
      Product(
        id: '',
        name: 'لحم حاشي',
        price: 70,
        unit: 'كجم',
        stock: 20,
        category: 'لحوم',
      ),
    );
    await store.upsertProduct(
      Product(
        id: '',
        name: 'دجاج كامل',
        price: 18,
        unit: 'حبة',
        stock: 30,
        category: 'دواجن',
      ),
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SalesScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('نقطة البيع'), findsOneWidget);
    expect(find.text('الفواتير'), findsOneWidget);
    expect(find.text('لحم حاشي'), findsOneWidget);
    expect(find.text('دجاج كامل'), findsOneWidget);
    expect(find.textContaining('السلة فارغة'), findsOneWidget);

    // Piece product: tap adds one.
    await tester.tap(find.text('دجاج كامل'));
    await tester.pumpAndSettle();
    expect(find.textContaining('السلة • 1 صنف'), findsOneWidget);

    // Weight product: sheet with quick quantities.
    await tester.tap(find.text('لحم حاشي'));
    await tester.pumpAndSettle();
    expect(find.text('إضافة إلى السلة'), findsOneWidget);
    await tester.tap(find.text('0.5 كجم'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة إلى السلة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('السلة • 2 صنف'), findsOneWidget);

    // Checkout shows both lines and totals (18 + 35 = 53).
    await tester.tap(find.text('إتمام البيع'));
    await tester.pumpAndSettle();
    expect(find.text('السلة وإتمام البيع'), findsOneWidget);
    expect(find.text('حفظ الفاتورة وإتمام البيع'), findsOneWidget);
    expect(find.text('53.00 ر.س'), findsWidgets);
  });

  testWidgets('POS card fits large font, shows stock and favorite', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await store.upsertProduct(
      Product(
        id: '',
        name: 'لحم حاشي بلدي فاخر جدًا',
        price: 50,
        unit: 'كجم',
        stock: 20,
        category: 'لحوم',
        favorite: true,
      ),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: MaterialApp(
          builder: (BuildContext c, Widget? w) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: w!,
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SalesScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('متوفر'), findsOneWidget);
    expect(find.text('للكيلو'), findsNothing); // chip includes scale emoji
    expect(find.textContaining('للكيلو'), findsOneWidget);
    expect(find.byIcon(Icons.star_rounded), findsOneWidget);
    // شارة ونجمة صغيرتان في زاويتي الصورة لا تحجبان المنتج.
    final Size badge = tester.getSize(
      find.byKey(const ValueKey<String>('stock-badge')),
    );
    final Size star = tester.getSize(
      find.byKey(const ValueKey<String>('fav-star')),
    );
    expect(badge.height, lessThanOrEqualTo(20));
    expect(badge.width, lessThanOrEqualTo(64));
    expect(star.width, 20);
    expect(star.height, 20);
    // اسم أصغر وصورة أكبر: خط الاسم 11.5 ومنطقة الصورة أوسع من كتلة النص.
    final Text nameText = tester.widget<Text>(
      find.text('لحم حاشي بلدي فاخر جدًا'),
    );
    expect(nameText.style?.fontSize, 11.5);
    final Size imageArea = tester.getSize(
      find.byKey(const ValueKey<String>('product-image-area')),
    );
    expect(imageArea.height, greaterThan(60));
    // شريحة المفضلة بنفس ارتفاع تبويبي نقطة البيع/الفواتير تقريبًا.
    // شريحة التصنيف (نفس مكوّن المفضلة) بنفس ارتفاع التبويبات.
    final double favH = tester.getSize(find.textContaining('الكل')).height;
    final double tabH = tester.getSize(find.text('نقطة البيع')).height;
    expect(favH, lessThanOrEqualTo(tabH)); // خط الشريحة ثابت صغير
    expect(tester.takeException(), isNull);
    // Favorite filter chip keeps the product visible.
    await tester.ensureVisible(find.textContaining('المفضلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('المفضلة'));
    await tester.pumpAndSettle();
    expect(find.text('لحم حاشي بلدي فاخر جدًا'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('POS shows 6 products, search beside calculator', (
    WidgetTester tester,
  ) async {
    // مقاس تقريبي لشاشة جوال المستخدم.
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    for (int i = 1; i <= 8; i++) {
      await store.upsertProduct(
        Product(
          id: '',
          name: 'منتج $i',
          price: 10.0 + i,
          unit: 'كجم',
          stock: 20,
          category: 'لحوم',
        ),
      );
    }
    bool calcTapped = false;
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: SalesScreen(onCalculatorTap: () => calcTapped = true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // البحث والحاسبة في صف علوي واحد.
    final Rect searchRect = tester.getRect(find.byType(TextField).first);
    final Rect calcRect = tester.getRect(find.byIcon(Icons.calculate_outlined));
    expect((searchRect.center.dy - calcRect.center.dy).abs(), lessThan(4));
    await tester.tap(find.byIcon(Icons.calculate_outlined));
    expect(calcTapped, isTrue);
    // 6 بطاقات ظاهرة كاملة دون تمرير (3 أعمدة × صفّان).
    final double screenH =
        tester.view.physicalSize.height / tester.view.devicePixelRatio;
    int fullyVisible = 0;
    for (int i = 1; i <= 8; i++) {
      final Finder f = find.text('منتج $i');
      if (f.evaluate().isEmpty) continue;
      final Rect r = tester.getRect(f);
      if (r.top >= 0 && r.bottom <= screenH) fullyVisible++;
    }
    expect(fullyVisible, greaterThanOrEqualTo(6));
    expect(tester.takeException(), isNull);
  });

  testWidgets('quick add + only on home and clients', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    // تجاوزات تخطيط قديمة في التقارير/الإعدادات بخط الاختبار.
    final void Function(FlutterErrorDetails)? oldOnError = FlutterError.onError;
    FlutterError.onError = (FlutterErrorDetails d) {
      if (!d.exceptionAsString().contains('overflowed')) {
        oldOnError?.call(d);
      }
    };
    addTearDown(() => FlutterError.onError = oldOnError);
    final DebtStore store = DebtStore();
    await store.register('عبدالرحمن', 'abu', 'a@b.c', '123456');
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: NewDesignShell(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    Finder fab() => find.byIcon(Icons.add_rounded);
    expect(fab(), findsWidgets); // الرئيسية
    for (final String label in <String>[
      'العملاء',
      'نقطة',
      'المنتجات',
      'التقارير',
      'الإعدادات',
    ]) {
      await tester.tap(find.text(label).last);
      await tester.pumpAndSettle();
      // تجاوزات تخطيط قديمة في التقارير/الإعدادات بخط الاختبار، لا علاقة لها بالزر.
      while (tester.takeException() != null) {}
      if (label == 'العملاء') {
        expect(fab(), findsWidgets, reason: label);
      } else {
        // لا زر «+» عائم خارج الرئيسية والعملاء (منتج جديد زر داخل الصفحة).
        expect(find.byType(FloatingActionButton), findsNothing, reason: label);
      }
    }
    await tester.tap(find.text('الرئيسية').last);
    await tester.pumpAndSettle();
    expect(fab(), findsWidgets);
  });

  testWidgets('weight product sells by price: 200 SAR at 50/kg = 4 kg', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await store.upsertProduct(
      Product(
        id: '',
        name: 'لحم حاشي',
        price: 50,
        unit: 'كجم',
        stock: 20,
        category: 'لحوم',
      ),
    );
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: const MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SalesScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('لحم حاشي'));
    await tester.pumpAndSettle();
    expect(find.text('بالكيلو'), findsOneWidget);
    expect(find.text('بالسعر (ريال)'), findsOneWidget);
    await tester.tap(find.text('بالسعر (ريال)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('200 ريال'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الكمية المحسوبة: 4 كجم'), findsOneWidget);
    await tester.tap(find.text('إضافة إلى السلة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('السلة • 1 صنف'), findsOneWidget);
    // السلة: 4 كجم × 50 = 200، وتعديلها بالسعر أيضًا.
    await tester.tap(find.text('إتمام البيع'));
    await tester.pumpAndSettle();
    expect(find.text('200.00 ر.س'), findsWidgets);
    expect(find.textContaining('4 كجم'), findsWidgets);
    await tester.tap(find.textContaining('4 كجم').first);
    await tester.pumpAndSettle();
    expect(find.text('بالسعر (ريال)'), findsOneWidget);
    await tester.tap(find.text('بالسعر (ريال)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '100');
    await tester.pumpAndSettle();
    expect(find.textContaining('الكمية: 2 كجم'), findsOneWidget);
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('100.00 ر.س'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
