// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:app/app/debt_app.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  testWidgets('dashboard shows four main cards', (WidgetTester tester) async {
    await tester.pumpWidget(const DebtApp());
    await tester.pumpAndSettle();

    expect(find.text('إضافة عميل'), findsOneWidget);
    expect(find.text('عملاء'), findsOneWidget);
    expect(find.text('تقارير'), findsOneWidget);
    expect(find.text('النسخ الاحتياطي'), findsOneWidget);
  });

  testWidgets('can add a client from add client form', (WidgetTester tester) async {
    await tester.pumpWidget(const DebtApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text('إضافة عميل'));
    await tester.pumpAndSettle();

    final Finder fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '10');
    await tester.enterText(fields.at(1), '5');
    await tester.enterText(fields.at(2), 'احمد');
    await tester.enterText(fields.at(3), '0500000000');

    await tester.tap(find.text('حفظ العميل'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('عملاء'));
    await tester.pumpAndSettle();

    expect(find.text('احمد'), findsOneWidget);
  });
}