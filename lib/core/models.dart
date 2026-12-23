import 'dart:convert';

enum SalaryType {
  government,
  privateSector,
  retired,
  socialSecurity,
  noSalary,
  other,
}

extension SalaryTypeX on SalaryType {
  String get labelAr {
    switch (this) {
      case SalaryType.government:
        return 'راتب حكومي';
      case SalaryType.privateSector:
        return 'راتب قطاع خاص';
      case SalaryType.retired:
        return 'متقاعد';
      case SalaryType.socialSecurity:
        return 'ضمان اجتماعي';
      case SalaryType.noSalary:
        return 'بدون راتب';
      case SalaryType.other:
        return 'اخرى';
    }
  }

  int? get defaultDay {
    switch (this) {
      case SalaryType.government:
        return 27;
      case SalaryType.privateSector:
        return null;
      case SalaryType.retired:
        return 25;
      case SalaryType.socialSecurity:
        return 1;
      case SalaryType.noSalary:
        return null;
      case SalaryType.other:
        return null;
    }
  }

  bool get needsManualDay =>
      this == SalaryType.privateSector || this == SalaryType.other;
}

DateTime saudiSalaryDueDateFrom({
  required DateTime from,
  required SalaryType salaryType,
  int? salaryDay,
}) {
  final int? configuredDay = salaryDay ?? salaryType.defaultDay;
  if (configuredDay == null) {
    return from;
  }

  final DateTime fromDate = DateTime(from.year, from.month, from.day);
  DateTime candidate = DateTime(fromDate.year, fromDate.month, configuredDay);
  if (!candidate.isAfter(fromDate)) {
    candidate = DateTime(fromDate.year, fromDate.month + 1, configuredDay);
  }

  // Government salary date in Saudi Arabia is adjusted around weekend.
  if (salaryType == SalaryType.government) {
    if (candidate.weekday == DateTime.friday) {
      candidate = candidate.subtract(const Duration(days: 1));
    } else if (candidate.weekday == DateTime.saturday) {
      candidate = candidate.add(const Duration(days: 1));
    }
  }

  return candidate;
}

class DebtEntry {
  DebtEntry({
    required this.id,
    required this.description,
    required this.amount,
    required this.createdAt,
    required this.dueDate,
    this.isPaid = false,
  });

  final String id;
  final String description;
  final double amount;
  final DateTime createdAt;
  final DateTime dueDate;
  final bool isPaid;

  DebtEntry copyWith({
    String? id,
    String? description,
    double? amount,
    DateTime? createdAt,
    DateTime? dueDate,
    bool? isPaid,
  }) {
    return DebtEntry(
      id: id ?? this.id,
      description: description ?? this.description,
      amount: amount ?? this.amount,
      createdAt: createdAt ?? this.createdAt,
      dueDate: dueDate ?? this.dueDate,
      isPaid: isPaid ?? this.isPaid,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'description': description,
      'amount': amount,
      'createdAt': createdAt.toIso8601String(),
      'dueDate': dueDate.toIso8601String(),
      'isPaid': isPaid,
    };
  }

  factory DebtEntry.fromJson(Map<String, dynamic> json) {
    return DebtEntry(
      id: json['id'] as String,
      description: json['description'] as String,
      amount: (json['amount'] as num).toDouble(),
      createdAt: DateTime.parse(json['createdAt'] as String),
      dueDate: DateTime.parse(json['dueDate'] as String),
      isPaid: json['isPaid'] as bool? ?? false,
    );
  }
}

class Client {
  Client({
    required this.id,
    required this.ledgerNumber,
    required this.pageNumber,
    required this.name,
    required this.phone,
    required this.debtStartDate,
    required this.salaryType,
    required this.deliveryDate,
    this.salaryDay,
    this.debts = const <DebtEntry>[],
  });

  final String id;
  final String ledgerNumber;
  final String pageNumber;
  final String name;
  final String phone;
  final DateTime debtStartDate;
  final SalaryType salaryType;
  final int? salaryDay;
  final DateTime deliveryDate;
  final List<DebtEntry> debts;

  double get totalDebt =>
      debts.fold<double>(0, (double sum, DebtEntry debt) => sum + debt.amount);

  double get paidDebt => debts
      .where((DebtEntry debt) => debt.isPaid)
      .fold<double>(0, (double sum, DebtEntry debt) => sum + debt.amount);

  double get outstandingDebt => totalDebt - paidDebt;

  Client copyWith({
    String? id,
    String? ledgerNumber,
    String? pageNumber,
    String? name,
    String? phone,
    DateTime? debtStartDate,
    SalaryType? salaryType,
    int? salaryDay,
    DateTime? deliveryDate,
    List<DebtEntry>? debts,
  }) {
    return Client(
      id: id ?? this.id,
      ledgerNumber: ledgerNumber ?? this.ledgerNumber,
      pageNumber: pageNumber ?? this.pageNumber,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      debtStartDate: debtStartDate ?? this.debtStartDate,
      salaryType: salaryType ?? this.salaryType,
      salaryDay: salaryDay ?? this.salaryDay,
      deliveryDate: deliveryDate ?? this.deliveryDate,
      debts: debts ?? this.debts,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'ledgerNumber': ledgerNumber,
      'pageNumber': pageNumber,
      'name': name,
      'phone': phone,
      'debtStartDate': debtStartDate.toIso8601String(),
      'salaryType': salaryType.name,
      'salaryDay': salaryDay,
      'deliveryDate': deliveryDate.toIso8601String(),
      'debts': debts.map((DebtEntry debt) => debt.toJson()).toList(),
    };
  }

  factory Client.fromJson(Map<String, dynamic> json) {
    return Client(
      id: json['id'] as String,
      ledgerNumber: json['ledgerNumber'] as String,
      pageNumber: json['pageNumber'] as String,
      name: json['name'] as String,
      phone: json['phone'] as String,
      debtStartDate: DateTime.parse(json['debtStartDate'] as String),
      salaryType: SalaryType.values.firstWhere(
        (SalaryType value) => value.name == json['salaryType'],
        orElse: () => SalaryType.noSalary,
      ),
      salaryDay: json['salaryDay'] as int?,
      deliveryDate: DateTime.parse(json['deliveryDate'] as String),
      debts:
          ((json['debts'] as List<dynamic>? ?? <dynamic>[])
                  .cast<Map<String, dynamic>>())
              .map(DebtEntry.fromJson)
              .toList(),
    );
  }
}

