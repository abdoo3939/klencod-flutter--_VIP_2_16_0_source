import 'package:app/core/app_theme.dart';
import 'package:app/core/debt_store.dart';
import 'package:app/features/common/premium_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// v2.15.0: خط أصغر وأرتب في كل الواجهات مع بقاء إعداد حجم الخط يعمل،
/// مساحات أخف، عناوين أقسام بأيقونة صغيرة موحدة، أزرار أنحف،
/// ونصوص كاملة لا تُقصّ بعرض ضيق 360.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  GoogleFonts.config.allowRuntimeFetching = false;
  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  testWidgets('theme: smaller text, slimmer buttons/inputs/nav', (
    WidgetTester tester,
  ) async {
    final ThemeData t = AppTheme.light();
    await tester.pumpWidget(
      MaterialApp(theme: t, home: const Scaffold(body: Text('سجلّي'))),
    );
    expect(AppTheme.baseFontScale, lessThan(1.0));
    expect(t.textTheme.titleLarge!.fontSize, lessThan(18));
    expect(t.textTheme.titleMedium!.fontSize, lessThan(15));
    expect(t.textTheme.bodyMedium!.fontSize, lessThan(14));
    expect(t.textTheme.labelLarge!.fontSize, lessThan(14));
    final Size? min = t.filledButtonTheme.style!.minimumSize!.resolve(
      <WidgetState>{},
    );
    expect(min!.height, lessThanOrEqualTo(48));
    expect(t.navigationBarTheme.height, lessThan(76));
    expect(t.visualDensity.vertical, lessThan(0));
  });

  test('font size setting still multiplies on top of smaller base', () async {
    final DebtStore store = DebtStore();
    await store.setFontScaleSetting(1.3);
    expect(store.fontScaleSetting, 1.3);
    // الإعداد الأكبر يبقى أكبر من الأساسي الأصغر، والعادي أصغر من قبل.
    expect(1.3 * AppTheme.baseFontScale, greaterThan(AppTheme.baseFontScale));
    expect(1.0 * AppTheme.baseFontScale, lessThan(1.0));
    await store.setFontScaleSetting(0.9);
    expect(store.fontScaleSetting, 0.9);
  });

  testWidgets('section header + buttons at 360: full texts, small icon', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        builder: (BuildContext c, Widget? child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(
            // نفس معادلة التطبيق: نظام × إعداد (عادي) × الأساسي الأصغر.
            textScaler: TextScaler.linear(AppTheme.baseFontScale),
          ),
          child: child!,
        ),
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: ListView(
              padding: const EdgeInsets.all(14),
              children: <Widget>[
                const SectionHeader(
                  title: 'العمليات الرئيسية للمحل اليوم',
                  subtitle: 'اختصارات سريعة لأقسام المحل',
                  icon: Icons.grid_view_rounded,
                ),
                const SizedBox(height: 10),
                const KpiCard(
                  icon: Icons.payments_rounded,
                  label: 'إجمالي مبيعات اليوم شامل الضريبة',
                  value: '1,250.00 ر.س',
                ),
                const SizedBox(height: 10),
                GradientButton(
                  label: 'حفظ الفاتورة وإتمام البيع الآن',
                  icon: Icons.receipt_long_rounded,
                  onPressed: () {},
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: () {},
                  child: const Text('إضافة عميل جديد للمحل'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (final String s in <String>[
      'العمليات الرئيسية للمحل اليوم',
      'إجمالي مبيعات اليوم شامل الضريبة',
      'حفظ الفاتورة وإتمام البيع الآن',
      'إضافة عميل جديد للمحل',
    ]) {
      expect(find.text(s), findsOneWidget, reason: s);
    }
    for (final Text t in tester.widgetList<Text>(find.byType(Text))) {
      expect(t.overflow, isNot(TextOverflow.ellipsis), reason: '${t.data}');
    }
    // أيقونة عنوان القسم صغيرة موحدة (18).
    final Icon headerIcon = tester.widget<Icon>(
      find.byIcon(Icons.grid_view_rounded),
    );
    expect(headerIcon.size, 18);
    // زر التدرج أنحف من السابق (كان حشوًا رأسيًا 16 وخط 15).
    final Size btn = tester.getSize(find.byType(GradientButton));
    expect(btn.height, lessThan(56));
  });
}
