import 'dart:ui' as ui;

import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/clients/clients_screen.dart';
import 'package:app/features/common/home_screen.dart';
import 'package:app/features/new_design/new_design_shell.dart';
import 'package:app/features/products/products_screen.dart';
import 'package:app/features/reports/reports_screen.dart';
import 'package:app/features/sales/sales_screen.dart';
import 'package:app/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(DebtStore store, Widget child) {
  return ChangeNotifierProvider<DebtStore>.value(
    value: store,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(body: child),
      ),
    ),
  );
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 2600);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);
}

Future<DebtStore> _seededStore() async {
  final DebtStore store = DebtStore();
  await store.upsertClient(
    Client(
      id: 'c1',
      ledgerNumber: '1',
      pageNumber: '1',
      name: 'عميل متأخر',
      phone: '0500000000',
      debtStartDate: DateTime.now().subtract(const Duration(days: 60)),
      salaryType: SalaryType.privateSector,
      deliveryDate: DateTime.now(),
      debts: <DebtEntry>[
        DebtEntry(
          id: 'd1',
          description: 'لحم',
          amount: 500,
          createdAt: DateTime.now().subtract(const Duration(days: 60)),
          dueDate: DateTime.now().subtract(const Duration(days: 10)),
        ),
      ],
    ),
  );
  await store.upsertProduct(
    Product(
      id: '',
      name: 'لحم حاشي',
      price: 70,
      unit: 'كجم',
      stock: 20,
      category: 'لحوم',
      favorite: true,
    ),
  );
  await store.upsertProduct(
    Product(id: '', name: 'دجاج كامل', price: 18, unit: 'حبة', stock: 2),
  );
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('v2.7.0 identity: emerald + gold theme and section colors', () {
    expect(AppTheme.indigo, AppTheme.emeraldRich);
    expect(AppTheme.gold, const Color(0xFFC9A227));
    expect(AppTheme.primaryGradient.colors.first, AppTheme.emeraldDeep);
    expect(AppTheme.sectionGradients, hasLength(6));
    expect(AppTheme.sectionGradients[2].colors.last, AppTheme.gold);
  });

  testWidgets('home: shop header, sales hero, operations grid', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    final DebtStore store = await _seededStore();
    await tester.pumpWidget(_app(store, const HomeScreen()));
    await tester.pumpAndSettle();
    expect(find.text('ملحمة رمز الميعاد'), findsOneWidget);
    expect(find.text('إجمالي المبيعات'), findsOneWidget);
    expect(find.text('المبيعات النقدية'), findsOneWidget);
    expect(find.text('المدفوعات بالشبكة'), findsOneWidget);
    expect(find.text('تنبيهات'), findsOneWidget);
    expect(find.text('العمليات الرئيسية'), findsOneWidget);
    expect(find.text('المنتجات'), findsOneWidget);
    expect(find.text('الفواتير'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('إحصائيات سريعة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('إحصائيات سريعة'), findsOneWidget);
    expect(find.text('آخر الدين'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('clients: elegant row with overdue badge and balance', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    final DebtStore store = await _seededStore();
    await tester.pumpWidget(_app(store, const ClientsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('عميل متأخر'), findsOneWidget);
    expect(find.text('متأخر'), findsOneWidget);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.text('المتبقي'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('products: summary strip, colored stock pills, price', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    final DebtStore store = await _seededStore();
    await tester.pumpWidget(_app(store, const ProductsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('2 منتج'), findsOneWidget);
    expect(find.text('منتج جديد'), findsOneWidget);
    expect(find.text('لحم حاشي'), findsOneWidget);
    expect(find.textContaining('المخزون: 20 كجم'), findsOneWidget);
    expect(find.text('متوفر'), findsOneWidget);
    expect(find.text('مخزون منخفض'), findsWidgets);
    expect(find.textContaining('70.00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reports: metric cards, KPI strip, share summary', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    final DebtStore store = await _seededStore();
    await tester.pumpWidget(_app(store, const ReportsScreen()));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('ملخص مالي شامل'), findsOneWidget);
    expect(find.text('إجمالي الديون'), findsOneWidget);
    expect(find.text('المدفوع'), findsOneWidget);
    expect(find.text('المتبقي'), findsOneWidget);
    expect(find.text('أعلى مديونية'), findsOneWidget);
    expect(find.text('مشاركة الملخص'), findsOneWidget);
    expect(find.text('نسبة التحصيل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('settings: colored sections and v2.16.0 version', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    final DebtStore store = await _seededStore();
    await tester.pumpWidget(_app(store, const SettingsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('الحساب'), findsOneWidget);
    expect(find.text('المحل والمبيعات'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('الإصدار 2.16.0'), 300);
    await tester.pumpAndSettle();
    expect(find.text('الإصدار 2.16.0'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('shell: section nav, FAB only home/clients, drawer version', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    final DebtStore store = await _seededStore();
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: NewDesignShell(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // v2.11: custom bottom bar like the reference (home icon + labels).
    expect(find.byIcon(Icons.home_rounded), findsOneWidget);
    expect(find.text('الرئيسية'), findsWidgets);
    expect(find.byKey(const ValueKey<String>('quick-add-fab')), findsOneWidget);
    await tester.tap(find.text('المنتجات').last);
    await tester.pumpAndSettle();
    expect(find.text('2 منتج'), findsOneWidget);
    await tester.tap(find.text('التقارير').last);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.byKey(const ValueKey<String>('quick-add-fab')), findsNothing);
    await tester.tap(find.byIcon(Icons.menu_rounded));
    await tester.pumpAndSettle();
    expect(find.text('v2.16.0'), findsOneWidget);
    expect(find.text('المبيعات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('invoice details: luxury header, share/print, QR note', (
    WidgetTester tester,
  ) async {
    _tall(tester);
    const MethodChannel channel = MethodChannel('com.abdinet.app/zatca');
    final Uint8List png = (await tester.runAsync<Uint8List>(() async {
      final ui.PictureRecorder recorder = ui.PictureRecorder();
      final Canvas canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 576, 1200),
        Paint()..color = Colors.white,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(26, 1200 - 144, 576 - 52, 68),
          const Radius.circular(14),
        ),
        Paint()
          ..color = Colors.black
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      final ui.Image image = await recorder.endRecording().toImage(576, 1200);
      final ByteData? data = await image.toByteData(
        format: ui.ImageByteFormat.png,
      );
      return data!.buffer.asUint8List();
    }))!;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (MethodCall call) async {
          if (call.method == 'receiptPng') return png;
          return null;
        });
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (MethodCall call) async => null,
        );
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });
    final DebtStore store = DebtStore();
    final SaleInvoice sale = await store.addSale(
      items: <SaleItem>[
        SaleItem(name: 'لحم حاشي', quantity: 1, price: 70, unit: 'كجم'),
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
    expect(find.text('فاتورة INV-${sale.number}'), findsOneWidget);
    expect(find.byIcon(Icons.edit_rounded), findsOneWidget);
    expect(find.byIcon(Icons.more_vert_rounded), findsOneWidget);
    expect(
      find.textContaining('باركود الفاتورة السعودية داخل الفاتورة'),
      findsOneWidget,
    );
    await tester.drag(find.byType(ListView), const Offset(0, -700));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      find.byKey(const ValueKey<String>('invoice-share-button')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey<String>('invoice-print-button')),
      findsOneWidget,
    );
    expect(find.text('مشاركة الفاتورة'), findsOneWidget);
    expect(find.text('طباعة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