String clientsToJson(List<Client> clients) =>
    jsonEncode(clients.map((Client client) => client.toJson()).toList());

List<Client> clientsFromJson(String raw) {
  final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .cast<Map<String, dynamic>>()
      .map((Map<String, dynamic> map) => Client.fromJson(map))
      .toList();
}

// ===== Sales / Products / Shop / ZATCA (v1.3.0, مثل رمز الميعاد) =====

/// Prices are VAT-inclusive (15%); VAT is extracted exactly like ramz-pos:
/// exVat = round(totalMinor * 10000 / 11500), vat = total - exVat.
const int kVatBasisPoints = 1500;

int moneyToMinor(double v) => (v * 100).round();
double minorToMoney(int minor) => minor / 100.0;

class VatSplit {
  const VatSplit(this.exVatMinor, this.vatMinor);
  final int exVatMinor;
  final int vatMinor;
}

VatSplit splitVatInclusive(int grandTotalMinor) {
  final int exVat = (grandTotalMinor * 10000 / (10000 + kVatBasisPoints))
      .round();
  return VatSplit(exVat, grandTotalMinor - exVat);
}

enum PaymentMethod { cash, card, credit, mixed }

extension PaymentMethodX on PaymentMethod {
  String get labelAr {
    switch (this) {
      case PaymentMethod.cash:
        return 'كاش';
      case PaymentMethod.card:
        return 'شبكة';
      case PaymentMethod.credit:
        return 'آجل';
      case PaymentMethod.mixed:
        return 'مختلط (كاش + شبكة)';
    }
  }
}

class SaleItem {
  SaleItem({
    required this.name,
    required this.quantity,
    required this.price,
    this.productId,
    this.unit = 'حبة',
    this.cost = 0,
  });
  final String name;
  final double quantity; // decimal, e.g. 0.750 kg
  final double price; // VAT-inclusive per unit
  final String? productId;
  final String unit;
  final double cost;

  int get qtyMilli => (quantity * 1000).round();
  int get priceMinor => moneyToMinor(price);
  int get lineTotalMinor => (priceMinor * qtyMilli + 500) ~/ 1000;
  double get lineTotal => minorToMoney(lineTotalMinor);

  SaleItem copyWith({double? quantity, double? price, String? name}) =>
      SaleItem(
        name: name ?? this.name,
        quantity: quantity ?? this.quantity,
        price: price ?? this.price,
        productId: productId,
        unit: unit,
        cost: cost,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'quantity': quantity,
    'price': price,
    'productId': productId,
    'unit': unit,
    'cost': cost,
  };
  factory SaleItem.fromJson(Map<String, dynamic> json) => SaleItem(
    name: json['name'] as String? ?? '',
    quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
    price: (json['price'] as num?)?.toDouble() ?? 0,
    productId: json['productId'] as String?,
    unit: json['unit'] as String? ?? 'حبة',
    cost: (json['cost'] as num?)?.toDouble() ?? 0,
  );
}

/// ZATCA reporting status of an invoice (mirrors ramz-pos).
enum ZatcaStatus { none, pending, accepted, rejected, signError }

extension ZatcaStatusX on ZatcaStatus {
  String get code {
    switch (this) {
      case ZatcaStatus.none:
        return 'NONE';
      case ZatcaStatus.pending:
        return 'PENDING';
      case ZatcaStatus.accepted:
        return 'ACCEPTED';
      case ZatcaStatus.rejected:
        return 'REJECTED';
      case ZatcaStatus.signError:
        return 'SIGN_ERROR';
    }
  }

  static ZatcaStatus fromCode(String? code) {
    switch (code) {
      case 'PENDING':
        return ZatcaStatus.pending;
      case 'ACCEPTED':
        return ZatcaStatus.accepted;
      case 'REJECTED':
        return ZatcaStatus.rejected;
      case 'SIGN_ERROR':
        return ZatcaStatus.signError;
      default:
        return ZatcaStatus.none;
    }
  }
}

class SaleInvoice {
  SaleInvoice({
    required this.id,
    required this.number,
    required this.createdAt,
    required this.items,
    required this.discount,
    required this.paymentMethod,
    this.clientId,
    this.clientName = 'عميل نقدي',
    this.cashAmount = 0,
    this.cardAmount = 0,
    this.debtAmount = 0,
    this.prepaidAmount = 0,
    this.zatcaUuid = '',
    this.zatcaIcv = 0,
    this.zatcaPih = '',
    this.zatcaHash = '',
    this.zatcaQr = '',
    this.zatcaXml = '',
    this.zatcaStatus = ZatcaStatus.none,
    this.zatcaError = '',
    this.zatcaAttempts = 0,
    this.zatcaLastAttemptAt,
    this.zatcaSentAt,
    this.zatcaEnv = '',
    this.zatcaVatNumber = '',
  });
  final String id;
  final int number;
  final DateTime createdAt;
  final List<SaleItem> items;
  final double discount;
  final PaymentMethod paymentMethod;
  final String? clientId;
  final String clientName;
  final double cashAmount;
  final double cardAmount;
  final double debtAmount; // آجل portion linked to the client's debt
  final double prepaidAmount; // عربون مدفوع مسبقًا (طلب مسبق)
  final String zatcaUuid;
  final int zatcaIcv;
  final String zatcaPih;
  final String zatcaHash;
  final String zatcaQr;
  final String zatcaXml;
  final ZatcaStatus zatcaStatus;
  final String zatcaError;
  final int zatcaAttempts;
  final DateTime? zatcaLastAttemptAt;
  final DateTime? zatcaSentAt;
  final String zatcaEnv;
  final String zatcaVatNumber;

  int get itemsTotalMinor =>
      items.fold<int>(0, (int s, SaleItem i) => s + i.lineTotalMinor);
  int get discountMinor {
    final int d = moneyToMinor(discount);
    if (d < 0) return 0;
    return d > itemsTotalMinor ? itemsTotalMinor : d;
  }

