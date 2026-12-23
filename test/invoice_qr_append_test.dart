import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:app/core/models.dart';
import 'package:app/core/services/invoice_qr.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Fake native receipt (1152 wide, scale s=2): sparse totals text, then
/// the thanks footer box whose top border is a near-full-width dark run,
/// then the copyright line. Optionally with a native QR already drawn.
Future<Uint8List> _fakeReceipt({bool withQr = false}) async {
  const int w = 1152;
  const int h = 2400;
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas c = Canvas(rec);
  c.drawRect(
    const Rect.fromLTWH(0, 0, w * 1.0, h * 1.0),
    Paint()..color = Colors.white,
  );
  final Paint black = Paint()..color = Colors.black;
  // Sparse totals/payment lines.
  for (int i = 0; i < 5; i++) {
    c.drawRect(Rect.fromLTWH(80, 1500 + i * 90, 300, 22), black);
    c.drawRect(Rect.fromLTWH(760, 1500 + i * 90, 300, 22), black);
  }
  if (withQr) {
    // Dense centred block above the footer, like a native QR.
    for (int y = 0; y < 28; y++) {
      for (int x = 0; x < 28; x++) {
        if ((x * 7 + y * 13) % 2 == 0) {
          c.drawRect(
            Rect.fromLTWH(326 + x * 18, 1548 + y * 18, 18, 18),
            black,
          );
        }
      }
    }
  }
  // Footer box: top border at h-288 (=144*s), box height 136 (=68*s).
  final Paint stroke = Paint()
    ..color = Colors.black
    ..style = PaintingStyle.stroke
    ..strokeWidth = 7;
  c.drawRRect(
    RRect.fromRectAndRadius(
      const Rect.fromLTWH(52, h - 288, w - 104, 136),
      const Radius.circular(28),
    ),
    stroke,
  );
  c.drawRect(const Rect.fromLTWH(300, h - 100, 550, 24), black); // © line
  final ui.Image img = await rec.endRecording().toImage(w, h);
  final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data!.buffer.asUint8List();
}

Future<({int w, int h, Uint8List px})> _decode(Uint8List png) async {
  final ui.Codec codec = await ui.instantiateImageCodec(png);
  final ui.FrameInfo frame = await codec.getNextFrame();
  final ByteData? raw = await frame.image.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  return (
    w: frame.image.width,
    h: frame.image.height,
    px: raw!.buffer.asUint8List(),
  );
}

bool _dark(({int w, int h, Uint8List px}) im, int x, int y) {
  final int i = (y * im.w + x) * 4;
  return im.px[i] < 110 && im.px[i + 1] < 110 && im.px[i + 2] < 110;
}

double _darkRatio(
  ({int w, int h, Uint8List px}) im,
  int y0,
  int y1,
  int x0,
  int x1,
) {
  int dark = 0;
  int total = 0;
  for (int y = y0; y < y1; y += 3) {
    for (int x = x0; x < x1; x += 3) {
      total++;
      if (_dark(im, x, y)) dark++;
    }
  }
  return total == 0 ? 0 : dark / total;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final SaleInvoice inv = SaleInvoice(
    id: '1',
    number: 3,
    createdAt: DateTime.utc(2026, 12, 21),
    items: <SaleItem>[
      SaleItem(name: 'حاشي', quantity: 1, price: 50, unit: 'كجم'),
    ],
    discount: 0,
    paymentMethod: PaymentMethod.cash,
    cashAmount: 50,
  );
  const ShopSettings shop = ShopSettings(
    name: 'محل اختبار',
    vatNumber: '300000000000003',
  );
  final String payload = invoiceQrPayload(shop, inv);

  test('QR is inserted inside receipt above thanks footer', () async {
    final Uint8List src = await _fakeReceipt();
    final Uint8List out = await insertInvoiceQrIntoReceiptPng(src, payload);
    final im = await _decode(out);
    expect(im.w, 1152);
    expect(im.h, greaterThan(2400));

    // Footer top border moved down by the inserted section: find the
    // near-full-width dark run in the bottom strip.
    int footerTop = -1;
    for (int y = im.h - 440; y < im.h; y++) {
      int run = 0;
      int best = 0;
      for (int x = 0; x < im.w; x += 2) {
        if (_dark(im, x, y)) {
          run += 2;
          if (run > best) best = run;
        } else {
          run = 0;
        }
      }
      if (best > im.w * 0.82) {
        footerTop = y;
        break;
      }
    }
    expect(footerTop, greaterThan(2400 - 288));

    // Dense QR block sits immediately above the footer (inside invoice),
    // and the copyright line remains below the footer box.
    final double qrRatio = _darkRatio(
      im,
      footerTop - 560,
      footerTop - 60,
      346,
      806,
    );
    expect(qrRatio, greaterThan(0.16));
    expect(_darkRatio(im, im.h - 120, im.h - 60, 300, 850), greaterThan(0.1));
  });

  test('existing native QR is not duplicated', () async {
    final Uint8List src = await _fakeReceipt(withQr: true);
    final Uint8List out = await insertInvoiceQrIntoReceiptPng(src, payload);
    final im = await _decode(out);
    expect(im.h, 2400);
  });
}
