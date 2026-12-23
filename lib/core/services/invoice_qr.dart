import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:qr/qr.dart';

import '../models.dart';

/// Saudi e-invoice QR payloads, computed in Dart so the barcode is always
/// visible in the app even before ZATCA linking (Phase 1, TLV tags 1-5)
/// and after linking (stored Phase 2 payload, TLV tags 1-9).
/// Mirrors the native receipt payload (ZatcaUtil.zatcaQrPayloadPhase1).

List<int> _tlv(int tag, String value) {
  List<int> bytes = utf8.encode(value);
  if (bytes.length > 255) bytes = bytes.sublist(0, 255);
  return <int>[tag, bytes.length, ...bytes];
}

String _amount(int minor) => (minor / 100).toStringAsFixed(2);

String _isoUtc(DateTime t) {
  final DateTime u = t.toUtc();
  String two(int v) => v.toString().padLeft(2, '0');
  return '${u.year}-${two(u.month)}-${two(u.day)}T'
      '${two(u.hour)}:${two(u.minute)}:${two(u.second)}Z';
}

/// Phase-1 payload (Base64 TLV 1-5). Never empty: falls back to a generic
/// seller name so the barcode always renders; missing VAT is flagged by
/// [invoiceQrNeedsShopData] instead of hiding the barcode.
String invoiceQrPhase1Payload(ShopSettings shop, SaleInvoice inv) {
  final String seller = shop.name.trim().isEmpty ? 'المحل' : shop.name.trim();
  final String vat = shop.vatNumber.trim().isNotEmpty
      ? shop.vatNumber.trim()
      : inv.zatcaVatNumber.trim();
  final List<int> bytes = <int>[
    ..._tlv(1, seller),
    ..._tlv(2, vat),
    ..._tlv(3, _isoUtc(inv.createdAt)),
    ..._tlv(4, _amount(inv.grandTotalMinor)),
    ..._tlv(5, _amount(inv.vatMinor)),
  ];
  return base64Encode(bytes);
}

/// The payload to print/show: stored Phase-2 when signed, else Phase-1.
String invoiceQrPayload(ShopSettings shop, SaleInvoice inv) =>
    inv.zatcaQr.trim().isNotEmpty
    ? inv.zatcaQr.trim()
    : invoiceQrPhase1Payload(shop, inv);

bool invoiceQrIsPhase2(SaleInvoice inv) => inv.zatcaQr.trim().isNotEmpty;

/// True when shop name/VAT are missing, so the UI warns to complete shop
/// settings while still showing the barcode with available data.
bool invoiceQrNeedsShopData(ShopSettings shop, SaleInvoice inv) =>
    shop.name.trim().isEmpty ||
    (shop.vatNumber.trim().isEmpty && inv.zatcaVatNumber.trim().isEmpty);

/// Decode a Base64 TLV payload into tag -> UTF-8 value (for verification).
Map<int, String> decodeInvoiceQrTlv(String payload) {
  final List<int> bytes = base64Decode(payload);
  final Map<int, String> out = <int, String>{};
  int i = 0;
  while (i + 2 <= bytes.length) {
    final int tag = bytes[i];
    final int len = bytes[i + 1];
    if (i + 2 + len > bytes.length) break;
    out[tag] = utf8.decode(bytes.sublist(i + 2, i + 2 + len));
    i += 2 + len;
  }
  return out;
}

/// Renders [payload] as a QR barcode. Pure Dart (package:qr), white quiet
/// zone included so phone cameras scan it reliably.
class InvoiceQrView extends StatelessWidget {
  const InvoiceQrView({super.key, required this.payload, this.size = 220});

  final String payload;
  final double size;