  int get grandTotalMinor => itemsTotalMinor - discountMinor;
  VatSplit get vatSplit => splitVatInclusive(grandTotalMinor);
  int get exVatMinor => vatSplit.exVatMinor;
  int get vatMinor => vatSplit.vatMinor;
  double get subtotal => minorToMoney(itemsTotalMinor);
  double get total => minorToMoney(grandTotalMinor);
  double get exVat => minorToMoney(exVatMinor);
  double get vat => minorToMoney(vatMinor);
  double get paidAmount => cashAmount + cardAmount + prepaidAmount;
  double get remainingAmount => debtAmount;
  String get debtEntryId => 'sale-debt-$id';
  bool get isSigned => zatcaHash.isNotEmpty && zatcaIcv > 0;
  bool get isOverdue =>
      zatcaStatus == ZatcaStatus.pending &&
      createdAt.isBefore(DateTime.now().subtract(const Duration(hours: 24)));

  SaleInvoice copyWith({
    List<SaleItem>? items,
    double? discount,
    PaymentMethod? paymentMethod,
    String? clientId,
    bool clearClient = false,
    String? clientName,
    double? cashAmount,
    double? cardAmount,
    double? debtAmount,
    double? prepaidAmount,
    String? zatcaUuid,
    int? zatcaIcv,
    String? zatcaPih,
    String? zatcaHash,
    String? zatcaQr,
    String? zatcaXml,
    ZatcaStatus? zatcaStatus,
    String? zatcaError,
    int? zatcaAttempts,
    DateTime? zatcaLastAttemptAt,
    DateTime? zatcaSentAt,
    String? zatcaEnv,
    String? zatcaVatNumber,
  }) {
    return SaleInvoice(
      id: id,
      number: number,
      createdAt: createdAt,
      items: items ?? this.items,
      discount: discount ?? this.discount,
      paymentMethod: paymentMethod ?? this.paymentMethod,
      clientId: clearClient ? null : (clientId ?? this.clientId),
      clientName: clientName ?? this.clientName,
      cashAmount: cashAmount ?? this.cashAmount,
      cardAmount: cardAmount ?? this.cardAmount,
      debtAmount: debtAmount ?? this.debtAmount,
      prepaidAmount: prepaidAmount ?? this.prepaidAmount,
      zatcaUuid: zatcaUuid ?? this.zatcaUuid,
      zatcaIcv: zatcaIcv ?? this.zatcaIcv,
      zatcaPih: zatcaPih ?? this.zatcaPih,
      zatcaHash: zatcaHash ?? this.zatcaHash,
      zatcaQr: zatcaQr ?? this.zatcaQr,
      zatcaXml: zatcaXml ?? this.zatcaXml,
      zatcaStatus: zatcaStatus ?? this.zatcaStatus,
      zatcaError: zatcaError ?? this.zatcaError,
      zatcaAttempts: zatcaAttempts ?? this.zatcaAttempts,
      zatcaLastAttemptAt: zatcaLastAttemptAt ?? this.zatcaLastAttemptAt,
      zatcaSentAt: zatcaSentAt ?? this.zatcaSentAt,
      zatcaEnv: zatcaEnv ?? this.zatcaEnv,
      zatcaVatNumber: zatcaVatNumber ?? this.zatcaVatNumber,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'number': number,
    'createdAt': createdAt.toIso8601String(),
    'items': items.map((SaleItem i) => i.toJson()).toList(),
    'discount': discount,
    'paymentMethod': paymentMethod.name,
    'clientId': clientId,
    'clientName': clientName,
    'cashAmount': cashAmount,
    'cardAmount': cardAmount,
    'debtAmount': debtAmount,
    'prepaidAmount': prepaidAmount,
    'zatcaUuid': zatcaUuid,
    'zatcaIcv': zatcaIcv,
    'zatcaPih': zatcaPih,
    'zatcaHash': zatcaHash,
    'zatcaQr': zatcaQr,
    'zatcaXml': zatcaXml,
    'zatcaStatus': zatcaStatus.code,
    'zatcaError': zatcaError,
    'zatcaAttempts': zatcaAttempts,
    'zatcaLastAttemptAt': zatcaLastAttemptAt?.toIso8601String(),
    'zatcaSentAt': zatcaSentAt?.toIso8601String(),
    'zatcaEnv': zatcaEnv,
    'zatcaVatNumber': zatcaVatNumber,
  };

  factory SaleInvoice.fromJson(Map<String, dynamic> json) {
    final PaymentMethod method = PaymentMethod.values.firstWhere(
      (PaymentMethod v) => v.name == json['paymentMethod'],
      orElse: () => PaymentMethod.cash,
    );
    final List<SaleItem> items =
        ((json['items'] as List<dynamic>? ?? <dynamic>[])
                .cast<Map<String, dynamic>>())
            .map(SaleItem.fromJson)
            .toList();
    final double discount = (json['discount'] as num?)?.toDouble() ?? 0;
    // Legacy invoices (pre-v1.3) have no cash/card/debt split: derive it
    // from the payment method so totals/payment labels stay correct.
    final int itemsMinor = items.fold<int>(
      0,
      (int s, SaleItem i) => s + i.lineTotalMinor,
    );
    int discMinor = moneyToMinor(discount);
    if (discMinor < 0) discMinor = 0;
    if (discMinor > itemsMinor) discMinor = itemsMinor;
    final double grand = minorToMoney(itemsMinor - discMinor);
    double cash = (json['cashAmount'] as num?)?.toDouble() ?? 0;
    double card = (json['cardAmount'] as num?)?.toDouble() ?? 0;
    double debt = (json['debtAmount'] as num?)?.toDouble() ?? 0;
    if (json['cashAmount'] == null &&
        json['cardAmount'] == null &&
        json['debtAmount'] == null) {
      switch (method) {
        case PaymentMethod.cash:
          cash = grand;
          break;
        case PaymentMethod.card:
          card = grand;
          break;
        case PaymentMethod.credit:
          debt = grand;
          break;
        case PaymentMethod.mixed:
          cash = grand;
          break;
      }
    }
    DateTime? parseDate(dynamic v) =>
        v is String && v.isNotEmpty ? DateTime.tryParse(v) : null;
    return SaleInvoice(
      id: json['id'] as String,
      number: (json['number'] as num?)?.toInt() ?? 0,
      createdAt: DateTime.parse(json['createdAt'] as String),
      items: items,
      discount: discount,
      paymentMethod: method,
      clientId: json['clientId'] as String?,
      clientName: json['clientName'] as String? ?? 'عميل نقدي',
      cashAmount: cash,
      cardAmount: card,
      debtAmount: debt,
      prepaidAmount: (json['prepaidAmount'] as num?)?.toDouble() ?? 0,
      zatcaUuid: json['zatcaUuid'] as String? ?? '',
      zatcaIcv: (json['zatcaIcv'] as num?)?.toInt() ?? 0,
      zatcaPih: json['zatcaPih'] as String? ?? '',
      zatcaHash: json['zatcaHash'] as String? ?? '',
      zatcaQr: json['zatcaQr'] as String? ?? '',
      zatcaXml: json['zatcaXml'] as String? ?? '',
      zatcaStatus: ZatcaStatusX.fromCode(json['zatcaStatus'] as String?),
      zatcaError: json['zatcaError'] as String? ?? '',
      zatcaAttempts: (json['zatcaAttempts'] as num?)?.toInt() ?? 0,
      zatcaLastAttemptAt: parseDate(json['zatcaLastAttemptAt']),
      zatcaSentAt: parseDate(json['zatcaSentAt']),
      zatcaEnv: json['zatcaEnv'] as String? ?? '',
      zatcaVatNumber: json['zatcaVatNumber'] as String? ?? '',
    );
  }
}

String salesToJson(List<SaleInvoice> sales) =>
    jsonEncode(sales.map((SaleInvoice s) => s.toJson()).toList());

List<SaleInvoice> salesFromJson(String raw) {
  final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .cast<Map<String, dynamic>>()
      .map((Map<String, dynamic> map) => SaleInvoice.fromJson(map))
      .toList();
}

// ===== Products =====

class Product {
  Product({
    required this.id,
    required this.name,
    required this.price,
    this.cost = 0,
    this.unit = 'كجم',
    this.stock = 0,
    this.lowThreshold = 5,
    this.barcode = '',
    this.category = '',
    this.imageBase64 = '',
    this.active = true,
    this.favorite = false,
  });
  final String id;
  final String name;
  final double price; // VAT-inclusive
  final double cost;
  final String unit; // كجم | حبة
  final double stock;
  final double lowThreshold;
  final String barcode;
  final String category;
  final String imageBase64;
  final bool active;
  final bool favorite;

