import 'package:app/core/models.dart';
import 'package:app/core/services/invoice_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr/qr.dart';

SaleInvoice _invoice({String zatcaQr = ''}) => SaleInvoice(
  id: '1',
  number: 7,
  createdAt: DateTime.utc(2026, 12, 21, 16, 35),
  items: <SaleItem>[
    SaleItem(name: 'لحم حاشي', quantity: 4, price: 50, unit: 'كجم'),
  ],
  discount: 0,
  paymentMethod: PaymentMethod.cash,
  cashAmount: 200,
  zatcaQr: zatcaQr,
);

void main() {
  test('phase1 payload decodes to TLV 1-5 with shop, VAT, totals', () {
    const ShopSettings shop = ShopSettings(
      name: 'ملحمة رمز الميعاد',
      vatNumber: '300000000000003',
    );
    final String payload = invoiceQrPayload(shop, _invoice());
    expect(payload, isNotEmpty);
    final Map<int, String> tlv = decodeInvoiceQrTlv(payload);
    expect(tlv[1], 'ملحمة رمز الميعاد');
    expect(tlv[2], '300000000000003');
    expect(tlv[3], '2026-12-21T16:35:00Z');
    expect(tlv[4], '200.00');
    expect(tlv[5], '26.09'); // 200 inclusive of 15% VAT
    expect(invoiceQrIsPhase2(_invoice()), isFalse);
    expect(invoiceQrNeedsShopData(shop, _invoice()), isFalse);
  });

  test('barcode still generated when shop data missing, with warning flag', () {
    const ShopSettings shop = ShopSettings(name: '', vatNumber: '');
    final String payload = invoiceQrPayload(shop, _invoice());
    expect(payload, isNotEmpty);
    final Map<int, String> tlv = decodeInvoiceQrTlv(payload);
    expect(tlv[1], isNotEmpty);
    expect(tlv[4], '200.00');
    expect(invoiceQrNeedsShopData(shop, _invoice()), isTrue);
  });

  test('stored phase2 payload is used as-is', () {
    const ShopSettings shop = ShopSettings();
    final SaleInvoice inv = _invoice(zatcaQr: 'PHASE2PAYLOAD');
    expect(invoiceQrPayload(shop, inv), 'PHASE2PAYLOAD');
    expect(invoiceQrIsPhase2(inv), isTrue);
  });

  test('payload encodes into a real QR matrix', () {
    const ShopSettings shop = ShopSettings(vatNumber: '300000000000003');
    final String payload = invoiceQrPayload(shop, _invoice());
    final QrImage image = QrImage(
      QrCode.fromData(data: payload, errorCorrectLevel: QrErrorCorrectLevel.M),
    );
    expect(image.moduleCount, greaterThan(20));
    int dark = 0;
    for (int y = 0; y < image.moduleCount; y++) {
      for (int x = 0; x < image.moduleCount; x++) {
        if (image.isDark(y, x)) dark++;
      }
    }
    expect(dark, greaterThan(100));
  });

  testWidgets('InvoiceQrView renders barcode with label size', (
    WidgetTester tester,
  ) async {
    const ShopSettings shop = ShopSettings(vatNumber: '300000000000003');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: InvoiceQrView(payload: invoiceQrPayload(shop, _invoice())),
          ),
        ),
      ),
    );
    expect(find.byType(InvoiceQrView), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

// appended-section test is in invoice_qr_append_test.dart
