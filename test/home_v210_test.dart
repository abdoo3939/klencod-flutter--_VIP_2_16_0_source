import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/common/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('home v2.10: reference layout with real numbers + taps', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);

    final DebtStore store = DebtStore();
    await tester.runAsync(() async {
      await store.saveShopSettings(
        const ShopSettings(
          name: 'ملحمة رمز الميعاد',
          address: 'سكاكا - حي الورود',
        ),
      );
      await store.upsertClient(
        Client(
          id: 'c1',
          ledgerNumber: '1',
          pageNumber: '1',
          name: 'عميل الاختبار',
          phone: '0500000000',
          debtStartDate: DateTime.now(),
          salaryType: SalaryType.privateSector,
          deliveryDate: DateTime.now(),
          debts: <DebtEntry>[
            DebtEntry(
              id: 'd1',
              description: 'لحم',
              amount: 100,
              createdAt: DateTime.now(),
              dueDate: DateTime.now().subtract(const Duration(days: 1)),
            ),
          ],
        ),
      );
      await store.addSale(
        items: <SaleItem>[
          SaleItem(name: 'لحم حاشي', quantity: 1, price: 100, unit: 'كجم'),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.cash,
      );
      await store.addSale(
        items: <SaleItem>[
          SaleItem(name: 'كبدة', quantity: 1, price: 50, unit: 'كجم'),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.card,
      );
    });

    int invoicesTaps = 0;
    int settingsTaps = 0;
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: HomeScreen(
                onInvoicesTap: () => invoicesTaps++,
                onSettingsTap: () => settingsTaps++,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Header from shop settings + search/alerts.
    expect(find.text('ملحمة رمز الميعاد'), findsOneWidget);
    expect(find.text('سكاكا - حي الورود'), findsOneWidget);
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(find.byIcon(Icons.notifications_rounded), findsWidgets);

    // Green sales hero with real totals: 150 total, 100 cash, 50 card.
    expect(find.text('إجمالي المبيعات'), findsOneWidget);
    expect(find.text('اليوم'), findsOneWidget);
    expect(find.textContaining('150'), findsWidgets);
    expect(find.textContaining('100'), findsWidgets);
    expect(find.textContaining('50'), findsWidgets);

    // Alerts row.
    expect(find.text('تنبيهات'), findsOneWidget);
    expect(find.text('نظام غير متصل'), findsOneWidget);
    expect(find.text('عملاء مطلوبون سداد'), findsOneWidget);
    expect(find.text('تذكير بالسداد'), findsOneWidget);

    // Operations grid: all eight tiles open their sections.
    expect(find.text('العمليات الرئيسية'), findsOneWidget);
    for (final String label in <String>[
      'المنتجات',
      'العملاء',
      'الفواتير',
      'المبيعات',
      'الإعدادات',
      'الديون',
      'المصروفات',
      'التقارير',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    await tester.tap(find.text('الفواتير'));
    await tester.pumpAndSettle();
    expect(invoicesTaps, 1);
    await tester.tap(find.text('الإعدادات'));
    await tester.pumpAndSettle();
    expect(settingsTaps, 1);

    // Quick stats + last debt.
    await tester.scrollUntilVisible(
      find.text('إحصائيات سريعة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('نسبة التحصيل'), findsOneWidget);
    expect(find.text('المستحقات'), findsOneWidget);
    expect(find.text('آخر الدين'), findsOneWidget);
    expect(find.textContaining('عميل الاختبار'), findsWidgets);
    expect(find.text('عرض التفاصيل'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