  bool get isLowStock => active && stock <= lowThreshold;

  Product copyWith({
    String? name,
    double? price,
    double? cost,
    String? unit,
    double? stock,
    double? lowThreshold,
    String? barcode,
    String? category,
    String? imageBase64,
    bool? active,
    bool? favorite,
  }) {
    return Product(
      id: id,
      name: name ?? this.name,
      price: price ?? this.price,
      cost: cost ?? this.cost,
      unit: unit ?? this.unit,
      stock: stock ?? this.stock,
      lowThreshold: lowThreshold ?? this.lowThreshold,
      barcode: barcode ?? this.barcode,
      category: category ?? this.category,
      imageBase64: imageBase64 ?? this.imageBase64,
      active: active ?? this.active,
      favorite: favorite ?? this.favorite,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'price': price,
    'cost': cost,
    'unit': unit,
    'stock': stock,
    'lowThreshold': lowThreshold,
    'barcode': barcode,
    'category': category,
    'imageBase64': imageBase64,
    'active': active,
    'favorite': favorite,
  };

  factory Product.fromJson(Map<String, dynamic> json) => Product(
    id: json['id'] as String? ?? '',
    name: json['name'] as String? ?? '',
    price: (json['price'] as num?)?.toDouble() ?? 0,
    cost: (json['cost'] as num?)?.toDouble() ?? 0,
    unit: json['unit'] as String? ?? 'كجم',
    stock: (json['stock'] as num?)?.toDouble() ?? 0,
    lowThreshold: (json['lowThreshold'] as num?)?.toDouble() ?? 5,
    barcode: json['barcode'] as String? ?? '',
    category: json['category'] as String? ?? '',
    imageBase64: json['imageBase64'] as String? ?? '',
    active: json['active'] as bool? ?? true,
    favorite: json['favorite'] as bool? ?? false,
  );
}

String productsToJson(List<Product> products) =>
    jsonEncode(products.map((Product p) => p.toJson()).toList());

List<Product> productsFromJson(String raw) {
  final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .cast<Map<String, dynamic>>()
      .map((Map<String, dynamic> map) => Product.fromJson(map))
      .toList();
}

// ===== Shop settings (invoice header) =====

class ShopSettings {
  const ShopSettings({
    this.name = 'ملحمة رمز الميعاد',
    this.nameEn = 'Ramz Al-Miaad Butcher Shop',
    this.address = 'سكاكا',
    this.phone = '',
    this.vatNumber = '',
  });
  final String name;
  final String nameEn;
  final String address;
  final String phone;
  final String vatNumber;

  ShopSettings copyWith({
    String? name,
    String? nameEn,
    String? address,
    String? phone,
    String? vatNumber,
  }) {
    return ShopSettings(
      name: name ?? this.name,
      nameEn: nameEn ?? this.nameEn,
      address: address ?? this.address,
      phone: phone ?? this.phone,
      vatNumber: vatNumber ?? this.vatNumber,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'nameEn': nameEn,
    'address': address,
    'phone': phone,
    'vatNumber': vatNumber,
  };

  factory ShopSettings.fromJson(Map<String, dynamic> json) => ShopSettings(
    name: json['name'] as String? ?? 'ملحمة رمز الميعاد',
    nameEn: json['nameEn'] as String? ?? '',
    address: json['address'] as String? ?? '',
    phone: json['phone'] as String? ?? '',
    vatNumber: json['vatNumber'] as String? ?? '',
  );
}

// ===== ZATCA link (non-secret mirror; secrets stay native) =====

class ZatcaConfigInfo {
  const ZatcaConfigInfo({
    this.env = 'PRODUCTION',
    this.enabled = false,
    this.status = 'NOT_LINKED',
    this.orgName = '',
    this.vatNumber = '',
    this.crNumber = '',
    this.street = '',
    this.additionalStreet = '',
    this.buildingNumber = '',
    this.district = '',
    this.city = '',
    this.postalZone = '',
    this.businessCategory = '',
    this.deviceName = '',
    this.branchName = '',
    this.deviceSerial = '',
    this.invoiceType = '1100',
    this.lastIcv = 0,
    this.lastHash = '',
    this.chainEnv = '',
    this.chainVatNumber = '',
    this.lastError = '',
    this.linkedAt = 0,
    this.hasSecrets = false,
  });
  final String env;
  final bool enabled;
  final String status;
  final String orgName;
  final String vatNumber;
  final String crNumber;
  final String street;
  final String additionalStreet;
  final String buildingNumber;
  final String district;
  final String city;
  final String postalZone;
  final String businessCategory;
  final String deviceName;
  final String branchName;
  final String deviceSerial;
  final String invoiceType;
  final int lastIcv;
  final String lastHash;
  final String chainEnv;
  final String chainVatNumber;
  final String lastError;
  final int linkedAt;
  final bool hasSecrets;

