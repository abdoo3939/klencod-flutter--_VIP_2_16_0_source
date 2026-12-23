import 'dart:convert';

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

  test(
    'sale decreases stock, credit links debt, delete reverses both',
    () async {
      final DebtStore store = DebtStore();
      final Product product = await store.upsertProduct(
        Product(id: '', name: 'لحم حاشي', price: 80, unit: 'كجم', stock: 10),
      );
      final Client client = Client(
        id: 'c1',
        ledgerNumber: '',
        pageNumber: '',
        name: 'عميل',
        phone: '',
        debtStartDate: DateTime(2026, 12, 21),
        salaryType: SalaryType.noSalary,
        deliveryDate: DateTime(2026, 12, 21),
      );
      await store.upsertClient(client);

      final SaleInvoice sale = await store.addSale(
        items: <SaleItem>[
          SaleItem(
            name: product.name,
            quantity: 0.75,
            price: 80,
            productId: product.id,
            unit: 'كجم',
          ),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.credit,
        client: client,
      );
      expect(sale.total, 60);
      expect(sale.debtAmount, 60);
      expect(store.products.first.stock, 9.25);
      expect(store.clients.first.outstandingDebt, 60);

      // Edit to 1 kg: stock and debt adjust by the difference.
      final SaleInvoice edited = await store.updateSale(
        saleId: sale.id,
        items: <SaleItem>[
          SaleItem(
            name: product.name,
            quantity: 1,
            price: 80,
            productId: product.id,
            unit: 'كجم',
          ),
        ],
        discount: 0,
        paymentMethod: PaymentMethod.credit,
        client: store.clients.first,
      );
      expect(edited.total, 80);
      expect(store.products.first.stock, 9);
      expect(store.clients.first.outstandingDebt, 80);

      await store.deleteSale(sale.id);
      expect(store.products.first.stock, 10);
      expect(store.clients.first.outstandingDebt, 0);
      expect(store.sales, isEmpty);
    },
  );

  test('mixed payment splits cash + card to the total', () async {
    final DebtStore store = DebtStore();
    final SaleInvoice sale = await store.addSale(
      items: <SaleItem>[SaleItem(name: 'صنف', quantity: 1, price: 115)],
      discount: 15,
      paymentMethod: PaymentMethod.mixed,
      cashPart: 40,
    );
    expect(sale.total, 100);
    expect(sale.cashAmount, 40);
    expect(sale.cardAmount, 60);
    expect(sale.debtAmount, 0);
    expect(sale.exVatMinor + sale.vatMinor, sale.grandTotalMinor);
  });

  test('backup v4 round-trip and old backup import keeps products', () async {
    final DebtStore store = DebtStore();
    await store.upsertProduct(
      Product(id: '', name: 'كبدة', price: 40, unit: 'كجم', stock: 5),
    );
    await store.addSale(
      items: <SaleItem>[SaleItem(name: 'كبدة', quantity: 1, price: 40)],
      discount: 0,
      paymentMethod: PaymentMethod.cash,
    );
    final String backup = store.exportJsonString();
    final Map<String, dynamic> decoded =
        jsonDecode(backup) as Map<String, dynamic>;
    expect(decoded['version'], 5);
    expect((decoded['products'] as List<dynamic>).length, 1);
    expect(backup.contains('privateKey'), isFalse);

    final DebtStore restored = DebtStore();
    await restored.importJsonString(backup);
    expect(restored.products.length, 1);
    expect(restored.sales.length, 1);

    // Old (v2) backup without products must not wipe existing products.
    await restored.importJsonString(
      jsonEncode(<String, dynamic>{
        'version': 2,
        'clients': <dynamic>[],
        'sales': <dynamic>[],
      }),
    );
    expect(restored.products.length, 1);
    expect(restored.sales, isEmpty);
  });
}
