import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/sales/sales_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('invoices page: stats, compact rows, badges, manual sale', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await store.addSale(
      items: <SaleItem>[
        SaleItem(name: 'كبدة حاشي', quantity: 1, price: 30, unit: 'كجم'),
      ],
      discount: 0,
      paymentMethod: PaymentMethod.cash,
      newClientName: 'عبدالرحمن القاضي اسم طويل جدًا للتجربة',
    );
    await store.addSale(
      items: <SaleItem>[
        SaleItem(name: 'لحم حاشي', quantity: 2, price: 50, unit: 'كجم'),
      ],
      discount: 0,
      paymentMethod: PaymentMethod.card,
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
    await tester.tap(find.text('الفواتير'));
    await tester.pumpAndSettle();

    expect(find.text('مبيعات اليوم'), findsOneWidget);
    expect(find.text('مبيعات الشهر'), findsOneWidget);
    expect(find.text('كاش اليوم'), findsOneWidget);
    expect(find.text('شبكة اليوم'), findsOneWidget);
    expect(find.text('آجل اليوم'), findsOneWidget);
    expect(find.text('سجل الفواتير'), findsOneWidget);
    expect(find.text('INV-1'), findsOneWidget);
    expect(find.text('INV-2'), findsOneWidget);
    // v2.13.0: اسم العميل كامل يصغّر نفسه، لا يُقصّ بنقاط.
    final Text client = tester.widget<Text>(
      find.textContaining('عبدالرحمن القاضي'),
    );
    expect(client.maxLines, 1);
    expect(client.overflow, isNot(TextOverflow.ellipsis));
    expect(client.softWrap, isFalse);
    // شارتا دفع ملونتان، ولا صيغة PM الملخبطة.
    expect(find.text('كاش'), findsOneWidget);
    expect(find.text('شبكة'), findsOneWidget);
    expect(find.textContaining('PM'), findsNothing);
    expect(find.textContaining('صنف'), findsWidgets);
    expect(find.text('بيع يدوي'), findsOneWidget);
    expect(find.text('الكل'), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // فلتر اليوم يعمل والفواتير باقية (أُنشئت اليوم).
    await tester.tap(find.text('اليوم'));
    await tester.pumpAndSettle();
    expect(find.text('INV-1'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