  bool get isLinked => status == 'PRODUCTION';
  bool get isActive => isLinked && enabled && hasSecrets;
  bool get hasChain => lastIcv > 0 || lastHash.isNotEmpty;
  String get chainEnvEffective =>
      chainEnv.isNotEmpty ? chainEnv : (hasChain ? env : '');
  String get chainVatEffective =>
      chainVatNumber.isNotEmpty ? chainVatNumber : (hasChain ? vatNumber : '');

  String get envLabelAr {
    switch (env) {
      case 'SANDBOX':
        return 'تجريبي (Sandbox)';
      case 'SIMULATION':
        return 'محاكاة (Simulation)';
      default:
        return 'إنتاج (Production)';
    }
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'env': env,
    'enabled': enabled,
    'status': status,
    'orgName': orgName,
    'vatNumber': vatNumber,
    'crNumber': crNumber,
    'street': street,
    'additionalStreet': additionalStreet,
    'buildingNumber': buildingNumber,
    'district': district,
    'city': city,
    'postalZone': postalZone,
    'businessCategory': businessCategory,
    'deviceName': deviceName,
    'branchName': branchName,
    'deviceSerial': deviceSerial,
    'invoiceType': invoiceType,
    'lastIcv': lastIcv,
    'lastHash': lastHash,
    'chainEnv': chainEnv,
    'chainVatNumber': chainVatNumber,
    'lastError': lastError,
    'linkedAt': linkedAt,
    // hasSecrets deliberately excluded: secrets never enter a backup.
  };

