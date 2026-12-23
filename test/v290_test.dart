import 'dart:convert';

import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/pre_orders/pre_orders_screen.dart';
import 'package:app/features/search/global_search_screen.dart';
import 'package:app/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(DebtStore store, Widget child, {bool dark = false}) {
  return ChangeNotifierProvider<DebtStore>.value(
    value: store,
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: dark ? ThemeMode.dark : ThemeMode.light,
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    ),
  );
}

PreOrder _order({
  String id = 'po1',
  PreOrderStatus status = PreOrderStatus.ready,
  DateTime? pickup,
}) {
  return PreOrder(
    id: id,
    clientName: 'أبو فهد',
    clientPhone: '0500000002',
    items: <PreOrderItem>[
      PreOrderItem(name: 'حاشي', quantity: 1, unit: 'ذبيحة', price: 1200),
      PreOrderItem(name: 'كبدة', quantity: 2, unit: 'كجم', price: 50),
    ],
    cuttingNote: 'تقطيع ثلاجة',
    pickupAt: pickup ?? DateTime.now(),
    deposit: 300,
    status: status,
    createdAt: DateTime.now(),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    GoogleFonts.config.allowRuntimeFetching = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (MethodCall call) async => null,
        );
  });

  test('pre-order totals, remaining, status codes, share text', () {
    final PreOrder o = _order();
    expect(o.total, 1300);
    expect(o.remaining, 1000);
    expect(PreOrderStatus.ready.label, 'جاهز');
    expect(PreOrderStatusX.fromCode('preparing'), PreOrderStatus.preparing);
    expect(PreOrderStatusX.fromCode(null), PreOrderStatus.newOrder);
    final String text = o.toShareText(shopName: 'ملحمة رمز الميعاد');
    expect(text, contains('تأكيد طلب مسبق'));
    expect(text, contains('العربون المدفوع: 300.00'));
    expect(text, contains('المتبقي عند الاستلام: 1000.00'));
    final PreOrder back = PreOrder.fromJson(
      jsonDecode(jsonEncode(o.toJson())) as Map<String, dynamic>,
    );
    expect(back.items.length, 2);
    expect(back.cuttingNote, 'تقطيع ثلاجة');
  });

  test(
    'store: upsert numbering, today alert, convert ready with deposit, backup v5',
    () async {
      final DebtStore store = DebtStore();
      await store.initialize();
      final PreOrder saved = await store.upsertPreOrder(_order());
      expect(saved.number, 1);
      expect(store.todayPreOrders.length, 1);
      expect(
        store.appAlerts.map((AppAlert a) => a.kind),
        contains('pre_orders'),
      );

      // Not-ready orders cannot convert.
      await store.upsertPreOrder(
        _order(id: 'po2', status: PreOrderStatus.preparing),
      );
      await expectLater(
        store.convertPreOrderToSale('po2', paymentMethod: PaymentMethod.cash),
        throwsStateError,
      );

      final SaleInvoice invoice = await store.convertPreOrderToSale(
        'po1',
        paymentMethod: PaymentMethod.cash,
      );
      expect(invoice.total, 1300);
      expect(invoice.prepaidAmount, 300);
      expect(invoice.cashAmount, 1000);
      expect(invoice.paidAmount, 1300);
      expect(invoice.debtAmount, 0);
      final PreOrder done = store.preOrders.firstWhere(
        (PreOrder o) => o.id == 'po1',
      );
      expect(done.status, PreOrderStatus.delivered);
      expect(done.convertedSaleId, invoice.id);
      await expectLater(
        store.convertPreOrderToSale('po1', paymentMethod: PaymentMethod.cash),
        throwsStateError,
      );

      // Backup v5 carries pre-orders; old backup keeps them.
      final String exported = store.exportJsonString();
      final Map<String, dynamic> decoded =
          jsonDecode(exported) as Map<String, dynamic>;
      expect(decoded['version'], 5);
      expect((decoded['preOrders'] as List<dynamic>).length, 2);
      final DebtStore restored = DebtStore();
      await restored.importJsonString(exported);
      expect(restored.preOrders.length, 2);
      expect(restored.sales.single.prepaidAmount, 300);
      await restored.importJsonString(
        jsonEncode(<String, dynamic>{
          'version': 4,
          'clients': <dynamic>[],
          'sales': <dynamic>[],
        }),
      );
      expect(restored.preOrders.length, 2);

      // Theme + font preferences persist in the store.
      await store.setThemeModeSetting('dark');
      await store.setFontScaleSetting(1.15);
      expect(store.themeModeSetting, 'dark');
      expect(store.fontScaleSetting, 1.15);
    },
  );

  testWidgets('pre-orders screen: card, filters, convert button', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await store.upsertPreOrder(_order());
    await tester.pumpWidget(_app(store, const PreOrdersScreen()));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('الطلبات المسبقة'), findsOneWidget);
    expect(find.text('أبو فهد'), findsOneWidget);
    expect(find.text('جاهز'), findsWidgets);
    expect(find.text('تحويل لبيع'), findsOneWidget);
    expect(find.text('طلبات اليوم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('global search finds client, product, invoice, pre-order', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    // Seeding does real async IO (prefs/reminders): run outside fake async.
    await tester.runAsync(() async {
      await store.initialize();
      await store.upsertPreOrder(_order());
      await store.addSale(
        items: <SaleItem>[
          SaleItem(name: 'لحم حاشي', quantity: 1, price: 50, unit: 'كجم'),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.cash,
        newClientName: 'أبو فهد',
        newClientPhone: '0500000002',
      );
    });
    await tester.pumpWidget(_app(store, const GlobalSearchScreen()));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'أبو فهد');
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('العملاء'), findsOneWidget);
    expect(find.text('الفواتير'), findsOneWidget);
    expect(find.text('الطلبات المسبقة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings: appearance section, dark + font chips, v2.15.0', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await tester.pumpWidget(_app(store, const SettingsScreen(), dark: true));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('المظهر والخط'), 300);
    await tester.pumpAndSettle();
    expect(find.text('الوضع الليلي الفاخر'), findsOneWidget);
    expect(find.text('ليلي زمردي'), findsOneWidget);
    expect(find.text('حجم الخط'), findsOneWidget);
    await tester.tap(find.text('ليلي زمردي'));
    await tester.pump();
    expect(store.themeModeSetting, 'dark');
    await tester.scrollUntilVisible(find.text('الإصدار 2.16.0'), 300);
    await tester.pumpAndSettle();
    expect(find.text('الإصدار 2.16.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