  @override
  Widget build(BuildContext context) {
    QrCode? code;
    try {
      code = QrCode.fromData(
        data: payload,
        errorCorrectLevel: QrErrorCorrectLevel.M,
      );
    } catch (_) {
      code = null;
    }
    if (code == null) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(child: Text('تعذر توليد الباركود')),
      );
    }
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.05),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.black12),
      ),
      child: CustomPaint(painter: _QrPainter(QrImage(code))),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.image);
  final QrImage image;

  @override
  void paint(Canvas canvas, Size size) {
    final int count = image.moduleCount;
    final double cell = size.width / count;
    final Paint paint = Paint()..color = Colors.black;
    for (int y = 0; y < count; y++) {
      for (int x = 0; x < count; x++) {
        if (image.isDark(y, x)) {
          canvas.drawRect(
            Rect.fromLTWH(x * cell, y * cell, cell + 0.5, cell + 0.5),
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.image != image;
}

/// Insert the Saudi QR barcode INSIDE the receipt image, below the totals
/// and payment lines and above the «شكراً لزيارتكم» footer — exactly like
/// the reference invoice — instead of a separate section/card.
///
/// The native receipt renderer silently skipped its QR on the user's
/// device, so the barcode is spliced in Dart as a guarantee: the footer
/// box is located geometrically (its top border is a long dark run near
/// the bottom), the image is cut in the gap above it, the QR is drawn in
/// a bordered box, and the footer/copyright part follows below. If a QR
/// is already present above the footer (native renderer worked), the
/// image is returned unchanged so the barcode never duplicates.
Future<Uint8List> insertInvoiceQrIntoReceiptPng(
  Uint8List png,
  String payload,
) async {
  final ui.Codec codec = await ui.instantiateImageCodec(png);
  final ui.FrameInfo frame = await codec.getNextFrame();
  final ui.Image src = frame.image;
  final double w = src.width.toDouble();
  final double h = src.height.toDouble();
  final double s = w / 576; // native design scale (80mm head)

  final ByteData? raw = await src.toByteData(
    format: ui.ImageByteFormat.rawRgba,
  );
  if (raw == null) return png;
  final Uint8List px = raw.buffer.asUint8List();
  bool dark(int x, int y) {
    final int i = (y * src.width + x) * 4;
    return px[i] < 110 && px[i + 1] < 110 && px[i + 2] < 110;
  }

  // Locate the footer box top border: a near-full-width dark run in the
  // bottom strip of the receipt. Fall back to the native geometry
  // (footer 68 + gap 46 + copyright 30, all scaled) if not found.
  double footerTop = h - 144 * s;
  final int scanFrom = (h - 220 * s).clamp(0, h - 1).toInt();
  for (int y = scanFrom; y < src.height; y++) {
    int run = 0;
    int best = 0;
    for (int x = 0; x < src.width; x += 2) {
      if (dark(x, y)) {
        run += 2;
        if (run > best) best = run;
      } else {
        run = 0;
      }
    }
    if (best > w * 0.82) {
      footerTop = y.toDouble();
      break;
    }
  }

  // Already has a QR above the footer? A native QR block is a dense dark
  // square in the centre; totals/payment text is far sparser there.
  final int bandTop = (footerTop - 340 * s).clamp(0, footerTop).toInt();
  final int bandBottom = (footerTop - 30 * s).clamp(0, footerTop).toInt();
  final int cx0 = (w * 0.30).toInt();
  final int cx1 = (w * 0.70).toInt();
  // A QR block shows as a long run of rows that are densely dark across
  // the centre; text/payment rows never sustain that density.
  int runRows = 0;
  int bestRunRows = 0;
  for (int y = bandTop; y < bandBottom; y += 3) {
    int darkCount = 0;
    int total = 0;
    for (int x = cx0; x < cx1; x += 3) {
      total++;
      if (dark(x, y)) darkCount++;
    }
    if (total > 0 && darkCount / total > 0.20) {
      runRows++;
      if (runRows > bestRunRows) bestRunRows = runRows;
    } else {
      runRows = 0;
    }
  }
  if (bestRunRows * 3 > 160 * s) return png;

  // Splice: cut in the gap above the footer, draw the QR in a bordered
  // box like the reference invoice, then the footer part below it.
  final double cutY = (footerTop - 16 * s).clamp(0, h);
  final double qrSize = payload.length > 200 ? w * 0.62 : w * 0.46;
  final double pad = 14 * s;
  final double sectionH = qrSize + pad * 2 + 28 * s;
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  final Canvas canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, w, h + sectionH),
    Paint()..color = Colors.white,
  );
  canvas.drawImageRect(
    src,
    Rect.fromLTWH(0, 0, w, cutY),
    Rect.fromLTWH(0, 0, w, cutY),
    Paint(),
  );
  final double left = (w - qrSize) / 2;
  final double qrTop = cutY + pad + 6 * s;
  final Paint border = Paint()
    ..color = Colors.black
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3 * s;
  canvas.drawRRect(
    RRect.fromRectAndRadius(
      Rect.fromLTWH(
        left - pad,
        qrTop - pad,
        qrSize + pad * 2,
        qrSize + pad * 2,
      ),
      Radius.circular(14 * s),
    ),
    border,
  );
  final QrImage image = QrImage(
    QrCode.fromData(data: payload, errorCorrectLevel: QrErrorCorrectLevel.M),
  );
  final double cell = qrSize / image.moduleCount;
  final Paint black = Paint()..color = Colors.black;
  for (int y = 0; y < image.moduleCount; y++) {
    for (int x = 0; x < image.moduleCount; x++) {
      if (image.isDark(y, x)) {
        canvas.drawRect(
          Rect.fromLTWH(left + x * cell, qrTop + y * cell, cell + 0.5, cell + 0.5),
          black,
        );
      }
    }
  }
  canvas.drawImageRect(
    src,
    Rect.fromLTWH(0, cutY, w, h - cutY),
    Rect.fromLTWH(0, cutY + sectionH, w, h - cutY),
    Paint(),
  );
  final ui.Image out = await recorder.endRecording().toImage(
    src.width,
    (h + sectionH).ceil(),
  );
  final ByteData? data = await out.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) return png;
  return data.buffer.asUint8List();
}