  factory ZatcaConfigInfo.fromJson(Map<String, dynamic> json) {
    String s(String k, [String d = '']) => json[k] as String? ?? d;
    return ZatcaConfigInfo(
      env: s('env', 'PRODUCTION'),
      enabled: json['enabled'] as bool? ?? false,
      status: s('status', 'NOT_LINKED'),
      orgName: s('orgName'),
      vatNumber: s('vatNumber'),
      crNumber: s('crNumber'),
      street: s('street'),
      additionalStreet: s('additionalStreet'),
      buildingNumber: s('buildingNumber'),
      district: s('district'),
      city: s('city'),
      postalZone: s('postalZone'),
      businessCategory: s('businessCategory'),
      deviceName: s('deviceName'),
      branchName: s('branchName'),
      deviceSerial: s('deviceSerial'),
      invoiceType: s('invoiceType', '1100'),
      lastIcv: (json['lastIcv'] as num?)?.toInt() ?? 0,
      lastHash: s('lastHash'),
      chainEnv: s('chainEnv'),
      chainVatNumber: s('chainVatNumber'),
      lastError: s('lastError'),
      linkedAt: (json['linkedAt'] as num?)?.toInt() ?? 0,
      hasSecrets: json['hasSecrets'] as bool? ?? false,
    );
  }
}

// ===== Invoice edit/delete rules (ported from ramz InvoiceEditLogic) =====

bool invoiceBelongsToLink(SaleInvoice inv, ZatcaConfigInfo? config) {
  if (config == null) return false;
  return inv.zatcaEnv.trim() == config.env.trim() &&
      inv.zatcaVatNumber.trim() == config.vatNumber.trim();
}

bool _isCurrentChain(SaleInvoice inv, ZatcaConfigInfo? config) {
  if (config == null || !config.hasChain) return false;
  return inv.zatcaEnv.trim() == config.chainEnvEffective.trim() &&
      inv.zatcaVatNumber.trim() == config.chainVatEffective.trim();
}

bool _hasLaterInChain(SaleInvoice inv, List<SaleInvoice> all) {
  return all.any(
    (SaleInvoice other) =>
        other.id != inv.id &&
        other.isSigned &&
        other.zatcaIcv >= inv.zatcaIcv &&
        other.zatcaEnv.trim() == inv.zatcaEnv.trim() &&
        other.zatcaVatNumber.trim() == inv.zatcaVatNumber.trim(),
  );
}

/// Null = editable; otherwise Arabic reason (ramz rules).
String? saleEditBlockReason(
  SaleInvoice inv,
  ZatcaConfigInfo? config,
  List<SaleInvoice> all,
) {
  switch (inv.zatcaStatus) {
    case ZatcaStatus.accepted:
      return 'أُرسلت هذه الفاتورة للهيئة فلا يمكن تعديلها';
    case ZatcaStatus.rejected:
      return 'أُرسلت هذه الفاتورة للهيئة ورُفضت فلا يمكن تعديلها';
    case ZatcaStatus.none:
    case ZatcaStatus.signError:
      return null;
    case ZatcaStatus.pending:
      break;
  }
  if (!inv.isSigned || inv.zatcaEnv.isEmpty || inv.zatcaVatNumber.isEmpty) {
    return 'بيانات توقيع هذه الفاتورة ناقصة فلا يمكن تعديلها بأمان';
  }
  if (_hasLaterInChain(inv, all)) {
    return 'هذه الفاتورة مرتبطة بسلسلة فواتير لاحقة موقعة بعدها، '
        'فيجب إرسالها للهيئة كما هي ولا يمكن تعديلها';
  }
  if (!_isCurrentChain(inv, config)) {
    if (config == null) {
      return 'هذه الفاتورة موقعة وبانتظار الإرسال للهيئة، ولا يوجد '
          'ربط مفعّل لإعادة توقيعها بعد التعديل';
    }
    if (invoiceBelongsToLink(inv, config)) {
      return 'عداد سلسلة فواتير الهيئة الحالي لا يطابق هذه الفاتورة، '
          'فلا يمكن تعديلها بأمان';
    }
    return 'هذه الفاتورة معلّقة من ربط سابق (بيئة/رقم ضريبي '
        'مختلف) ولا يمكن إعادة توقيعها بالشهادة الحالية فلا يمكن تعديلها';
  }
  if (config == null || config.lastIcv != inv.zatcaIcv) {
    return 'عداد سلسلة فواتير الهيئة الحالي لا يطابق هذه الفاتورة، '
        'فلا يمكن تعديلها بأمان';
  }
  if (!config.isActive) {
    return 'الربط مع الهيئة غير مفعّل الآن فلا يمكن إعادة توقيع '
        'الفاتورة بعد تعديلها؛ فعّل الربط أولًا';
  }
  return null;
}

/// Null = deletable; otherwise Arabic reason (ramz rules).
String? saleDeleteBlockReason(
  SaleInvoice inv,
  ZatcaConfigInfo? config,
  List<SaleInvoice> all,
) {
  switch (inv.zatcaStatus) {
    case ZatcaStatus.accepted:
      return 'أُرسلت هذه الفاتورة للهيئة فلا يمكن حذفها';
    case ZatcaStatus.rejected:
      return 'أُرسلت هذه الفاتورة للهيئة ورُفضت فلا يمكن حذفها';
    case ZatcaStatus.none:
    case ZatcaStatus.signError:
      return null;
    case ZatcaStatus.pending:
      break;
  }
  if (!inv.isSigned || inv.zatcaEnv.isEmpty || inv.zatcaVatNumber.isEmpty) {
    return 'بيانات توقيع هذه الفاتورة ناقصة فلا يمكن حذفها بأمان';
  }
  if (_hasLaterInChain(inv, all)) {
    return 'هذه الفاتورة مرتبطة بسلسلة فواتير لاحقة موقعة بعدها، '
        'فيجب إرسالها للهيئة كما هي ولا يمكن حذفها';
  }
  if (_isCurrentChain(inv, config) &&
      config != null &&
      config.lastIcv != inv.zatcaIcv) {
    return 'عداد سلسلة فواتير الهيئة الحالي لا يطابق هذه الفاتورة، '
        'فلا يمكن حذفها بأمان';
  }
  return null;
}

/// Arabic ZATCA status label for lists/details (ramz wording).
String zatcaStatusLabel(SaleInvoice inv, ZatcaConfigInfo? config) {
  switch (inv.zatcaStatus) {
    case ZatcaStatus.pending:
      if (config != null &&
          config.isLinked &&
          !invoiceBelongsToLink(inv, config)) {
        return '⚠️ معلّقة من ربط سابق (بيئة/رقم ضريبي مختلف) — لن تُرسل بالشهادة الحالية';
      }
      if (inv.isOverdue) return '⚠️ لم تُرسل للهيئة (تجاوزت 24 ساعة)';
      return 'بانتظار الإرسال للهيئة';
    case ZatcaStatus.accepted:
      return 'أُرسلت للهيئة ✅';
    case ZatcaStatus.rejected:
      return 'رفضتها الهيئة ❌';
    case ZatcaStatus.signError:
      return 'تعذر توقيعها إلكترونيًا ⚠️';
    case ZatcaStatus.none:
      return '';
  }
}

// ===== Suppliers / Expenses / Daily closing / Alerts (v2.8.0) =====

enum ExpenseType { purchase, expense }

extension ExpenseTypeX on ExpenseType {
  String get code {
    switch (this) {
      case ExpenseType.purchase:
        return 'purchase';
      case ExpenseType.expense:
        return 'expense';
    }
  }

  String get label {
    switch (this) {
      case ExpenseType.purchase:
        return 'مشتريات';
      case ExpenseType.expense:
        return 'مصروف';
    }
  }

  static ExpenseType fromCode(String? code) {
    switch (code) {
      case 'purchase':
        return ExpenseType.purchase;
      case 'expense':
      default:
        return ExpenseType.expense;
    }
  }
}

const List<String> kPurchaseCategories = <String>[
  'لحوم',
  'دواجن',
  'خضار ومستلزمات',
  'تغليف',
  'أخرى',
];

const List<String> kExpenseCategories = <String>[
  'إيجار',
  'رواتب',
  'كهرباء وماء',
  'نقل وتوصيل',
  'صيانة',
  'تسويق',
  'أخرى',
];

class Supplier {
  Supplier({
    required this.id,
    required this.name,
    this.phone = '',
    this.note = '',
    this.createdAt,
  });

  final String id;
  final String name;
  final String phone;
  final String note;
  final DateTime? createdAt;

  Supplier copyWith({
    String? id,
    String? name,
    String? phone,
    String? note,
    DateTime? createdAt,
  }) {
    return Supplier(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      note: note ?? this.note,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'phone': phone,
    'note': note,
    'createdAt': createdAt?.toIso8601String(),
  };

  factory Supplier.fromJson(Map<String, dynamic> json) => Supplier(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    phone: json['phone']?.toString() ?? '',
    note: json['note']?.toString() ?? '',
    createdAt: json['createdAt'] is String
        ? DateTime.tryParse(json['createdAt'] as String)
        : null,
  );
}

String suppliersToJson(List<Supplier> suppliers) =>
    jsonEncode(suppliers.map((Supplier s) => s.toJson()).toList());

List<Supplier> suppliersFromJson(String raw) {
  final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .cast<Map<String, dynamic>>()
      .map((Map<String, dynamic> map) => Supplier.fromJson(map))
      .toList();
}

class ExpenseEntry {
  ExpenseEntry({
    required this.id,
    required this.type,
    required this.category,
    this.supplierId,
    this.supplierName = '',
    required this.amount,
    required this.date,
    this.note = '',
    this.paymentMethod = 'cash',
  });

  final String id;
  final ExpenseType type;
  final String category;
  final String? supplierId;
  final String supplierName;
  final double amount;
  final DateTime date;
  final String note;
  final String paymentMethod; // 'cash' | 'card' | 'transfer'

