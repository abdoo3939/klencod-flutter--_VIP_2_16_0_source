import 'package:flutter/services.dart';

import '../models.dart';
import 'invoice_qr.dart';

/// Dart side of the native ZATCA bridge (Kotlin, adapted from ramz-pos).
/// Secrets never cross this channel: onboarding takes the form + OTP and
/// returns only non-secret status; signing returns uuid/icv/hash/qr/xml.
class ZatcaChannel {
  ZatcaChannel._();
  static final ZatcaChannel instance = ZatcaChannel._();

  static const MethodChannel _channel = MethodChannel('com.abdinet.app/zatca');

  void Function(String step)? onOnboardStep;

  ZatcaChannel() {
    _channel.setMethodCallHandler((MethodCall call) async {
      if (call.method == 'onboardStep') {
        onOnboardStep?.call(call.arguments as String? ?? '');
      }
      return null;
    });
  }

  Future<ZatcaConfigInfo?> getConfig() async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMapMethod<dynamic, dynamic>('getConfig');
      if (raw == null) return null;
      return ZatcaConfigInfo.fromJson(
        raw.map((dynamic k, dynamic v) => MapEntry<String, dynamic>('$k', v)),
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Throws PlatformException with an Arabic message on failure.
  Future<ZatcaConfigInfo> onboard({
    required Map<String, dynamic> form,
    required String otp,
  }) async {
    final Map<dynamic, dynamic>? raw = await _channel
        .invokeMapMethod<dynamic, dynamic>('onboard', <String, dynamic>{
          'form': form,
          'otp': otp,
        });
    return ZatcaConfigInfo.fromJson(
      (raw ?? <dynamic, dynamic>{}).map(
        (dynamic k, dynamic v) => MapEntry<String, dynamic>('$k', v),
      ),
    );
  }

  Future<ZatcaConfigInfo?> setEnabled(bool enabled) async {
    final Map<dynamic, dynamic>? raw = await _channel
        .invokeMapMethod<dynamic, dynamic>('setEnabled', enabled);
    if (raw == null) return null;
    return ZatcaConfigInfo.fromJson(
      raw.map((dynamic k, dynamic v) => MapEntry<String, dynamic>('$k', v)),
    );
  }

  Map<String, dynamic> _signPayload(SaleInvoice inv, {bool resign = false}) {
    return <String, dynamic>{
      'number': inv.number,
      'customerName': inv.clientId == null && inv.clientName == 'عميل نقدي'
          ? ''
          : inv.clientName,
      'issueMillis': inv.createdAt.millisecondsSinceEpoch,
      'lines': inv.items
          .map(
            (SaleItem i) => <String, dynamic>{
              'name': i.name,
              'qtyMilli': i.qtyMilli,
              'unit': i.unit,
              'totalMinor': i.lineTotalMinor,
            },
          )
          .toList(),
      'discountMinor': inv.discountMinor,
      'grandTotalMinor': inv.grandTotalMinor,
      'exVatMinor': inv.exVatMinor,
      'vatMinor': inv.vatMinor,
      'cashMinor': moneyToMinor(inv.cashAmount),
      'cardMinor': moneyToMinor(inv.cardAmount),
      'prepaidMinor': moneyToMinor(inv.prepaidAmount),
      if (resign) 'uuid': inv.zatcaUuid,
      if (resign) 'icv': inv.zatcaIcv,
      if (resign) 'pih': inv.zatcaPih,
    };
  }

  /// Sign (checkout) or re-sign (edit of last pending) an invoice.
  /// Returns the invoice with ZATCA fields filled and status PENDING.
  Future<SaleInvoice> sign(SaleInvoice inv, {bool resign = false}) async {
    final Map<dynamic, dynamic>? raw = await _channel
        .invokeMapMethod<dynamic, dynamic>(
          'sign',
          _signPayload(inv, resign: resign),
        );
    final Map<String, dynamic> m = (raw ?? <dynamic, dynamic>{}).map(
      (dynamic k, dynamic v) => MapEntry<String, dynamic>('$k', v),
    );
    return inv.copyWith(
      zatcaUuid: m['uuid'] as String? ?? '',
      zatcaIcv: (m['icv'] as num?)?.toInt() ?? 0,
      zatcaPih: m['pih'] as String? ?? '',
      zatcaHash: m['hash'] as String? ?? '',
      zatcaQr: m['qr'] as String? ?? '',
      zatcaXml: m['xml'] as String? ?? '',
      zatcaStatus: ZatcaStatus.pending,
      zatcaError: '',
      zatcaEnv: m['env'] as String? ?? '',
      zatcaVatNumber: m['vatNumber'] as String? ?? '',
    );
  }

  Future<bool> rewindChain(SaleInvoice inv) async {
    try {
      final bool? ok = await _channel
          .invokeMethod<bool>('rewindChain', <String, dynamic>{
            'icv': inv.zatcaIcv,
            'pih': inv.zatcaPih,
            'env': inv.zatcaEnv,
            'vatNumber': inv.zatcaVatNumber,
          });
      return ok ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Report pending invoices (oldest first). Returns per-invoice updates
  /// plus a summary message; excluded (previous-link) invoices untouched.
  Future<ZatcaSendSummary> reportPending(List<SaleInvoice> pending) async {
    final List<SaleInvoice> sorted = List<SaleInvoice>.from(
      pending,
    )..sort((SaleInvoice a, SaleInvoice b) => a.zatcaIcv.compareTo(b.zatcaIcv));
    final Map<dynamic, dynamic>? raw = await _channel
        .invokeMapMethod<dynamic, dynamic>(
          'reportPending',
          sorted
              .map(
                (SaleInvoice inv) => <String, dynamic>{
                  'id': inv.id,
                  'hash': inv.zatcaHash,
                  'uuid': inv.zatcaUuid,
                  'xml': inv.zatcaXml,
                  'env': inv.zatcaEnv,
                  'vatNumber': inv.zatcaVatNumber,
                },
              )
              .toList(),
        );
    final Map<String, dynamic> m = (raw ?? <dynamic, dynamic>{}).map(
      (dynamic k, dynamic v) => MapEntry<String, dynamic>('$k', v),
    );
    final List<ZatcaInvoiceUpdate> updates =
        ((m['results'] as List<dynamic>?) ?? <dynamic>[]).map((dynamic r) {
          final Map<String, dynamic> rm = (r as Map<dynamic, dynamic>).map(
            (dynamic k, dynamic v) => MapEntry<String, dynamic>('$k', v),
          );
          return ZatcaInvoiceUpdate(
            id: rm['id'] as String? ?? '',
            status: ZatcaStatusX.fromCode(rm['status'] as String?),
            error: rm['error'] as String? ?? '',
            attemptAt: (rm['attemptAt'] as num?)?.toInt() ?? 0,
            sentAt: (rm['sentAt'] as num?)?.toInt() ?? 0,
          );
        }).toList();
    return ZatcaSendSummary(
      attempted: (m['attempted'] as num?)?.toInt() ?? 0,
      accepted: (m['accepted'] as num?)?.toInt() ?? 0,
      rejected: (m['rejected'] as num?)?.toInt() ?? 0,
      excluded: (m['excluded'] as num?)?.toInt() ?? 0,
      message: m['message'] as String? ?? '',
      updates: updates,
    );
  }

  Future<ZatcaConfigInfo?> restoreConfig(Map<String, dynamic> json) async {
    try {
      final Map<dynamic, dynamic>? raw = await _channel
          .invokeMapMethod<dynamic, dynamic>('restoreConfig', json);
      if (raw == null) return null;
      return ZatcaConfigInfo.fromJson(
        raw.map((dynamic k, dynamic v) => MapEntry<String, dynamic>('$k', v)),
      );
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  Map<String, dynamic> _receiptPayload(ShopSettings shop, SaleInvoice inv) {
    return <String, dynamic>{
      'shop': <String, dynamic>{
        'name': shop.name,
        'nameEn': shop.nameEn,
        'address': shop.address,
        'phone': shop.phone,
        // Invoice VAT box: shop setting, else the linked ZATCA VAT.
        'vatNumber': shop.vatNumber.isNotEmpty
            ? shop.vatNumber
            : inv.zatcaVatNumber,
      },
      'invoice': <String, dynamic>{
        'number': inv.number,
        'createdAt': inv.createdAt.millisecondsSinceEpoch,
        'customerName': inv.clientId == null ? '' : inv.clientName,
        'itemsTotalMinor': inv.itemsTotalMinor,
        'discountMinor': inv.discountMinor,
        'grandTotalMinor': inv.grandTotalMinor,
        'exVatMinor': inv.exVatMinor,
        'vatMinor': inv.vatMinor,
        'cashMinor': moneyToMinor(inv.cashAmount),
        'cardMinor': moneyToMinor(inv.cardAmount),
        'debtMinor': moneyToMinor(inv.debtAmount),
        'prepaidMinor': moneyToMinor(inv.prepaidAmount),
        // Dart-computed payload (Phase 2 stored, else Phase 1) so the
        // native receipt always receives a barcode to draw.
        'qrPayload': invoiceQrPayload(shop, inv),
        'items': inv.items
            .map(
              (SaleItem i) => <String, dynamic>{
                'name': i.name,
                'qtyMilli': i.qtyMilli,
                'priceMinor': i.priceMinor,
                'lineTotalMinor': i.lineTotalMinor,
              },
            )
            .toList(),
      },
    };
  }

  Future<Uint8List> receiptPng(ShopSettings shop, SaleInvoice inv) async {
    final Uint8List? bytes = await _channel.invokeMethod<Uint8List>(
      'receiptPng',
      _receiptPayload(shop, inv),
    );
    if (bytes == null) throw StateError('تعذر إنشاء صورة الفاتورة');
    return bytes;
  }

  Future<Uint8List> receiptPdf(ShopSettings shop, SaleInvoice inv) async {
    final Uint8List? bytes = await _channel.invokeMethod<Uint8List>(
      'receiptPdf',
      _receiptPayload(shop, inv),
    );
    if (bytes == null) throw StateError('تعذر إنشاء PDF الفاتورة');
    return bytes;
  }

  Future<void> printReceipt(ShopSettings shop, SaleInvoice inv) async {
    await _channel.invokeMethod<bool>(
      'printReceipt',
      _receiptPayload(shop, inv),
    );
  }

  /// Android system print of a PDF built in Dart from the same invoice
  /// image shown/shared, so the Saudi QR barcode inside it is guaranteed.
  Future<void> printPdf(Uint8List pdfBytes, String jobName) async {
    await _channel.invokeMethod<bool>('printPdf', <String, dynamic>{
      'pdfBytes': pdfBytes,
      'jobName': jobName,
    });
  }
}

class ZatcaInvoiceUpdate {
  const ZatcaInvoiceUpdate({
    required this.id,
    required this.status,
    required this.error,
    required this.attemptAt,
    required this.sentAt,
  });
  final String id;
  final ZatcaStatus status;
  final String error;
  final int attemptAt;
  final int sentAt;
}

class ZatcaSendSummary {
  const ZatcaSendSummary({
    required this.attempted,
    required this.accepted,
    required this.rejected,
    required this.excluded,
    required this.message,
    required this.updates,
  });
  final int attempted;
  final int accepted;
  final int rejected;
  final int excluded;
  final String message;
  final List<ZatcaInvoiceUpdate> updates;
}
