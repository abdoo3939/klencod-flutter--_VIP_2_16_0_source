import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/sales/sales_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v2.14.0: السلة وإتمام البيع وحوار كمية المنتج بهوية زمردية-ذهبية:
/// بطاقات أعرض وأقصر، عناوين حقول فوق الإطار، نصوص كاملة لا تُقصّ
/// ولا تلتف بشكل مكركب بعرض 360 وخط أكبر (1.3)، ونص المختار أبيض.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  const String longProduct = 'لحم خروف بلدي فاخر جدًا من المزرعة';

  Future<DebtStore> pumpPos(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await tester.runAsync(() async {
      await store.upsertProduct(
        Product(
          id: '',
          name: longProduct,
          price: 75,
          unit: 'كجم',
          stock: 1000,
          category: 'لحوم',
        ),
      );
      await store.upsertProduct(
        Product(
          id: '',
          name: 'دجاج كامل بلدي',
          price: 18,
          unit: 'حبة',
          stock: 30,
          category: 'دواجن',
        ),
      );
    });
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
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SalesScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return store;
  }

  void expectNoEllipsis(WidgetTester tester) {
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      if ((t.data ?? '').startsWith('ابحث')) continue;
      expect(
        t.overflow,
        isNot(TextOverflow.ellipsis),
        reason: 'نص مقصوص بنقاط: ${t.data}',
      );
    }
  }

  testWidgets('weight sheet 360+big font: emerald tabs/quick, white selected, '
      'no auto keyboard, full texts', (WidgetTester tester) async {
    await pumpPos(tester);
    await tester.tap(find.text(longProduct));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // رأس المنتج كامل + شرائح سعر/مخزون.
    expect(find.text(longProduct), findsWidgets);
    expect(find.textContaining('75.00 ر.س / كجم'), findsOneWidget);
    expect(find.textContaining('المخزون 1000 كجم'), findsOneWidget);
    // تبويبا بالكيلو/بالسعر + كميات سريعة + عنوان الحقل فوق الإطار.
    expect(find.text('بالكيلو'), findsOneWidget);
    expect(find.text('بالسعر (ريال)'), findsOneWidget);
    expect(find.text('كميات سريعة'), findsOneWidget);
    expect(find.text('الكمية بالكيلو (مثال: 0.75)'), findsOneWidget);
    expect(find.text('إضافة إلى السلة'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
    // المختار (1 كجم افتراضيًا) نصه أبيض واضح.
    final Text picked = tester.widget<Text>(find.text('1 كجم'));
    expect(picked.style?.color, Colors.white);
    // اختيار كمية سريعة أخرى يبيضّ نصها دون فتح الكيبورد.
    await tester.tap(find.text('0.5 كجم'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('0.5 كجم')).style?.color,
      Colors.white,
    );
    expect(tester.testTextInput.isVisible, isFalse);
    // بالسعر: تبويب مختار أبيض + مبالغ سريعة + عنوان مبلغ.
    await tester.tap(find.text('بالسعر (ريال)'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('بالسعر (ريال)')).style?.color,
      Colors.white,
    );
    expect(find.text('مبالغ سريعة'), findsOneWidget);
    expect(find.text('المبلغ بالريال (مثال: 200)'), findsOneWidget);
    await tester.tap(find.text('200 ريال'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<Text>(find.text('200 ريال')).style?.color,
      Colors.white,
    );
    expect(tester.testTextInput.isVisible, isFalse);
    expectNoEllipsis(tester);
    await tester.tap(find.text('إضافة إلى السلة'));
    await tester.pumpAndSettle();
    expect(find.textContaining('السلة • 1 صنف'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cart checkout 360+big font: full summary/payment/labels, '
      'edit-qty dialog, no overflow', (WidgetTester tester) async {
    await pumpPos(tester);
    await tester.tap(find.text(longProduct));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إضافة إلى السلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إتمام البيع'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('السلة وإتمام البيع'), findsOneWidget);
    expect(find.text('1 صنف في السلة'), findsOneWidget);
    expect(find.text('أصناف السلة'), findsOneWidget);
    expect(find.text(longProduct), findsOneWidget);
    // عنوان الخصم فوق الإطار (نص مستقل، لا عنوان عائم).
    expect(find.text('خصم على الفاتورة (ر.س)'), findsOneWidget);
    for (final TextField f in tester.widgetList<TextField>(
      find.byType(TextField),
    )) {
      expect(f.decoration?.labelText, isNull);
    }
    // طرق الدفع الأربع كاملة، والمختار (كاش) نصه أبيض.
    await tester.scrollUntilVisible(
      find.text('طريقة الدفع').last,
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    for (final String label in <String>[
      'كاش',
      'شبكة',
      'آجل',
      'مختلط (كاش + شبكة)',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(tester.widget<Text>(find.text('كاش')).style?.color, Colors.white);
    // مختلط: عنوان مبلغ الكاش فوق الإطار.
    await tester.tap(find.text('مختلط (كاش + شبكة)'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('مبلغ الكاش (ر.س) — الباقي شبكة'),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.text('مختلط (كاش + شبكة)')).style?.color,
      Colors.white,
    );
    // آجل: عنوان العميل لازم.
    await tester.tap(find.text('آجل'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('العميل (لازم للآجل)'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('العميل (لازم للآجل)'), findsOneWidget);
    // ملخص الفاتورة: عناوين كاملة سطر واحد.
    await tester.scrollUntilVisible(
      find.text('ملخص الفاتورة'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    for (final String label in <String>[
      'مجموع الأصناف (شامل الضريبة)',
      'المجموع (غير شامل الضريبة)',
      'ضريبة (15%)',
      'الإجمالي',
      'المدفوع',
      'المتبقي (آجل)',
      'حفظ الفاتورة وإتمام البيع',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expectNoEllipsis(tester);
    expect(tester.takeException(), isNull);

    // حوار تعديل كمية السلة بنفس الأسلوب.
    await tester.scrollUntilVisible(
      find.byIcon(Icons.tune_rounded),
      -200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await tester.pumpAndSettle();
    expect(find.textContaining('كمية $longProduct'), findsOneWidget);
    expect(find.text('بالكيلو'), findsOneWidget);
    expect(find.text('بالسعر (ريال)'), findsOneWidget);
    expect(find.text('الكمية (كجم)'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('بالكيلو')).style?.color,
      Colors.white,
    );
    expect(tester.testTextInput.isVisible, isFalse);
    expectNoEllipsis(tester);
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(find.text('السلة وإتمام البيع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