  String get paymentLabel {
    switch (paymentMethod) {
      case 'card':
        return 'شبكة';
      case 'transfer':
        return 'تحويل';
      case 'cash':
      default:
        return 'كاش';
    }
  }

  ExpenseEntry copyWith({
    String? id,
    ExpenseType? type,
    String? category,
    String? supplierId,
    bool clearSupplier = false,
    String? supplierName,
    double? amount,
    DateTime? date,
    String? note,
    String? paymentMethod,
  }) {
    return ExpenseEntry(
      id: id ?? this.id,
      type: type ?? this.type,
      category: category ?? this.category,
      supplierId: clearSupplier ? null : (supplierId ?? this.supplierId),
      supplierName: supplierName ?? this.supplierName,
      amount: amount ?? this.amount,
      date: date ?? this.date,
      note: note ?? this.note,
      paymentMethod: paymentMethod ?? this.paymentMethod,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'type': type.code,
    'category': category,
    'supplierId': supplierId,
    'supplierName': supplierName,
    'amount': amount,
    'date': date.toIso8601String(),
    'note': note,
    'paymentMethod': paymentMethod,
  };

  factory ExpenseEntry.fromJson(Map<String, dynamic> json) {
    final dynamic rawAmount = json['amount'];
    final double amount = rawAmount is num
        ? rawAmount.toDouble()
        : double.tryParse('${rawAmount ?? ''}') ?? 0;
    final dynamic rawDate = json['date'];
    return ExpenseEntry(
      id: json['id']?.toString() ?? '',
      type: ExpenseTypeX.fromCode(json['type']?.toString()),
      category: json['category']?.toString() ?? 'أخرى',
      supplierId: json['supplierId']?.toString(),
      supplierName: json['supplierName']?.toString() ?? '',
      amount: amount,
      date: rawDate is String
          ? (DateTime.tryParse(rawDate) ?? DateTime.now())
          : DateTime.now(),
      note: json['note']?.toString() ?? '',
      paymentMethod: json['paymentMethod']?.toString() ?? 'cash',
    );
  }
}

String expensesToJson(List<ExpenseEntry> expenses) =>
    jsonEncode(expenses.map((ExpenseEntry e) => e.toJson()).toList());

List<ExpenseEntry> expensesFromJson(String raw) {
  final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .cast<Map<String, dynamic>>()
      .map((Map<String, dynamic> map) => ExpenseEntry.fromJson(map))
      .toList();
}

/// End-of-day summary for one calendar day (see DebtStore.dailyClosing).
class DailyClosing {
  const DailyClosing({
    required this.date,
    required this.salesTotal,
    required this.cashTotal,
    required this.cardTotal,
    required this.creditTotal,
    required this.debtsTotal,
    required this.expensesTotal,
    required this.purchasesTotal,
    required this.netProfit,
    required this.expectedCash,
    required this.invoicesCount,
  });

  final DateTime date;
  final double salesTotal;
  final double cashTotal;
  final double cardTotal;
  final double creditTotal;
  final double debtsTotal;
  final double expensesTotal;
  final double purchasesTotal;
  final double netProfit;
  final double expectedCash;
  final int invoicesCount;

  String toShareText() {
    String money(double v) => '${v.toStringAsFixed(2)} ر.س';
    String two(int v) => v.toString().padLeft(2, '0');
    final String day = '${date.year}/${two(date.month)}/${two(date.day)}';
    return '🧾 إقفال اليوم $day\n'
        'عدد الفواتير: $invoicesCount\n'
        'إجمالي المبيعات: ${money(salesTotal)}\n'
        'كاش: ${money(cashTotal)}\n'
        'شبكة: ${money(cardTotal)}\n'
        'آجل: ${money(creditTotal)}\n'
        'ديون جديدة: ${money(debtsTotal)}\n'
        'المشتريات: ${money(purchasesTotal)}\n'
        'المصروفات: ${money(expensesTotal)}\n'
        'صافي الربح: ${money(netProfit)}\n'
        'النقد المتوقع في الدرج: ${money(expectedCash)}';
  }
}

/// One in-app alert row (see DebtStore.appAlerts).
class AppAlert {
  const AppAlert({
    required this.kind,
    required this.title,
    required this.message,
    required this.count,
  });

  final String kind;
  final String title;
  final String message;
  final int count;
}

// ===== Pre-orders / الطلبات المسبقة (v2.9.0) =====

enum PreOrderStatus { newOrder, preparing, ready, delivered, cancelled }

extension PreOrderStatusX on PreOrderStatus {
  String get code {
    switch (this) {
      case PreOrderStatus.newOrder:
        return 'new';
      case PreOrderStatus.preparing:
        return 'preparing';
      case PreOrderStatus.ready:
        return 'ready';
      case PreOrderStatus.delivered:
        return 'delivered';
      case PreOrderStatus.cancelled:
        return 'cancelled';
    }
  }

  String get label {
    switch (this) {
      case PreOrderStatus.newOrder:
        return 'جديد';
      case PreOrderStatus.preparing:
        return 'قيد التجهيز';
      case PreOrderStatus.ready:
        return 'جاهز';
      case PreOrderStatus.delivered:
        return 'تم التسليم';
      case PreOrderStatus.cancelled:
        return 'ملغي';
    }
  }

  bool get isActive =>
      this == PreOrderStatus.newOrder ||
      this == PreOrderStatus.preparing ||
      this == PreOrderStatus.ready;

  static PreOrderStatus fromCode(String? code) {
    switch (code) {
      case 'preparing':
        return PreOrderStatus.preparing;
      case 'ready':
        return PreOrderStatus.ready;
      case 'delivered':
        return PreOrderStatus.delivered;
      case 'cancelled':
        return PreOrderStatus.cancelled;
      case 'new':
      default:
        return PreOrderStatus.newOrder;
    }
  }
}

class PreOrderItem {
  PreOrderItem({
    required this.name,
    this.quantity = 1,
    this.unit = 'حبة',
    this.price = 0,
    this.productId,
  });

  final String name;
  final double quantity;
  final String unit; // حبة | كجم | ذبيحة | نصف | ربع
  final double price; // VAT-inclusive per unit, 0 = not priced yet
  final String? productId;

