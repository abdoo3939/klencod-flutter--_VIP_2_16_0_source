import 'dart:ui' as ui;

import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/sales/sales_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<Uint8List> _fakeReceiptPng() async {
  const int w = 576;
  const int h = 1200;
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, w * 1.0, h * 1.0),
    Paint()..color = Colors.white,
  );
  final Paint stroke = Paint()
    ..color = Colors.black
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  // Thanks-footer box near the bottom (native receipt geometry).
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(26, h - 144, w - 52, 68),
      const Radius.circular(14),
    ),
    stroke,
  );
  final ui.Image image = await recorder.endRecording().toImage(w, h);
  final ByteData? data = await image.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const MethodChannel channel = MethodChannel('com.abdinet.app/zatca');
  final List<MethodCall> calls = <MethodCall>[];

  setUp(() async {
    calls.clear();
    SharedPreferences.setMockInitialValues(<String, Object>{});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (MethodCall call) async => null,
        );
    final Uint8List png = await _fakeReceiptPng();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          calls.add(call);
          if (call.method == 'receiptPng') return png;
          if (call.method == 'printPdf') return true;
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  testWidgets('print button beside share prints invoice PDF directly', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    final SaleInvoice sale = await store.addSale(
      items: <SaleItem>[
        SaleItem(name: 'كوارع', quantity: 1, price: 30, unit: 'كجم'),
      ],
      discount: 0,
      paymentMethod: PaymentMethod.cash,
    );

    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: SaleDetailsScreen(saleId: sale.id),
          ),
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 900)),
    );
    await tester.pump();

    final Finder share = find.byKey(
      const ValueKey<String>('invoice-share-button'),
    );
    final Finder print = find.byKey(
      const ValueKey<String>('invoice-print-button'),
    );
    await tester.scrollUntilVisible(print, 300);
    await tester.pump();
    expect(share, findsOneWidget);
    expect(print, findsOneWidget);
    expect(find.text('مشاركة الفاتورة'), findsOneWidget);
    expect(find.text('طباعة'), findsOneWidget);
    // Side by side on the same row.
    expect(
      (tester.getRect(share).center.dy - tester.getRect(print).center.dy).abs(),
      lessThan(2),
    );

    await tester.tap(print);
    for (
      int i = 0;
      i < 20 && !calls.any((MethodCall c) => c.method == 'printPdf');
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 250)),
      );
      await tester.pump();
    }
    final List<MethodCall> prints = calls
        .where((MethodCall c) => c.method == 'printPdf')
        .toList();
    expect(prints, hasLength(1));
    final Map<dynamic, dynamic> args =
        prints.single.arguments as Map<dynamic, dynamic>;
    final Uint8List pdf = args['pdfBytes'] as Uint8List;
    expect(String.fromCharCodes(pdf.take(4)), '%PDF');
    expect(args['jobName'], contains('INV-${sale.number}'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('weight sheet is organized with modern icons, no keyboard', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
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

    // Header chips, tabs, quick quantities, summary and add button.
    expect(find.textContaining('/ كجم'), findsOneWidget);
    expect(find.textContaining('المخزون 20 كجم'), findsOneWidget);
    expect(find.text('بالكيلو'), findsOneWidget);
    expect(find.text('بالسعر (ريال)'), findsOneWidget);
    expect(find.text('كميات سريعة'), findsOneWidget);
    expect(find.text('0.5 كجم'), findsOneWidget);
    expect(find.text('إضافة إلى السلة'), findsOneWidget);
    expect(find.byIcon(Icons.inventory_2_rounded), findsOneWidget);
    expect(find.byIcon(Icons.sell_rounded), findsOneWidget);
    expect(find.byIcon(Icons.shopping_basket_rounded), findsOneWidget);
    // Keyboard does not open until the field itself is tapped.
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.text('بالسعر (ريال)'));
    await tester.pumpAndSettle();
    expect(find.text('مبالغ سريعة'), findsOneWidget);
    await tester.tap(find.text('200 ريال'));
    await tester.pumpAndSettle();
    expect(find.textContaining('الكمية المحسوبة: 4 كجم'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cart checkout is colorful, organized and selected text clear', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.625;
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
    await tester.tap(find.text('إضافة إلى السلة'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('إتمام البيع'));
    await tester.pumpAndSettle();

    expect(find.text('السلة وإتمام البيع'), findsOneWidget);
    expect(find.text('أصناف السلة'), findsOneWidget);
    expect(find.text('طريقة الدفع'), findsOneWidget);
    expect(find.byIcon(Icons.percent_rounded), findsWidgets);
    expect(find.byIcon(Icons.credit_card_rounded), findsOneWidget);
    expect(find.byIcon(Icons.person_rounded), findsWidgets);
    // Selected cash button text is white on its coloured gradient.
    final Text cash = tester.widget<Text>(find.text('كاش'));
    expect(cash.style?.color, Colors.white);
    await tester.scrollUntilVisible(
      find.text('ملخص الفاتورة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('ملخص الفاتورة'), findsOneWidget);
    expect(find.text('حفظ الفاتورة وإتمام البيع'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
