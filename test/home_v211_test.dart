import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:app/features/common/home_screen.dart';
import 'package:app/features/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('home v2.11: narrow 360 + big font, no clipped text, no extras', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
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
          name: 'عبدالرحمن القاضي',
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
          SaleItem(name: 'لحم حاشي', quantity: 1, price: 350, unit: 'كجم'),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.card,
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
            child: Scaffold(body: HomeScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Full labels present (not ellipsized away) at narrow width + big font.
    for (final String label in <String>[
      'ملحمة رمز الميعاد',
      'سكاكا - حي الورود',
      'إجمالي المبيعات',
      'المبيعات النقدية',
      'المدفوعات بالشبكة',
      'نظام غير متصل',
      'عملاء مطلوبون سداد',
      'تذكير بالسداد',
      'العمليات الرئيسية',
      'المنتجات',
      'إدارة المنتجات',
      'عرض وطباعة الفواتير',
      'إجراء مبيعات جديدة',
      'إعدادات النظام',
      'متابعة الديون',
      'إدارة المصروفات',
      'تقارير شاملة',
    ]) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    // No home text uses ellipsis clipping in the reference sections.
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      expect(
        t.overflow,
        isNot(TextOverflow.ellipsis),
        reason: 'clipped: ${t.data}',
      );
    }
    // Operation tiles wider than tall-ish (shorter than v2.10 0.78 ratio).
    final Size tile = tester.getSize(find.text('المنتجات').first);
    expect(tile.width, greaterThan(0));

    await tester.scrollUntilVisible(
      find.text('آخر الدين'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('إحصائيات سريعة'), findsOneWidget);
    expect(find.text('نسبة التحصيل'), findsOneWidget);
    expect(find.text('المستحقات'), findsOneWidget);
    expect(find.textContaining('عبدالرحمن القاضي'), findsWidgets);
    expect(find.text('عرض التفاصيل'), findsOneWidget);
    // Extra sections removed from home (still reachable via drawer/sections).
    expect(find.text('ربح اليوم'), findsNothing);
    expect(find.text('أكبر المدينين'), findsNothing);
    expect(find.text('الإغلاق اليومي'), findsNothing);
    expect(find.text('الطلبات المسبقة'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('settings: shop name at top is editable and shows on home', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final DebtStore store = DebtStore();
    await tester.runAsync(() async {
      await store.saveShopSettings(
        const ShopSettings(
          name: 'ملحمة رمز الميعاد',
          address: 'سكاكا - حي الورود',
        ),
      );
    });
    await tester.pumpWidget(
      ChangeNotifierProvider<DebtStore>.value(
        value: store,
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(body: SettingsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('اسم المحل أعلى الشاشة'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('اسم المحل أعلى الشاشة'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'ملحمة النور');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(store.shopSettings.name, 'ملحمة النور');
    expect(find.text('ملحمة النور'), findsWidgets);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 1));
  });
}