  double get lineTotal => minorToMoney(
    ((moneyToMinor(price) * (quantity * 1000).round()) + 500) ~/ 1000,
  );

  Map<String, dynamic> toJson() => <String, dynamic>{
    'name': name,
    'quantity': quantity,
    'unit': unit,
    'price': price,
    'productId': productId,
  };

  factory PreOrderItem.fromJson(Map<String, dynamic> json) => PreOrderItem(
    name: json['name']?.toString() ?? '',
    quantity: (json['quantity'] as num?)?.toDouble() ?? 1,
    unit: json['unit']?.toString() ?? 'حبة',
    price: (json['price'] as num?)?.toDouble() ?? 0,
    productId: json['productId']?.toString(),
  );
}

class PreOrder {
  PreOrder({
    required this.id,
    this.number = 0,
    this.clientId,
    required this.clientName,
    this.clientPhone = '',
    required this.items,
    this.cuttingNote = '',
    required this.pickupAt,
    this.deposit = 0,
    this.status = PreOrderStatus.newOrder,
    required this.createdAt,
    this.convertedSaleId,
  });

  final String id;
  final int number;
  final String? clientId;
  final String clientName;
  final String clientPhone;
  final List<PreOrderItem> items;
  final String cuttingNote;
  final DateTime pickupAt;
  final double deposit; // عربون مدفوع
  final PreOrderStatus status;
  final DateTime createdAt;
  final String? convertedSaleId;

  double get total =>
      items.fold<double>(0, (double s, PreOrderItem i) => s + i.lineTotal);
  double get remaining {
    final double r = total - deposit;
    return r < 0 ? 0 : minorToMoney(moneyToMinor(r));
  }

  bool get isActive => status.isActive;
  String get itemsSummary => items
      .map(
        (PreOrderItem i) =>
            '${i.name} × ${i.quantity % 1 == 0 ? i.quantity.toInt() : i.quantity} ${i.unit}',
      )
      .join('، ');

  PreOrder copyWith({
    int? number,
    String? clientId,
    bool clearClient = false,
    String? clientName,
    String? clientPhone,
    List<PreOrderItem>? items,
    String? cuttingNote,
    DateTime? pickupAt,
    double? deposit,
    PreOrderStatus? status,
    String? convertedSaleId,
  }) {
    return PreOrder(
      id: id,
      number: number ?? this.number,
      clientId: clearClient ? null : (clientId ?? this.clientId),
      clientName: clientName ?? this.clientName,
      clientPhone: clientPhone ?? this.clientPhone,
      items: items ?? this.items,
      cuttingNote: cuttingNote ?? this.cuttingNote,
      pickupAt: pickupAt ?? this.pickupAt,
      deposit: deposit ?? this.deposit,
      status: status ?? this.status,
      createdAt: createdAt,
      convertedSaleId: convertedSaleId ?? this.convertedSaleId,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'number': number,
    'clientId': clientId,
    'clientName': clientName,
    'clientPhone': clientPhone,
    'items': items.map((PreOrderItem i) => i.toJson()).toList(),
    'cuttingNote': cuttingNote,
    'pickupAt': pickupAt.toIso8601String(),
    'deposit': deposit,
    'status': status.code,
    'createdAt': createdAt.toIso8601String(),
    'convertedSaleId': convertedSaleId,
  };

  factory PreOrder.fromJson(Map<String, dynamic> json) {
    DateTime parse(dynamic v) =>
        v is String ? (DateTime.tryParse(v) ?? DateTime.now()) : DateTime.now();
    return PreOrder(
      id: json['id']?.toString() ?? '',
      number: (json['number'] as num?)?.toInt() ?? 0,
      clientId: json['clientId']?.toString(),
      clientName: json['clientName']?.toString() ?? '',
      clientPhone: json['clientPhone']?.toString() ?? '',
      items:
          ((json['items'] as List<dynamic>? ?? <dynamic>[])
                  .cast<Map<String, dynamic>>())
              .map(PreOrderItem.fromJson)
              .toList(),
      cuttingNote: json['cuttingNote']?.toString() ?? '',
      pickupAt: parse(json['pickupAt']),
      deposit: (json['deposit'] as num?)?.toDouble() ?? 0,
      status: PreOrderStatusX.fromCode(json['status']?.toString()),
      createdAt: parse(json['createdAt']),
      convertedSaleId: json['convertedSaleId']?.toString(),
    );
  }

  /// WhatsApp confirmation text for the customer.
  String toShareText({String shopName = ''}) {
    String two(int v) => v.toString().padLeft(2, '0');
    final int h12 = pickupAt.hour % 12 == 0 ? 12 : pickupAt.hour % 12;
    final String period = pickupAt.hour < 12 ? 'صباحًا' : 'مساءً';
    final StringBuffer b = StringBuffer()
      ..writeln('🧾 *تأكيد طلب مسبق${shopName.isEmpty ? '' : ' — $shopName'}*')
      ..writeln('رقم الطلب: #$number')
      ..writeln('👤 الاسم: $clientName')
      ..writeln('🥩 الطلب: $itemsSummary');
    if (cuttingNote.trim().isNotEmpty) {
      b.writeln('🔪 ملاحظة التقطيع: ${cuttingNote.trim()}');
    }
    b
      ..writeln(
        '📅 الاستلام: ${pickupAt.year}/${two(pickupAt.month)}/${two(pickupAt.day)} الساعة $h12:${two(pickupAt.minute)} $period',
      )
      ..writeln('💰 الإجمالي: ${total.toStringAsFixed(2)} ر.س')
      ..writeln('✅ العربون المدفوع: ${deposit.toStringAsFixed(2)} ر.س')
      ..writeln('🔴 المتبقي عند الاستلام: ${remaining.toStringAsFixed(2)} ر.س')
      ..writeln('📌 الحالة: ${status.label}')
      ..writeln('شكرًا لثقتكم 🌹');
    return b.toString();
  }
}

String preOrdersToJson(List<PreOrder> orders) =>
    jsonEncode(orders.map((PreOrder o) => o.toJson()).toList());

List<PreOrder> preOrdersFromJson(String raw) {
  final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
  return decoded
      .cast<Map<String, dynamic>>()
      .map((Map<String, dynamic> map) => PreOrder.fromJson(map))
      .toList();
}
