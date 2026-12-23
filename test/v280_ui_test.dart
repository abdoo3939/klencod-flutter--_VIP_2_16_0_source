import 'dart:typed_data';

import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/core/services/statement_image.dart';
import 'package:app/features/closing/daily_closing_screen.dart';
import 'package:app/features/expenses/expenses_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app(DebtStore store, Widget child) {
  return ChangeNotifierProvider<DebtStore>.value(
    value: store,
    child: MaterialApp(
      theme: AppTheme.light(),
      home: Directionality(textDirection: TextDirection.rtl, child: child),
    ),
  );
}

Future<DebtStore> _seededStore() async {
  final DebtStore store = DebtStore();
  await store.upsertSupplier(
    Supplier(
      id: 'sup1',
      name: 'مورد اللحوم الأول',
      phone: '0500000001',
      note: '',
      createdAt: DateTime.now(),
    ),
  );
  await store.upsertExpense(
    ExpenseEntry(
      id: 'exp1',
      type: ExpenseType.purchase,
      category: 'شراء لحوم',
      supplierId: 'sup1',
      supplierName: 'مورد اللحوم الأول',
      amount: 1500,
      date: DateTime.now(),
      note: 'دفعة اليوم',
      paymentMethod: 'cash',
    ),
  );
  return store;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('ExpensesScreen يعرض العنوان والمصروف المسجل', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final DebtStore store = await _seededStore();
    await tester.pumpWidget(_app(store, const ExpensesScreen()));
    await tester.pump();

    expect(find.text('المصروفات والموردين'), findsOneWidget);
    expect(find.textContaining('شراء لحوم'), findsWidgets);
    expect(find.textContaining('مورد اللحوم الأول'), findsWidgets);
    expect(find.text('مبيعات اليوم'), findsOneWidget);
    expect(find.text('ربح اليوم'), findsOneWidget);
  });

  testWidgets('DailyClosingScreen يعرض الإغلاق وصافي الربح', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final DebtStore store = await _seededStore();
    await tester.pumpWidget(_app(store, const DailyClosingScreen()));
    await tester.pump();

    expect(find.text('الإغلاق اليومي'), findsOneWidget);
    expect(find.textContaining('صافي'), findsWidgets);
    expect(find.textContaining('النقد المتوقع'), findsOneWidget);
    expect(find.text('مشاركة صورة'), findsOneWidget);
    expect(find.text('مشاركة نص'), findsOneWidget);
  });

  test('buildClientStatementPng يعيد PNG صالحًا لعميل بدينين', () async {
    final Client client = Client(
      id: 'c1',
      ledgerNumber: '2',
      pageNumber: '7',
      name: 'عميل الاختبار',
      phone: '0500000002',
      debtStartDate: DateTime.now().subtract(const Duration(days: 30)),
      salaryType: SalaryType.privateSector,
      deliveryDate: DateTime.now(),
      debts: <DebtEntry>[
        DebtEntry(
          id: 'd1',
          description: 'لحم حاشي',
          amount: 350,
          createdAt: DateTime.now().subtract(const Duration(days: 20)),
          dueDate: DateTime.now().add(const Duration(days: 5)),
        ),
        DebtEntry(
          id: 'd2',
          description: 'دجاج بلدي',
          amount: 120,
          createdAt: DateTime.now().subtract(const Duration(days: 40)),
          dueDate: DateTime.now().subtract(const Duration(days: 10)),
          isPaid: true,
        ),
      ],
    );

    final Uint8List bytes = await buildClientStatementPng(
      client: client,
      shopName: 'ملحمة رمز الميعاد',
    );

    expect(bytes.length, greaterThan(1000));
    // توقيع PNG: 89 50 4E 47
    expect(bytes.sublist(0, 4), <int>[0x89, 0x50, 0x4E, 0x47]);
  });
}
