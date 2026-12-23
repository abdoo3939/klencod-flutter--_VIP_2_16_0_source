import 'package:app/core/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sale total with discount', () {
    final SaleInvoice s = SaleInvoice(
      id: 'x',
      number: 1,
      createdAt: DateTime(2026, 12, 21),
      items: <SaleItem>[
        SaleItem(name: 'لحم حاشي', quantity: 2, price: 50),
        SaleItem(name: 'كبدة', quantity: 0.5, price: 40),
      ],
      discount: 20,
      paymentMethod: PaymentMethod.credit,
      clientId: 'c1',
      clientName: 'عميل',
    );
    expect(s.subtotal, 120);
    expect(s.total, 100);
    expect(s.debtEntryId, 'sale-debt-x');
    final SaleInvoice round = SaleInvoice.fromJson(s.toJson());
    expect(round.total, 100);
    expect(round.paymentMethod, PaymentMethod.credit);
  });

  test('discount cannot make total negative', () {
    final SaleInvoice s = SaleInvoice(
      id: 'y',
      number: 2,
      createdAt: DateTime(2026, 12, 21),
      items: <SaleItem>[SaleItem(name: 'صنف', quantity: 1, price: 10)],
      discount: 50,
      paymentMethod: PaymentMethod.cash,
    );
    expect(s.total, 0);
  });

  SaleInvoice inv({
    String id = 'a',
    int number = 1,
    ZatcaStatus status = ZatcaStatus.none,
    int icv = 0,
    String env = '',
    String vat = '',
    PaymentMethod method = PaymentMethod.cash,
    double cash = 115,
    double card = 0,
    double debt = 0,
  }) {
    return SaleInvoice(
      id: id,
      number: number,
      createdAt: DateTime(2026, 12, 21),
      items: <SaleItem>[
        SaleItem(name: 'لحم حاشي', quantity: 1, price: 115, unit: 'كجم'),
      ],
      discount: 0,
      paymentMethod: method,
      cashAmount: cash,
      cardAmount: card,
      debtAmount: debt,
      zatcaUuid: icv > 0 ? 'uuid-$id' : '',
      zatcaIcv: icv,
      zatcaPih: icv > 0 ? 'pih' : '',
      zatcaHash: icv > 0 ? 'hash-$id' : '',
      zatcaStatus: status,
      zatcaEnv: env,
      zatcaVatNumber: vat,
    );
  }

  test('VAT extracted from inclusive total like ramz-pos', () {
    final SaleInvoice s = inv();
    expect(s.grandTotalMinor, 11500);
    expect(s.exVatMinor, 10000);
    expect(s.vatMinor, 1500);
    // Weighted quantity: 0.750 kg at 80 = 60.00
    final SaleItem item = SaleItem(
      name: 'حاشي',
      quantity: 0.75,
      price: 80,
      unit: 'كجم',
    );
    expect(item.lineTotalMinor, 6000);
    expect(splitVatInclusive(6000).vatMinor, 783);
  });

  test('legacy invoice json derives payment split', () {
    final SaleInvoice round = SaleInvoice.fromJson(<String, dynamic>{
      'id': 'old',
      'number': 7,
      'createdAt': '2026-12-20T10:00:00.000',
      'items': <Map<String, dynamic>>[
        <String, dynamic>{'name': 'صنف', 'quantity': 2, 'price': 50},
      ],
      'discount': 0,
      'paymentMethod': 'credit',
      'clientId': 'c1',
      'clientName': 'عميل',
    });
    expect(round.total, 100);
    expect(round.debtAmount, 100);
    expect(round.zatcaStatus, ZatcaStatus.none);
  });

  test('accepted/rejected invoices are locked for edit and delete', () {
    for (final ZatcaStatus st in <ZatcaStatus>[
      ZatcaStatus.accepted,
      ZatcaStatus.rejected,
    ]) {
      final SaleInvoice s = inv(
        status: st,
        icv: 1,
        env: 'PRODUCTION',
        vat: '3',
      );
      expect(saleEditBlockReason(s, null, <SaleInvoice>[s]), isNotNull);
      expect(saleDeleteBlockReason(s, null, <SaleInvoice>[s]), isNotNull);
    }
  });

  test('pending non-last in chain is locked; last of previous link '
      'deletable but not editable', () {
    const ZatcaConfigInfo cfg = ZatcaConfigInfo(
      env: 'PRODUCTION',
      enabled: true,
      status: 'PRODUCTION',
      vatNumber: '300000000000003',
      lastIcv: 2,
      lastHash: 'h2',
      chainEnv: 'PRODUCTION',
      chainVatNumber: '300000000000003',
      hasSecrets: true,
    );
    final SaleInvoice first = inv(
      id: 'a',
      status: ZatcaStatus.pending,
      icv: 1,
      env: 'PRODUCTION',
      vat: '300000000000003',
    );
    final SaleInvoice second = inv(
      id: 'b',
      number: 2,
      status: ZatcaStatus.pending,
      icv: 2,
      env: 'PRODUCTION',
      vat: '300000000000003',
    );
    final List<SaleInvoice> all = <SaleInvoice>[second, first];
    expect(saleEditBlockReason(first, cfg, all), isNotNull);
    expect(saleDeleteBlockReason(first, cfg, all), isNotNull);
    expect(saleEditBlockReason(second, cfg, all), isNull);
    expect(saleDeleteBlockReason(second, cfg, all), isNull);

    final SaleInvoice oldLink = inv(
      id: 'c',
      number: 3,
      status: ZatcaStatus.pending,
      icv: 5,
      env: 'SANDBOX',
      vat: '399999999900003',
    );
    expect(
      saleEditBlockReason(oldLink, cfg, <SaleInvoice>[oldLink]),
      isNotNull,
    );
    expect(saleDeleteBlockReason(oldLink, cfg, <SaleInvoice>[oldLink]), isNull);
    expect(invoiceBelongsToLink(oldLink, cfg), isFalse);
  });

  test('product json round-trip and low stock', () {
    final Product p = Product(
      id: 'p1',
      name: 'لحم حاشي',
      price: 80,
      cost: 60,
      unit: 'كجم',
      stock: 3,
      lowThreshold: 5,
      barcode: '123',
      category: 'لحوم',
    );
    final Product round = Product.fromJson(p.toJson());
    expect(round.name, 'لحم حاشي');
    expect(round.isLowStock, isTrue);
  });

  test('zatca backup json never contains secrets', () {
    const ZatcaConfigInfo cfg = ZatcaConfigInfo(
      status: 'PRODUCTION',
      vatNumber: '300000000000003',
      lastIcv: 9,
      lastHash: 'abc',
      hasSecrets: true,
    );
    final Map<String, dynamic> json = cfg.toJson();
    expect(json.containsKey('hasSecrets'), isFalse);
    expect(json.toString().contains('privateKey'), isFalse);
    expect(json['lastIcv'], 9);
  });
}
