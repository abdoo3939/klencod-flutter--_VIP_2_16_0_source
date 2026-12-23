import 'dart:convert';
import 'dart:io';

import 'package:app/core/debt_store.dart';
import 'package:app/core/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    // Swallow local-notification platform calls.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('dexterous.com/flutter/local_notifications'),
          (MethodCall call) async => null,
        );
  });

  test('expense type codes, labels and categories', () {
    expect(ExpenseType.purchase.code, 'purchase');
    expect(ExpenseType.expense.code, 'expense');
    expect(ExpenseType.purchase.label, 'مشتريات');
    expect(ExpenseType.expense.label, 'مصروف');
    expect(ExpenseTypeX.fromCode('purchase'), ExpenseType.purchase);
    expect(ExpenseTypeX.fromCode(null), ExpenseType.expense);
    expect(kPurchaseCategories, contains('لحوم'));
    expect(kExpenseCategories, contains('إيجار'));

    final ExpenseEntry e = ExpenseEntry.fromJson(<String, dynamic>{
      'id': 'e1',
      'type': 'purchase',
      'category': 'لحوم',
      'amount': '12.5',
      'date': 'not-a-date',
      'paymentMethod': 'transfer',
    });
    expect(e.amount, 12.5);
    expect(e.paymentLabel, 'تحويل');
    expect(Supplier.fromJson(<String, dynamic>{}).name, '');
  });

  test(
    'supplier + expenses + today sales: profit, closing, alerts, backup',
    () async {
      final DebtStore store = DebtStore();
      await store.initialize();
      final DateTime now = DateTime.now();

      await store.upsertSupplier(
        Supplier(id: 'sup1', name: 'مورد اللحوم', phone: '0500'),
      );
      await store.upsertExpense(
        ExpenseEntry(
          id: 'exp1',
          type: ExpenseType.purchase,
          category: 'لحوم',
          supplierId: 'sup1',
          supplierName: 'مورد اللحوم',
          amount: 200,
          date: now,
          paymentMethod: 'cash',
        ),
      );
      await store.upsertExpense(
        ExpenseEntry(
          id: 'exp2',
          type: ExpenseType.expense,
          category: 'كهرباء وماء',
          amount: 50,
          date: now,
          paymentMethod: 'card',
        ),
      );
      expect(store.suppliers.length, 1);
      expect(store.expenses.length, 2);

      // Low-stock product + client with an overdue unpaid debt.
      await store.upsertProduct(
        Product(
          id: 'p1',
          name: 'لحم حاشي',
          price: 80,
          stock: 1,
          lowThreshold: 5,
        ),
      );
      final Client client = Client(
        id: 'c1',
        ledgerNumber: '',
        pageNumber: '',
        name: 'عميل متأخر',
        phone: '',
        debtStartDate: now.subtract(const Duration(days: 30)),
        salaryType: SalaryType.noSalary,
        deliveryDate: now,
        debts: <DebtEntry>[
          DebtEntry(
            id: 'd1',
            description: 'دين قديم',
            amount: 90,
            createdAt: now.subtract(const Duration(days: 30)),
            dueDate: now.subtract(const Duration(days: 1)),
          ),
        ],
      );
      await store.upsertClient(client);

      // Today: mixed 100 (cash 60 + card 40) and credit 30.
      await store.addSale(
        items: <SaleItem>[SaleItem(name: 'لحم', quantity: 1, price: 100)],
        discount: 0,
        paymentMethod: PaymentMethod.mixed,
        cashPart: 60,
        cardPart: 40,
      );
      await store.addSale(
        items: <SaleItem>[SaleItem(name: 'لحم', quantity: 1, price: 30)],
        discount: 0,
        paymentMethod: PaymentMethod.credit,
        client: store.clients.first,
      );

      expect(store.salesOn(now), 130);
      expect(store.expensesOn(now), 250);
      expect(store.expensesOn(now, type: ExpenseType.purchase), 200);
      expect(store.expensesOn(now, type: ExpenseType.expense), 50);
      expect(store.profitOn(now), -120);
      expect(store.todaySalesTotal, 130);
      expect(store.todayExpensesTotal, 250);
      expect(store.todayProfit, -120);

      final DailyClosing closing = store.dailyClosing(now);
      expect(closing.invoicesCount, 2);
      expect(closing.salesTotal, 130);
      expect(closing.cashTotal, 60);
      expect(closing.cardTotal, 40);
      expect(closing.creditTotal, 30);
      expect(closing.debtsTotal, 30);
      expect(closing.purchasesTotal, 200);
      expect(closing.expensesTotal, 50);
      expect(closing.netProfit, -120);
      // Cash in 60 minus cash purchase 200.
      expect(closing.expectedCash, -140);
      expect(closing.toShareText(), contains('إقفال اليوم'));
      expect(closing.toShareText(), contains('130.00'));

      final Set<String> kinds = store.appAlerts
          .map((AppAlert a) => a.kind)
          .toSet();
      expect(kinds, containsAll(<String>['overdue', 'low_stock', 'backup']));
      expect(kinds, isNot(contains('zatca')));
      expect(store.appAlerts.every((AppAlert a) => a.count > 0), isTrue);

      // External-backup reminder clears after marking.
      expect(store.needsExternalBackupReminder, isTrue);
      expect(store.lastExternalBackupAt, isNull);
      await store.markExternalBackup();
      expect(store.lastExternalBackupAt, isNotNull);
      expect(store.needsExternalBackupReminder, isFalse);
      expect(
        store.appAlerts.map((AppAlert a) => a.kind),
        isNot(contains('backup')),
      );

      // Auto-backup may fail without path_provider in tests: only check
      // the file when it actually succeeded.
      final File? auto = await store.maybeRunAutoBackup(force: true);
      if (auto != null) {
        expect(await auto.exists(), isTrue);
        expect(store.lastAutoBackupAt, isNotNull);
      }

      // Export v4 carries expenses + suppliers; import restores them.
      final String exported = store.exportJsonString();
      final Map<String, dynamic> decoded =
          jsonDecode(exported) as Map<String, dynamic>;
      expect(decoded['version'], 5);
      expect((decoded['expenses'] as List<dynamic>).length, 2);
      expect((decoded['suppliers'] as List<dynamic>).length, 1);

      final DebtStore restored = DebtStore();
      await restored.importJsonString(exported);
      expect(restored.expenses.length, 2);
      expect(restored.suppliers.single.name, 'مورد اللحوم');
      expect(restored.expenses.first.supplierName, isNotEmpty);

      // Old backup without the two keys must not wipe them.
      await restored.importJsonString(
        jsonEncode(<String, dynamic>{
          'version': 3,
          'clients': <dynamic>[],
          'sales': <dynamic>[],
          'products': <dynamic>[],
        }),
      );
      expect(restored.expenses.length, 2);
      expect(restored.suppliers.length, 1);

      // Deleting a supplier keeps its expenses and their supplierName.
      await store.deleteSupplier('sup1');
      expect(store.suppliers, isEmpty);
      expect(store.expenses.length, 2);
      expect(
        store.expenses
            .firstWhere((ExpenseEntry e) => e.id == 'exp1')
            .supplierName,
        'مورد اللحوم',
      );
      await store.deleteExpense('exp2');
      expect(store.expenses.length, 1);
    },
  );
}
