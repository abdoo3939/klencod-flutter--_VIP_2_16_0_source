import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart' show DateTimeRange;
import 'package:flutter/services.dart' show rootBundle;
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:shared_preferences/shared_preferences.dart';

import 'models.dart';
import 'services/notification_service.dart';
import 'services/zatca_service.dart';
import 'package:flutter/services.dart' show PlatformException;

class User {
  final String id;
  final String name;
  final String username;
  final String passwordHash;
  final DateTime createdAt;
  final String? email;
  final String? profileImagePath;

  User({
    required this.id,
    required this.name,
    required this.username,
    required this.passwordHash,
    required this.createdAt,
    this.email,
    this.profileImagePath,
  });

  User copyWith({
    String? id,
    String? name,
    String? username,
    String? passwordHash,
    DateTime? createdAt,
    String? email,
    String? profileImagePath,
  }) {
    return User(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      passwordHash: passwordHash ?? this.passwordHash,
      createdAt: createdAt ?? this.createdAt,
      email: email ?? this.email,
      profileImagePath: profileImagePath ?? this.profileImagePath,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'name': name,
    'username': username,
    'passwordHash': passwordHash,
    'createdAt': createdAt.toIso8601String(),
    'email': email,
    'profileImagePath': profileImagePath,
  };

  factory User.fromJson(Map<String, dynamic> json) => User(
    id: json['id'] as String,
    name: json['name'] as String,
    username: json['username'] as String,
    passwordHash: json['passwordHash'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    email: json['email'] as String?,
    profileImagePath: json['profileImagePath'] as String?,
  );
}

class DebtStore extends ChangeNotifier {
  static const String kDefaultAdminUsername = 'admin';
  static const String kDefaultAdminPassword = '0500563303';
  static const String _clientsKey = 'debt_clients_v1';
  static const String _salesKey = 'sales_invoices_v1';
  static const String _productsKey = 'products_v1';
  static const String _expensesKey = 'expenses_v1';
  static const String _suppliersKey = 'suppliers_v1';
  static const String _preOrdersKey = 'pre_orders_v1';
  static const String _themeModeKey = 'ui_theme_mode';
  static const String _fontScaleKey = 'ui_font_scale';
  static const String _autoBackupAtKey = 'auto_backup_at';
  static const String _externalBackupAtKey = 'external_backup_at';
  static const String _shopKey = 'shop_settings_v1';
  static const String _zatcaMirrorKey = 'zatca_config_mirror_v1';
  static const String _lockEnabledKey = 'app_lock_enabled';
  static const String _lockPinKey = 'app_lock_pin';
  static const String _lockModeKey = 'app_lock_mode';
  static const String _usersKey = 'app_users';
  static const String _currentUserKey = 'current_user';
  static const String _isLoggedInKey = 'is_logged_in';
  static const String _notificationsEnabledKey = 'notifications_enabled';
  static const String _summaryNotificationsEnabledKey =
      'summary_notifications_enabled';
  static const String _reminderHourKey = 'reminder_hour';
  static const String _dueSoonWindowDaysKey = 'due_soon_window_days';
  static const String _monthlyCampaignAlertEnabledKey =
      'monthly_campaign_alert_enabled';
  static const String _monthlyCampaignLeadDaysKey =
      'monthly_campaign_lead_days';
  static const String _overdueMonthAlertEnabledKey =
      'overdue_month_alert_enabled';
  static const String _reminderMessageTemplateKey =
      'reminder_message_template_v1';

  /// Default reminder body (before closing line). Placeholders: {name}, {phone},
  /// {amount}, {unpaidCount}, {delayLine}, {delayDays}
  static const String kDefaultReminderMessageTemplate =
      'السلام عليكم {name}\n'
      'نذكركم بوجود مديونية مستحقة عليكم.\n'
      'المبلغ المتبقي: {amount}\n'
      'عدد المديونيات غير المسددة: {unpaidCount}\n'
      '{delayLine}';

  final List<Client> _clients = <Client>[];
  final List<SaleInvoice> _sales = <SaleInvoice>[];
  final List<Product> _products = <Product>[];
  final List<ExpenseEntry> _expenses = <ExpenseEntry>[];
  final List<Supplier> _suppliers = <Supplier>[];
  final List<PreOrder> _preOrders = <PreOrder>[];
  String _themeMode = 'system'; // system | light | dark
  double _fontScale = 1.0;
  DateTime? _lastAutoBackupAt;
  DateTime? _lastExternalBackupAt;
  ShopSettings _shopSettings = const ShopSettings();
  ZatcaConfigInfo? _zatcaConfig;
  bool _sendingZatca = false;
  final List<User> _users = <User>[];
  User? _currentUser;
  bool _ready = false;
  bool _lockEnabled = false;
  String? _pin;
  String _lockMode = 'pin';
  final Map<int, List<Client>> _topDebtorsCache = <int, List<Client>>{};
  bool _notificationsEnabled = true;
  bool _summaryNotificationsEnabled = true;
  int _reminderHour = 9;
  int _dueSoonWindowDays = 7;
  bool _monthlyCampaignAlertEnabled = true;
  int _monthlyCampaignLeadDays = 2;
  bool _overdueMonthAlertEnabled = true;
  String _reminderMessageTemplate = kDefaultReminderMessageTemplate;

  bool get ready => _ready;
  bool get lockEnabled => _lockEnabled;
  String? get pin => _pin;
  String get lockMode => _lockMode;
  List<Client> get clients => List<Client>.unmodifiable(_clients);
  List<SaleInvoice> get sales => List<SaleInvoice>.unmodifiable(_sales);
  List<Product> get products => List<Product>.unmodifiable(_products);

  /// Expenses/purchases, newest first.
  List<ExpenseEntry> get expenses {
    final List<ExpenseEntry> sorted = List<ExpenseEntry>.from(_expenses)
      ..sort((ExpenseEntry a, ExpenseEntry b) => b.date.compareTo(a.date));
    return List<ExpenseEntry>.unmodifiable(sorted);
  }

  List<Supplier> get suppliers => List<Supplier>.unmodifiable(_suppliers);

  /// Pre-orders, nearest pickup first.
  List<PreOrder> get preOrders {
    final List<PreOrder> sorted = List<PreOrder>.from(_preOrders)
      ..sort((PreOrder a, PreOrder b) => a.pickupAt.compareTo(b.pickupAt));
    return List<PreOrder>.unmodifiable(sorted);
  }

  String get themeModeSetting => _themeMode;
  double get fontScaleSetting => _fontScale;
  DateTime? get lastAutoBackupAt => _lastAutoBackupAt;
  DateTime? get lastExternalBackupAt => _lastExternalBackupAt;

  /// True when there is real data and no external (shared/file) backup was
  /// marked in the last 7 days.
  bool get needsExternalBackupReminder {
    final bool hasData =
        _clients.isNotEmpty || _sales.isNotEmpty || _products.isNotEmpty;
    if (!hasData) return false;
    final DateTime? last = _lastExternalBackupAt;
    if (last == null) return true;
    return DateTime.now().difference(last) > const Duration(days: 7);
  }

  ShopSettings get shopSettings => _shopSettings;
  ZatcaConfigInfo? get zatcaConfig => _zatcaConfig;
  bool get zatcaActive => _zatcaConfig?.isActive ?? false;
  List<Product> get lowStockProducts =>
      _products.where((Product p) => p.isLowStock).toList();
  List<String> get productCategories {
    final Set<String> cats = <String>{};
    for (final Product p in _products) {
      if (p.category.trim().isNotEmpty) cats.add(p.category.trim());
    }
    return cats.toList()..sort();
  }

  int get zatcaPendingCount => _sales
      .where((SaleInvoice s) => s.zatcaStatus == ZatcaStatus.pending)
      .length;
  int get zatcaAttentionCount => _sales
      .where(
        (SaleInvoice s) =>
            s.zatcaStatus == ZatcaStatus.rejected ||
            s.zatcaStatus == ZatcaStatus.signError ||
            s.isOverdue,
      )
      .length;
  User? get currentUser => _currentUser;
  bool get isLoggedIn => _currentUser != null;
  bool get notificationsEnabled => _notificationsEnabled;
  bool get summaryNotificationsEnabled => _summaryNotificationsEnabled;
  int get reminderHour => _reminderHour;
  int get dueSoonWindowDays => _dueSoonWindowDays;
  bool get monthlyCampaignAlertEnabled => _monthlyCampaignAlertEnabled;
  int get monthlyCampaignLeadDays => _monthlyCampaignLeadDays;
  bool get overdueMonthAlertEnabled => _overdueMonthAlertEnabled;
  String get reminderMessageTemplate => _reminderMessageTemplate;

  double get totalDebt =>
      _clients.fold<double>(0, (double s, Client c) => s + c.totalDebt);
  double get totalPaid =>
      _clients.fold<double>(0, (double s, Client c) => s + c.paidDebt);
  double get totalOutstanding => totalDebt - totalPaid;
  int get debtsCount =>
      _clients.fold<int>(0, (int sum, Client c) => sum + c.debts.length);
  int get paidDebtsCount => _clients.fold<int>(
    0,
    (int sum, Client c) =>
        sum + c.debts.where((DebtEntry debt) => debt.isPaid).length,
  );
  int get unpaidDebtsCount => debtsCount - paidDebtsCount;
  int get overdueDebtsCount {
    final DateTime today = DateTime.now();
    return _clients.fold<int>(
      0,
      (int sum, Client c) =>
          sum +
          c.debts
              .where(
                (DebtEntry debt) =>
                    !debt.isPaid && debt.dueDate.isBefore(today),
              )
              .length,
    );
  }

  int dueSoonDebtsCount({int withinDays = 7}) {
    final DateTime today = DateTime.now();
    final DateTime edge = today.add(Duration(days: withinDays));
    return _clients.fold<int>(
      0,
      (int sum, Client c) =>
          sum +
          c.debts
              .where(
                (DebtEntry debt) =>
                    !debt.isPaid &&
                    !debt.dueDate.isBefore(today) &&
                    debt.dueDate.isBefore(edge),
              )
              .length,
    );
  }

  double get collectionRate {
    final double total = totalDebt;
    if (total <= 0) {
      return 0;
    }
    return (totalPaid / total).clamp(0, 1);
  }

  List<Client> topDebtors({int limit = 5}) {
    final List<Client>? cached = _topDebtorsCache[limit];
    if (cached != null) {
      return cached;
    }
    final List<Client> sorted = List<Client>.from(_clients)
      ..sort(
        (Client a, Client b) => b.outstandingDebt.compareTo(a.outstandingDebt),
      );
    final List<Client> top = sorted.take(limit).toList(growable: false);
    _topDebtorsCache[limit] = top;
    return top;
  }

  void _invalidateComputedCaches() {
    _topDebtorsCache.clear();
  }

  Future<void> initialize() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? rawClients = prefs.getString(_clientsKey);
    _lockEnabled = prefs.getBool(_lockEnabledKey) ?? false;
    _pin = prefs.getString(_lockPinKey);
    _lockMode = prefs.getString(_lockModeKey) ?? 'pin';
    _notificationsEnabled = prefs.getBool(_notificationsEnabledKey) ?? true;
    _summaryNotificationsEnabled =
        prefs.getBool(_summaryNotificationsEnabledKey) ?? true;
    _reminderHour = prefs.getInt(_reminderHourKey) ?? 9;
    _dueSoonWindowDays = prefs.getInt(_dueSoonWindowDaysKey) ?? 7;
    _monthlyCampaignAlertEnabled =
        prefs.getBool(_monthlyCampaignAlertEnabledKey) ?? true;
    _monthlyCampaignLeadDays = prefs.getInt(_monthlyCampaignLeadDaysKey) ?? 2;
    _overdueMonthAlertEnabled =
        prefs.getBool(_overdueMonthAlertEnabledKey) ?? true;
    _reminderMessageTemplate =
        prefs.getString(_reminderMessageTemplateKey) ??
        kDefaultReminderMessageTemplate;

    final String? rawUsers = prefs.getString(_usersKey);
    if (rawUsers != null && rawUsers.isNotEmpty) {
      final List<dynamic> usersList = jsonDecode(rawUsers) as List<dynamic>;
      _users.clear();
      _users.addAll(
        usersList.map((dynamic u) => User.fromJson(u as Map<String, dynamic>)),
      );
    }

    if (_ensureDefaultAdminUser()) {
      await _saveUsers();
    }

    final String? currentUserId = prefs.getString(_currentUserKey);
    if (currentUserId != null && currentUserId.isNotEmpty) {
      _currentUser = _users.cast<User?>().firstWhere(
        (User? u) => u?.id == currentUserId,
        orElse: () => null,
      );
    }

    if (rawClients != null && rawClients.isNotEmpty) {
      _clients
        ..clear()
        ..addAll(clientsFromJson(rawClients));
    }

    final String? rawSales = prefs.getString(_salesKey);
    if (rawSales != null && rawSales.isNotEmpty) {
      try {
        _sales
          ..clear()
          ..addAll(salesFromJson(rawSales));
      } catch (_) {
        _sales.clear();
      }
    }

    final String? rawProducts = prefs.getString(_productsKey);
    if (rawProducts != null && rawProducts.isNotEmpty) {
      try {
        _products
          ..clear()
          ..addAll(productsFromJson(rawProducts));
      } catch (_) {
        _products.clear();
      }
    }
    final String? rawExpenses = prefs.getString(_expensesKey);
    if (rawExpenses != null && rawExpenses.isNotEmpty) {
      try {
        _expenses
          ..clear()
          ..addAll(expensesFromJson(rawExpenses));
      } catch (_) {
        _expenses.clear();
      }
    }
    final String? rawSuppliers = prefs.getString(_suppliersKey);
    if (rawSuppliers != null && rawSuppliers.isNotEmpty) {
      try {
        _suppliers
          ..clear()
          ..addAll(suppliersFromJson(rawSuppliers));
      } catch (_) {
        _suppliers.clear();
      }
    }
    final String? rawPreOrders = prefs.getString(_preOrdersKey);
    if (rawPreOrders != null && rawPreOrders.isNotEmpty) {
      try {
        _preOrders
          ..clear()
          ..addAll(preOrdersFromJson(rawPreOrders));
      } catch (_) {
        _preOrders.clear();
      }
    }
    _themeMode = prefs.getString(_themeModeKey) ?? 'system';
    _fontScale = prefs.getDouble(_fontScaleKey) ?? 1.0;
    try {
      final String? rawAuto = prefs.getString(_autoBackupAtKey);
      _lastAutoBackupAt = rawAuto == null ? null : DateTime.tryParse(rawAuto);
      final String? rawExternal = prefs.getString(_externalBackupAtKey);
      _lastExternalBackupAt = rawExternal == null
          ? null
          : DateTime.tryParse(rawExternal);
    } catch (_) {
      _lastAutoBackupAt = null;
      _lastExternalBackupAt = null;
    }
    final String? rawShop = prefs.getString(_shopKey);
    if (rawShop != null && rawShop.isNotEmpty) {
      try {
        _shopSettings = ShopSettings.fromJson(
          jsonDecode(rawShop) as Map<String, dynamic>,
        );
      } catch (_) {}
    }
    final String? rawZatca = prefs.getString(_zatcaMirrorKey);
    if (rawZatca != null && rawZatca.isNotEmpty) {
      try {
        _zatcaConfig = ZatcaConfigInfo.fromJson(
          jsonDecode(rawZatca) as Map<String, dynamic>,
        );
      } catch (_) {}
    }
    // Native side is the authority for the link (secrets live there).
    final ZatcaConfigInfo? nativeConfig = await ZatcaChannel.instance
        .getConfig();
    if (nativeConfig != null) {
      _zatcaConfig = nativeConfig;
      await _saveZatcaMirror();
    }

    _ready = true;
    await _refreshSmartReminders();
    notifyListeners();
    // Flush anything pending from before (offline sales) without blocking UI.
    if (zatcaActive && zatcaPendingCount > 0) {
      unawaitedSendPending();
    }
    // Daily local auto-backup, never blocking the UI or breaking startup.
    unawaited(maybeRunAutoBackup().catchError((_) => null));
  }

  void unawaitedSendPending() {
    sendPendingToZatca().catchError((_) => null);
  }

  String _hashPassword(String password) {
    return sha256.convert(utf8.encode(password)).toString();
  }

  String _normalizeDigits(String value) {
    const Map<String, String> arabicIndicDigits = <String, String>{
      '٠': '0',
      '١': '1',
      '٢': '2',
      '٣': '3',
      '٤': '4',
      '٥': '5',
      '٦': '6',
      '٧': '7',
      '٨': '8',
      '٩': '9',
      '۰': '0',
      '۱': '1',
      '۲': '2',
      '۳': '3',
      '۴': '4',
      '۵': '5',
      '۶': '6',
      '۷': '7',
      '۸': '8',
      '۹': '9',
    };
    return value
        .split('')
        .map((String ch) => arabicIndicDigits[ch] ?? ch)
        .join();
  }

  bool _ensureDefaultAdminUser() {
    final String adminHash = _hashPassword(kDefaultAdminPassword);
    final int adminIndex = _users.indexWhere(
      (User u) =>
          u.username.trim().toLowerCase() ==
          kDefaultAdminUsername.toLowerCase(),
    );

    if (adminIndex >= 0) {
      final User existing = _users[adminIndex];
      if (existing.passwordHash == adminHash) {
        return false;
      }
      _users[adminIndex] = existing.copyWith(passwordHash: adminHash);
      return true;
    }

    _users.add(
      User(
        id: 'default-admin-${DateTime.now().millisecondsSinceEpoch}',
        name: 'Administrator',
        username: kDefaultAdminUsername,
        passwordHash: adminHash,
        createdAt: DateTime.now(),
      ),
    );

    return true;
  }

  // Legacy hash used in older app versions.
  String _legacyHashPassword(String password) {
    return password.hashCode.toString();
  }

  Future<void> _saveUsers() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _usersKey,
      jsonEncode(_users.map((User u) => u.toJson()).toList()),
    );
  }

  Future<bool> register(
    String name,
    String username,
    String email,
    String password,
  ) async {
    final String normalizedUsername = username.trim().toLowerCase();
    final String normalizedEmail = email.trim().toLowerCase();

    final bool exists = _users.any(
      (User u) =>
          u.username.trim().toLowerCase() == normalizedUsername ||
          ((u.email ?? '').trim().toLowerCase() == normalizedEmail),
    );
    if (exists) {
      return false;
    }

    final User newUser = User(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name,
      username: username,
      email: email,
      passwordHash: _hashPassword(password),
      createdAt: DateTime.now(),
    );

    _users.add(newUser);
    _currentUser = newUser;

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _usersKey,
      jsonEncode(_users.map((User u) => u.toJson()).toList()),
    );
    await prefs.setString(_currentUserKey, newUser.id);
    await prefs.setBool(_isLoggedInKey, true);

    notifyListeners();
    return true;
  }

  Future<bool> login(String username, String password) async {
    final String normalizedIdentity = _normalizeDigits(
      username.trim().toLowerCase(),
    );
    final String normalizedPassword = _normalizeDigits(password.trim());

    // Keep default admin credentials synchronized with local storage.
    if (normalizedIdentity == kDefaultAdminUsername &&
        _ensureDefaultAdminUser()) {
      await _saveUsers();
    }

    final Set<String> acceptedHashes = <String>{
      _hashPassword(password),
      _legacyHashPassword(password),
      _hashPassword(normalizedPassword),
      _legacyHashPassword(normalizedPassword),
    };

    final int index = _users.indexWhere((User u) {
      final String userName = u.username.trim().toLowerCase();
      final String userEmail = (u.email ?? '').trim().toLowerCase();
      final bool identityMatch =
          _normalizeDigits(userName) == normalizedIdentity ||
          _normalizeDigits(userEmail) == normalizedIdentity;
      final bool hashMatch = acceptedHashes.contains(u.passwordHash);
      return identityMatch && hashMatch;
    });

    if (index < 0) {
      return false;
    }

    User user = _users[index];

    // Upgrade legacy hash to deterministic SHA-256 on successful login.
    final String canonicalHash = _hashPassword(normalizedPassword);
    if (user.passwordHash != canonicalHash) {
      user = user.copyWith(passwordHash: canonicalHash);
      _users[index] = user;
      await _saveUsers();
    }

    _currentUser = user;

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_currentUserKey, user.id);
    await prefs.setBool(_isLoggedInKey, true);

    notifyListeners();
    return true;
  }

  Future<void> logout() async {
    _currentUser = null;

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_currentUserKey);
    await prefs.setBool(_isLoggedInKey, false);

    notifyListeners();
  }

  Future<bool> updateUser({
    String? name,
    String? username,
    String? email,
    String? profileImagePath,
  }) async {
    if (_currentUser == null) return false;

    final int index = _users.indexWhere((User u) => u.id == _currentUser!.id);
    if (index < 0) return false;

    final String nextUsername = (username ?? _currentUser!.username).trim();
    final String nextEmail = (email ?? _currentUser!.email ?? '').trim();

    final bool duplicateUsername = _users.any(
      (User u) =>
          u.id != _currentUser!.id &&
          u.username.trim().toLowerCase() == nextUsername.toLowerCase(),
    );
    final bool duplicateEmail =
        nextEmail.isNotEmpty &&
        _users.any(
          (User u) =>
              u.id != _currentUser!.id &&
              (u.email ?? '').trim().toLowerCase() == nextEmail.toLowerCase(),
        );

    if (duplicateUsername || duplicateEmail) {
      return false;
    }

    _currentUser = _currentUser!.copyWith(
      name: name ?? _currentUser!.name,
      username: nextUsername,
      email: nextEmail,
      profileImagePath: profileImagePath ?? _currentUser!.profileImagePath,
    );

    _users[index] = _currentUser!;

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _usersKey,
      jsonEncode(_users.map((User u) => u.toJson()).toList()),
    );

    notifyListeners();
    return true;
  }

  Future<void> _save() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_clientsKey, clientsToJson(_clients));
  }

  Future<void> setNotificationSettings({
    required bool enabled,
    required bool summaryEnabled,
    required int reminderHour,
    required int dueSoonWindowDays,
    required bool monthlyCampaignAlertEnabled,
    required int monthlyCampaignLeadDays,
    required bool overdueMonthAlertEnabled,
  }) async {
    _notificationsEnabled = enabled;
    _summaryNotificationsEnabled = summaryEnabled;
    _reminderHour = reminderHour.clamp(0, 23);
    _dueSoonWindowDays = dueSoonWindowDays.clamp(1, 30);
    _monthlyCampaignAlertEnabled = monthlyCampaignAlertEnabled;
    _monthlyCampaignLeadDays = monthlyCampaignLeadDays.clamp(1, 7);
    _overdueMonthAlertEnabled = overdueMonthAlertEnabled;

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_notificationsEnabledKey, _notificationsEnabled);
    await prefs.setBool(
      _summaryNotificationsEnabledKey,
      _summaryNotificationsEnabled,
    );
    await prefs.setInt(_reminderHourKey, _reminderHour);
    await prefs.setInt(_dueSoonWindowDaysKey, _dueSoonWindowDays);
    await prefs.setBool(
      _monthlyCampaignAlertEnabledKey,
      _monthlyCampaignAlertEnabled,
    );
    await prefs.setInt(_monthlyCampaignLeadDaysKey, _monthlyCampaignLeadDays);
    await prefs.setBool(
      _overdueMonthAlertEnabledKey,
      _overdueMonthAlertEnabled,
    );

    await _refreshSmartReminders();
    notifyListeners();
  }

  Future<void> setReminderMessageTemplate(String template) async {
    final String trimmed = template.trim();
    _reminderMessageTemplate = trimmed.isEmpty
        ? kDefaultReminderMessageTemplate
        : trimmed;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _reminderMessageTemplateKey,
      _reminderMessageTemplate,
    );
    notifyListeners();
  }

  Future<void> _refreshSmartReminders() async {
    await NotificationService.instance.syncSmartReminders(
      clients: _clients,
      notificationsEnabled: _notificationsEnabled,
      summaryEnabled: _summaryNotificationsEnabled,
      reminderHour: _reminderHour,
      dueSoonWindowDays: _dueSoonWindowDays,
      monthlyCampaignAlertEnabled: _monthlyCampaignAlertEnabled,
      monthlyCampaignLeadDays: _monthlyCampaignLeadDays,
      overdueMonthAlertEnabled: _overdueMonthAlertEnabled,
    );
  }

  Future<void> setAppLock({
    required bool enabled,
    String? pin,
    String? mode,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    _lockEnabled = enabled;
    _pin = pin ?? _pin;
    _lockMode = mode ?? _lockMode;
    await prefs.setBool(_lockEnabledKey, _lockEnabled);
    await prefs.setString(_lockModeKey, _lockMode);
    if (_pin != null && _pin!.isNotEmpty) {
      await prefs.setString(_lockPinKey, _pin!);
    }
    notifyListeners();
  }

  Future<void> upsertClient(Client client) async {
    final int index = _clients.indexWhere(
      (Client item) => item.id == client.id,
    );
    if (index >= 0) {
      _clients[index] = client;
    } else {
      _clients.add(client);
    }
    _invalidateComputedCaches();
    await _save();
    await _refreshSmartReminders();
    notifyListeners();
  }

  Future<void> deleteClient(String clientId) async {
    _clients.removeWhere((Client client) => client.id == clientId);
    _invalidateComputedCaches();
    await _save();
    await _refreshSmartReminders();
    notifyListeners();
  }

  Future<void> addDebt(String clientId, DebtEntry debt) async {
    final int index = _clients.indexWhere(
      (Client client) => client.id == clientId,
    );
    if (index < 0) {
      return;
    }
    final Client client = _clients[index];
    final List<DebtEntry> debts = List<DebtEntry>.from(client.debts)..add(debt);
    _clients[index] = client.copyWith(debts: debts);
    _invalidateComputedCaches();
    await _save();
    await _refreshSmartReminders();
    notifyListeners();
  }

  Future<void> toggleDebtPaid({
    required String clientId,
    required String debtId,
    required bool isPaid,
  }) async {
    final int index = _clients.indexWhere(
      (Client client) => client.id == clientId,
    );
    if (index < 0) {
      return;
    }
    final Client client = _clients[index];
    final List<DebtEntry> debts = client.debts
        .map(
          (DebtEntry debt) =>
              debt.id == debtId ? debt.copyWith(isPaid: isPaid) : debt,
        )
        .toList();
    _clients[index] = client.copyWith(debts: debts);
    _invalidateComputedCaches();
    await _save();
    await _refreshSmartReminders();
    notifyListeners();
  }

  Future<void> deleteDebt({
    required String clientId,
    required String debtId,
  }) async {
    final int index = _clients.indexWhere(
      (Client client) => client.id == clientId,
    );
    if (index < 0) {
      return;
    }
    final Client client = _clients[index];
    final List<DebtEntry> debts = client.debts
        .where((DebtEntry debt) => debt.id != debtId)
        .toList();
    _clients[index] = client.copyWith(debts: debts);
    _invalidateComputedCaches();
    await _save();
    await _refreshSmartReminders();
    notifyListeners();
  }

  Future<void> _saveSales() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_salesKey, salesToJson(_sales));
  }

  Future<void> _saveProducts() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_productsKey, productsToJson(_products));
  }

  Future<void> _saveShop() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_shopKey, jsonEncode(_shopSettings.toJson()));
  }

  Future<void> _saveZatcaMirror() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    if (_zatcaConfig == null) {
      await prefs.remove(_zatcaMirrorKey);
    } else {
      await prefs.setString(
        _zatcaMirrorKey,
        jsonEncode(_zatcaConfig!.toJson()),
      );
    }
  }

  // ===== Shop settings =====

  Future<void> saveShopSettings(ShopSettings settings) async {
    _shopSettings = settings;
    await _saveShop();
    notifyListeners();
  }

  // ===== Products =====

  Future<Product> upsertProduct(Product product) async {
    Product saved = product;
    if (saved.id.isEmpty) {
      saved = Product(
        id: 'product-${DateTime.now().microsecondsSinceEpoch}',
        name: saved.name,
        price: saved.price,
        cost: saved.cost,
        unit: saved.unit,
        stock: saved.stock,
        lowThreshold: saved.lowThreshold,
        barcode: saved.barcode,
        category: saved.category,
        imageBase64: saved.imageBase64,
        active: saved.active,
        favorite: saved.favorite,
      );
    }
    final int index = _products.indexWhere((Product p) => p.id == saved.id);
    if (index >= 0) {
      _products[index] = saved;
    } else {
      _products.add(saved);
    }
    await _saveProducts();
    notifyListeners();
    return saved;
  }

  Future<void> toggleProductFavorite(String productId) async {
    final int i = _products.indexWhere((Product p) => p.id == productId);
    if (i < 0) return;
    _products[i] = _products[i].copyWith(favorite: !_products[i].favorite);
    await _saveProducts();
    notifyListeners();
  }

  Future<void> deleteProduct(String productId) async {
    _products.removeWhere((Product p) => p.id == productId);
    await _saveProducts();
    notifyListeners();
  }

  /// Adjust stock by [delta] per product id (sale: negative, delete: +).
  void _applyStockDeltas(Map<String, double> deltas) {
    if (deltas.isEmpty) return;
    for (int i = 0; i < _products.length; i++) {
      final double? d = deltas[_products[i].id];
      if (d != null && d != 0) {
        _products[i] = _products[i].copyWith(stock: _products[i].stock + d);
      }
    }
  }

  Map<String, double> _stockDeltasFor(
    List<SaleItem> oldItems,
    List<SaleItem> newItems,
  ) {
    final Map<String, double> deltas = <String, double>{};
    for (final SaleItem i in oldItems) {
      if (i.productId != null) {
        deltas[i.productId!] = (deltas[i.productId!] ?? 0) + i.quantity;
      }
    }
    for (final SaleItem i in newItems) {
      if (i.productId != null) {
        deltas[i.productId!] = (deltas[i.productId!] ?? 0) - i.quantity;
      }
    }
    deltas.removeWhere((String k, double v) => v == 0);
    return deltas;
  }

  // ===== Sales totals =====

  int get nextSaleNumber =>
      _sales.fold<int>(
        0,
        (int m, SaleInvoice s) => s.number > m ? s.number : m,
      ) +
      1;

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  double salesTotalForDay(DateTime day) => _sales
      .where((SaleInvoice s) => _isSameDay(s.createdAt, day))
      .fold<double>(0, (double sum, SaleInvoice s) => sum + s.total);

  int salesCountForDay(DateTime day) =>
      _sales.where((SaleInvoice s) => _isSameDay(s.createdAt, day)).length;

  double salesTotalForMonth(DateTime month) => _sales
      .where(
        (SaleInvoice s) =>
            s.createdAt.year == month.year && s.createdAt.month == month.month,
      )
      .fold<double>(0, (double sum, SaleInvoice s) => sum + s.total);

  double salesTotalByMethod(PaymentMethod method, {bool todayOnly = false}) {
    final DateTime now = DateTime.now();
    double part(SaleInvoice s) {
      switch (method) {
        case PaymentMethod.cash:
          return s.cashAmount;
        case PaymentMethod.card:
          return s.cardAmount;
        case PaymentMethod.credit:
          return s.debtAmount;
        case PaymentMethod.mixed:
          return s.cashAmount + s.cardAmount;
      }
    }

    return _sales
        .where((SaleInvoice s) => !todayOnly || _isSameDay(s.createdAt, now))
        .fold<double>(0, (double sum, SaleInvoice s) => sum + part(s));
  }

  SaleInvoice? saleById(String id) {
    for (final SaleInvoice s in _sales) {
      if (s.id == id) return s;
    }
    return null;
  }

  // ===== Suppliers / Expenses / Profit / Closing / Alerts (v2.8.0) =====

  Future<void> _saveExpenses() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_expensesKey, expensesToJson(_expenses));
  }

  Future<void> _saveSuppliers() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_suppliersKey, suppliersToJson(_suppliers));
  }

  Future<void> upsertExpense(ExpenseEntry expense) async {
    final int index = _expenses.indexWhere(
      (ExpenseEntry e) => e.id == expense.id,
    );
    if (index >= 0) {
      _expenses[index] = expense;
    } else {
      _expenses.add(expense);
    }
    await _saveExpenses();
    notifyListeners();
  }

  Future<void> deleteExpense(String id) async {
    _expenses.removeWhere((ExpenseEntry e) => e.id == id);
    await _saveExpenses();
    notifyListeners();
  }

  Future<void> upsertSupplier(Supplier supplier) async {
    final int index = _suppliers.indexWhere(
      (Supplier s) => s.id == supplier.id,
    );
    if (index >= 0) {
      _suppliers[index] = supplier;
    } else {
      _suppliers.add(supplier);
    }
    await _saveSuppliers();
    notifyListeners();
  }

  /// Deleting a supplier keeps its expenses (supplierName stays on them).
  Future<void> deleteSupplier(String id) async {
    _suppliers.removeWhere((Supplier s) => s.id == id);
    await _saveSuppliers();
    notifyListeners();
  }

  double salesOn(DateTime day) => salesTotalForDay(day);

  double expensesOn(DateTime day, {ExpenseType? type}) => _expenses
      .where(
        (ExpenseEntry e) =>
            _isSameDay(e.date, day) && (type == null || e.type == type),
      )
      .fold<double>(0, (double sum, ExpenseEntry e) => sum + e.amount);

  /// Sales of the day minus all its purchases + expenses.
  double profitOn(DateTime day) => salesOn(day) - expensesOn(day);

  double get todaySalesTotal => salesOn(DateTime.now());
  double get todayExpensesTotal => expensesOn(DateTime.now());
  double get todayProfit => profitOn(DateTime.now());

  DailyClosing dailyClosing(DateTime day) {
    final List<SaleInvoice> daySales = _sales
        .where((SaleInvoice s) => _isSameDay(s.createdAt, day))
        .toList();
    double sumSales(double Function(SaleInvoice) pick) =>
        daySales.fold<double>(0, (double sum, SaleInvoice s) => sum + pick(s));
    final double salesTotal = sumSales((SaleInvoice s) => s.total);
    final double cashTotal = sumSales((SaleInvoice s) => s.cashAmount);
    final double cardTotal = sumSales((SaleInvoice s) => s.cardAmount);
    final double creditTotal = sumSales((SaleInvoice s) => s.debtAmount);
    final double purchasesTotal = expensesOn(day, type: ExpenseType.purchase);
    final double expensesTotal = expensesOn(day, type: ExpenseType.expense);
    final double cashExpenses = _expenses
        .where(
          (ExpenseEntry e) =>
              _isSameDay(e.date, day) && e.paymentMethod == 'cash',
        )
        .fold<double>(0, (double sum, ExpenseEntry e) => sum + e.amount);
    return DailyClosing(
      date: DateTime(day.year, day.month, day.day),
      salesTotal: salesTotal,
      cashTotal: cashTotal,
      cardTotal: cardTotal,
      creditTotal: creditTotal,
      debtsTotal: creditTotal,
      expensesTotal: expensesTotal,
      purchasesTotal: purchasesTotal,
      netProfit: salesTotal - purchasesTotal - expensesTotal,
      expectedCash: cashTotal - cashExpenses,
      invoicesCount: daySales.length,
    );
  }

  /// In-app alerts; only kinds with count > 0 are returned.
  List<AppAlert> get appAlerts {
    final List<AppAlert> alerts = <AppAlert>[];
    final DateTime now = DateTime.now();
    final int overdueClients = _clients
        .where(
          (Client c) => c.debts.any(
            (DebtEntry d) => !d.isPaid && d.dueDate.isBefore(now),
          ),
        )
        .length;
    if (overdueClients > 0) {
      alerts.add(
        AppAlert(
          kind: 'overdue',
          title: 'عملاء متأخرون عن السداد',
          message: 'يوجد $overdueClients عميل تجاوزت ديونهم تاريخ الاستحقاق',
          count: overdueClients,
        ),
      );
    }
    final int lowStock = lowStockProducts.length;
    if (lowStock > 0) {
      alerts.add(
        AppAlert(
          kind: 'low_stock',
          title: 'منتجات قربت تنفد',
          message: 'يوجد $lowStock منتج وصل مخزونه لحد التنبيه أو أقل',
          count: lowStock,
        ),
      );
    }
    final int zatcaCount = _sales
        .where(
          (SaleInvoice s) =>
              s.zatcaStatus == ZatcaStatus.pending ||
              s.zatcaStatus == ZatcaStatus.rejected ||
              s.zatcaStatus == ZatcaStatus.signError,
        )
        .length;
    if (zatcaCount > 0) {
      alerts.add(
        AppAlert(
          kind: 'zatca',
          title: 'فواتير تحتاج متابعة مع الهيئة',
          message:
              'يوجد $zatcaCount فاتورة لم تُرسل للهيئة أو رُفضت أو تعذر توقيعها',
          count: zatcaCount,
        ),
      );
    }
    final int todayOrders = todayPreOrders.length;
    if (todayOrders > 0) {
      alerts.add(
        AppAlert(
          kind: 'pre_orders',
          title: 'طلبات مسبقة لليوم',
          message: 'يوجد $todayOrders طلب مسبق استلامه اليوم',
          count: todayOrders,
        ),
      );
    }
    if (needsExternalBackupReminder) {
      alerts.add(
        const AppAlert(
          kind: 'backup',
          title: 'تذكير بالنسخ الاحتياطي',
          message:
              'مر أكثر من 7 أيام على آخر نسخة احتياطية خارجية، خذ نسخة واحفظها خارج الجهاز',
          count: 1,
        ),
      );
    }
    return alerts;
  }

  /// Writes a local auto-backup at most once per 24h (unless [force]),
  /// keeping the newest 7 files. Returns null when skipped or on any
  /// failure (never throws, so startup/tests stay safe).
  Future<File?> maybeRunAutoBackup({bool force = false}) async {
    try {
      final DateTime now = DateTime.now();
      final DateTime? last = _lastAutoBackupAt;
      if (!force &&
          last != null &&
          now.difference(last) < const Duration(hours: 24)) {
        return null;
      }
      final Directory docs = await getApplicationDocumentsDirectory();
      final Directory dir = Directory('${docs.path}/auto_backups');
      await dir.create(recursive: true);
      String two(int v) => v.toString().padLeft(2, '0');
      final String stamp =
          '${now.year}${two(now.month)}${two(now.day)}_'
          '${two(now.hour)}${two(now.minute)}${two(now.second)}';
      final File file = File('${dir.path}/backup_$stamp.json');
      await file.writeAsString(exportJsonString());
      // Keep the newest 7 backups, delete older ones.
      final List<File> backups =
          dir
              .listSync()
              .whereType<File>()
              .where(
                (File f) =>
                    f.path.split('/').last.startsWith('backup_') &&
                    f.path.endsWith('.json'),
              )
              .toList()
            ..sort((File a, File b) => b.path.compareTo(a.path));
      for (final File old in backups.skip(7)) {
        try {
          await old.delete();
        } catch (_) {}
      }
      _lastAutoBackupAt = now;
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setString(_autoBackupAtKey, now.toIso8601String());
      notifyListeners();
      return file;
    } catch (_) {
      return null;
    }
  }

  /// Records that the user just took an external (shared/file) backup.
  Future<void> markExternalBackup() async {
    final DateTime now = DateTime.now();
    _lastExternalBackupAt = now;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_externalBackupAtKey, now.toIso8601String());
    notifyListeners();
  }

  // ===== Pre-orders / الطلبات المسبقة (v2.9.0) =====

  Future<void> _savePreOrders() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_preOrdersKey, preOrdersToJson(_preOrders));
  }

  int get nextPreOrderNumber =>
      _preOrders.fold<int>(
        0,
        (int m, PreOrder o) => o.number > m ? o.number : m,
      ) +
      1;

  /// Active pre-orders whose pickup is today.
  List<PreOrder> get todayPreOrders {
    final DateTime now = DateTime.now();
    return preOrders
        .where((PreOrder o) => o.isActive && _isSameDay(o.pickupAt, now))
        .toList();
  }

  Future<PreOrder> upsertPreOrder(PreOrder order) async {
    PreOrder saved = order;
    final int index = _preOrders.indexWhere((PreOrder o) => o.id == order.id);
    if (index >= 0) {
      if (saved.number == 0) {
        saved = saved.copyWith(number: _preOrders[index].number);
      }
      _preOrders[index] = saved;
    } else {
      if (saved.number == 0) {
        saved = saved.copyWith(number: nextPreOrderNumber);
      }
      _preOrders.add(saved);
    }
    await _savePreOrders();
    notifyListeners();
    return saved;
  }

  Future<void> deletePreOrder(String id) async {
    _preOrders.removeWhere((PreOrder o) => o.id == id);
    await _savePreOrders();
    notifyListeners();
  }

  Future<void> setPreOrderStatus(String id, PreOrderStatus status) async {
    final int index = _preOrders.indexWhere((PreOrder o) => o.id == id);
    if (index < 0) return;
    _preOrders[index] = _preOrders[index].copyWith(status: status);
    await _savePreOrders();
    notifyListeners();
  }

  /// Converts a READY pre-order into a sale/invoice: full total on the
  /// invoice, the deposit counts as prepaid (عربون) and [paymentMethod]
  /// covers only the remaining amount. Marks the order delivered.
  /// Throws StateError with an Arabic reason when not convertible.
  Future<SaleInvoice> convertPreOrderToSale(
    String id, {
    required PaymentMethod paymentMethod,
  }) async {
    final int index = _preOrders.indexWhere((PreOrder o) => o.id == id);
    if (index < 0) throw StateError('الطلب المسبق غير موجود');
    final PreOrder order = _preOrders[index];
    if (order.convertedSaleId != null) {
      throw StateError('هذا الطلب حُوّل إلى فاتورة من قبل');
    }
    if (order.status != PreOrderStatus.ready) {
      throw StateError('حوّل الطلب إلى «جاهز» أولًا ثم حوّله إلى بيع');
    }
    if (order.total <= 0) {
      throw StateError('سعّر أصناف الطلب أولًا (الإجمالي صفر)');
    }
    Client? linked;
    if (order.clientId != null) {
      for (final Client c in _clients) {
        if (c.id == order.clientId) linked = c;
      }
    }
    final SaleInvoice invoice = await addSale(
      items: order.items
          .map(
            (PreOrderItem i) => SaleItem(
              name: i.name,
              quantity: i.quantity,
              price: i.price,
              productId: i.productId,
              unit: i.unit,
            ),
          )
          .toList(),
      discount: 0,
      paymentMethod: paymentMethod,
      client: linked,
      newClientName: linked == null ? order.clientName : null,
      newClientPhone: linked == null ? order.clientPhone : null,
      prepaidAmount: order.deposit,
    );
    final int i2 = _preOrders.indexWhere((PreOrder o) => o.id == id);
    if (i2 >= 0) {
      _preOrders[i2] = _preOrders[i2].copyWith(
        status: PreOrderStatus.delivered,
        convertedSaleId: invoice.id,
      );
      await _savePreOrders();
    }
    notifyListeners();
    return invoice;
  }

  // ===== UI preferences: theme + font scale (v2.9.0) =====

  Future<void> setThemeModeSetting(String mode) async {
    _themeMode = mode;
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, mode);
    notifyListeners();
  }

  Future<void> setFontScaleSetting(double scale) async {
    _fontScale = scale.clamp(0.85, 1.35).toDouble();
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setDouble(_fontScaleKey, _fontScale);
    notifyListeners();
  }

  // ===== ZATCA link =====

  Future<void> refreshZatcaConfig() async {
    final ZatcaConfigInfo? native = await ZatcaChannel.instance.getConfig();
    if (native != null) {
      _zatcaConfig = native;
      await _saveZatcaMirror();
      notifyListeners();
    }
  }

  Future<ZatcaConfigInfo> onboardZatca({
    required Map<String, dynamic> form,
    required String otp,
  }) async {
    final ZatcaConfigInfo config = await ZatcaChannel.instance.onboard(
      form: form,
      otp: otp,
    );
    _zatcaConfig = config;
    await _saveZatcaMirror();
    // Keep the invoice header VAT in sync with the linked VAT.
    if (_shopSettings.vatNumber.isEmpty && config.vatNumber.isNotEmpty) {
      _shopSettings = _shopSettings.copyWith(vatNumber: config.vatNumber);
      await _saveShop();
    }
    notifyListeners();
    if (zatcaPendingCount > 0) unawaitedSendPending();
    return config;
  }

  Future<void> setZatcaEnabled(bool enabled) async {
    final ZatcaConfigInfo? config = await ZatcaChannel.instance.setEnabled(
      enabled,
    );
    if (config != null) {
      _zatcaConfig = config;
      await _saveZatcaMirror();
      notifyListeners();
      if (enabled && zatcaPendingCount > 0) unawaitedSendPending();
    }
  }

  /// Send pending invoices oldest-first; applies per-invoice results.
  /// Returns the Arabic summary message (null when nothing to do/busy).
  Future<String?> sendPendingToZatca() async {
    if (_sendingZatca) return 'الإرسال جارٍ بالفعل';
    final List<SaleInvoice> pending = _sales
        .where((SaleInvoice s) => s.zatcaStatus == ZatcaStatus.pending)
        .toList();
    if (pending.isEmpty) return 'لا فواتير بانتظار الإرسال للهيئة';
    if (!zatcaActive) return 'الربط مع الهيئة غير مفعّل';
    _sendingZatca = true;
    try {
      final ZatcaSendSummary summary = await ZatcaChannel.instance
          .reportPending(pending);
      for (final ZatcaInvoiceUpdate u in summary.updates) {
        final int index = _sales.indexWhere((SaleInvoice s) => s.id == u.id);
        if (index < 0) continue;
        final SaleInvoice inv = _sales[index];
        _sales[index] = inv.copyWith(
          zatcaStatus: u.status,
          zatcaError: u.error,
          zatcaAttempts: inv.zatcaAttempts + 1,
          zatcaLastAttemptAt: u.attemptAt > 0
              ? DateTime.fromMillisecondsSinceEpoch(u.attemptAt)
              : inv.zatcaLastAttemptAt,
          zatcaSentAt: u.sentAt > 0
              ? DateTime.fromMillisecondsSinceEpoch(u.sentAt)
              : inv.zatcaSentAt,
        );
      }
      await _saveSales();
      notifyListeners();
      return summary.message;
    } on PlatformException catch (e) {
      return e.message ?? 'تعذر الإرسال للهيئة';
    } finally {
      _sendingZatca = false;
    }
  }

  // ===== Sale create / edit / delete =====

  Client? _ensureClient(Client? client, String? newName, String? newPhone) {
    if (client != null) return client;
    if (newName == null || newName.trim().isEmpty) return null;
    final DateTime now = DateTime.now();
    final Client created = Client(
      id: 'client-${now.microsecondsSinceEpoch}',
      ledgerNumber: '',
      pageNumber: '',
      name: newName.trim(),
      phone: (newPhone ?? '').trim(),
      debtStartDate: now,
      salaryType: SalaryType.noSalary,
      deliveryDate: now,
    );
    _clients.add(created);
    return created;
  }

  /// Reverse the client-debt effect of [invoice] (delete/edit).
  void _removeSaleDebt(SaleInvoice invoice) {
    if (invoice.clientId == null) return;
    final int index = _clients.indexWhere(
      (Client c) => c.id == invoice.clientId,
    );
    if (index < 0) return;
    final Client c = _clients[index];
    _clients[index] = c.copyWith(
      debts: c.debts
          .where((DebtEntry d) => d.id != invoice.debtEntryId)
          .toList(),
    );
  }

  /// Apply the client-debt effect of [invoice] (آجل portion).
  void _applySaleDebt(SaleInvoice invoice) {
    if (invoice.debtAmount <= 0 || invoice.clientId == null) return;
    final int index = _clients.indexWhere(
      (Client c) => c.id == invoice.clientId,
    );
    if (index < 0) return;
    final Client c = _clients[index];
    final List<DebtEntry> debts = List<DebtEntry>.from(c.debts)
      ..removeWhere((DebtEntry d) => d.id == invoice.debtEntryId)
      ..add(
        DebtEntry(
          id: invoice.debtEntryId,
          description: 'فاتورة مبيعات آجلة رقم ${invoice.number}',
          amount: invoice.debtAmount,
          createdAt: invoice.createdAt,
          dueDate: saudiSalaryDueDateFrom(
            from: invoice.createdAt,
            salaryType: c.salaryType,
            salaryDay: c.salaryDay,
          ),
        ),
      );
    _clients[index] = c.copyWith(debts: debts);
  }

  /// Payment split for a sale. Mixed = cash part + card part (sum = total);
  /// credit = full total as debt; cash/card = full total.
  ({double cash, double card, double debt}) _paymentSplit(
    PaymentMethod method,
    double total,
    double? cashPart,
    double? cardPart,
  ) {
    switch (method) {
      case PaymentMethod.cash:
        return (cash: total, card: 0, debt: 0);
      case PaymentMethod.card:
        return (cash: 0, card: total, debt: 0);
      case PaymentMethod.credit:
        return (cash: 0, card: 0, debt: total);
      case PaymentMethod.mixed:
        double cash = cashPart ?? 0;
        double card = cardPart ?? (total - cash);
        if (cash < 0) cash = 0;
        if (cash > total) cash = total;
        card = total - cash;
        if (card < 0) card = 0;
        return (
          cash: minorToMoney(moneyToMinor(cash)),
          card: minorToMoney(moneyToMinor(card)),
          debt: 0,
        );
    }
  }

  /// Adds a sale: stock decreases, آجل links to the client's debt, and when
  /// the ZATCA link is active the invoice is signed (Phase-2 QR) and sent
  /// automatically (stays PENDING when offline, never blocks selling).
  Future<SaleInvoice> addSale({
    required List<SaleItem> items,
    required double discount,
    required PaymentMethod paymentMethod,
    Client? client,
    String? newClientName,
    String? newClientPhone,
    double? cashPart,
    double? cardPart,
    double prepaidAmount = 0,
  }) async {
    final Client? linked = _ensureClient(client, newClientName, newClientPhone);
    final DateTime now = DateTime.now();
    SaleInvoice invoice = SaleInvoice(
      id: 'sale-${now.microsecondsSinceEpoch}',
      number: nextSaleNumber,
      createdAt: now,
      items: items,
      discount: discount,
      paymentMethod: paymentMethod,
      clientId: linked?.id,
      clientName: linked?.name ?? 'عميل نقدي',
    );
    final double prepaid = prepaidAmount.clamp(0, invoice.total).toDouble();
    final ({double cash, double card, double debt}) split = _paymentSplit(
      paymentMethod,
      minorToMoney(moneyToMinor(invoice.total - prepaid)),
      cashPart,
      cardPart,
    );
    invoice = invoice.copyWith(
      cashAmount: split.cash,
      cardAmount: split.card,
      debtAmount: split.debt,
      prepaidAmount: prepaid,
    );
    _sales.insert(0, invoice);
    _applyStockDeltas(_stockDeltasFor(const <SaleItem>[], items));
    _applySaleDebt(invoice);
    _invalidateComputedCaches();
    await _save();
    await _saveSales();
    await _saveProducts();

    if (zatcaActive) {
      try {
        final SaleInvoice signed = await ZatcaChannel.instance.sign(invoice);
        _replaceSale(signed);
        invoice = signed;
        await _saveSales();
        await refreshZatcaConfig();
        unawaitedSendPending();
      } on PlatformException catch (e) {
        invoice = invoice.copyWith(
          zatcaStatus: ZatcaStatus.signError,
          zatcaError: e.message ?? 'تعذر توقيع الفاتورة إلكترونيًا',
        );
        _replaceSale(invoice);
        await _saveSales();
      }
    }
    await _refreshSmartReminders();
    notifyListeners();
    return invoice;
  }

  void _replaceSale(SaleInvoice invoice) {
    final int index = _sales.indexWhere((SaleInvoice s) => s.id == invoice.id);
    if (index >= 0) _sales[index] = invoice;
  }

  /// Edits a sale (ramz rules): accepted/rejected and non-last pending are
  /// locked; a last pending invoice is re-signed in its chain slot.
  /// Throws StateError with an Arabic reason when blocked.
  Future<SaleInvoice> updateSale({
    required String saleId,
    required List<SaleItem> items,
    required double discount,
    required PaymentMethod paymentMethod,
    Client? client,
    String? newClientName,
    String? newClientPhone,
    double? cashPart,
    double? cardPart,
  }) async {
    final SaleInvoice? existing = saleById(saleId);
    if (existing == null) throw StateError('الفاتورة غير موجودة');
    final String? block = saleEditBlockReason(existing, _zatcaConfig, _sales);
    if (block != null) throw StateError(block);

    final Client? linked = _ensureClient(client, newClientName, newClientPhone);
    SaleInvoice updated = existing.copyWith(
      items: items,
      discount: discount,
      paymentMethod: paymentMethod,
      clientId: linked?.id,
      clearClient: linked == null,
      clientName: linked?.name ?? 'عميل نقدي',
    );
    final ({double cash, double card, double debt}) split = _paymentSplit(
      paymentMethod,
      minorToMoney(
        moneyToMinor(updated.total - existing.prepaidAmount).clamp(0, 1 << 62),
      ),
      cashPart,
      cardPart,
    );
    updated = updated.copyWith(
      cashAmount: split.cash,
      cardAmount: split.card,
      debtAmount: split.debt,
    );

    if (existing.zatcaStatus == ZatcaStatus.pending) {
      // Re-sign in the same ICV/PIH/UUID slot before persisting anything.
      updated = await ZatcaChannel.instance.sign(updated, resign: true);
    } else if (zatcaActive && existing.zatcaStatus == ZatcaStatus.signError) {
      try {
        updated = await ZatcaChannel.instance.sign(updated);
      } on PlatformException catch (e) {
        updated = updated.copyWith(
          zatcaStatus: ZatcaStatus.signError,
          zatcaError: e.message ?? 'تعذر توقيع الفاتورة إلكترونيًا',
        );
      }
    }

    _removeSaleDebt(existing);
    _applyStockDeltas(_stockDeltasFor(existing.items, items));
    _replaceSale(updated);
    _applySaleDebt(updated);
    _invalidateComputedCaches();
    await _save();
    await _saveSales();
    await _saveProducts();
    if (updated.zatcaStatus == ZatcaStatus.pending) {
      await refreshZatcaConfig();
      unawaitedSendPending();
    }
    await _refreshSmartReminders();
    notifyListeners();
    return updated;
  }

  /// Deletes a sale (ramz rules) reversing stock + client debt; deleting
  /// the last pending invoice rewinds the ICV/PIH chain.
  /// Throws StateError with an Arabic reason when blocked.
  Future<void> deleteSale(String saleId) async {
    final SaleInvoice? invoice = saleById(saleId);
    if (invoice == null) return;
    final String? block = saleDeleteBlockReason(invoice, _zatcaConfig, _sales);
    if (block != null) throw StateError(block);
    if (invoice.zatcaStatus == ZatcaStatus.pending &&
        _zatcaConfig != null &&
        invoice.zatcaEnv == _zatcaConfig!.chainEnvEffective &&
        invoice.zatcaVatNumber == _zatcaConfig!.chainVatEffective) {
      final bool rewound = await ZatcaChannel.instance.rewindChain(invoice);
      if (!rewound) {
        throw StateError(
          'تعذر إرجاع عدّاد سلسلة فواتير الهيئة فلم تُحذف الفاتورة',
        );
      }
      await refreshZatcaConfig();
    }
    _sales.removeWhere((SaleInvoice s) => s.id == saleId);
    _removeSaleDebt(invoice);
    _applyStockDeltas(_stockDeltasFor(invoice.items, const <SaleItem>[]));
    _invalidateComputedCaches();
    await _save();
    await _saveSales();
    await _saveProducts();
    await _refreshSmartReminders();
    notifyListeners();
  }

  // ===== Backup (v5: + pre-orders; old backups OK) =====

  String exportJsonString() => jsonEncode(<String, dynamic>{
    'version': 5,
    'clients': _clients.map((Client c) => c.toJson()).toList(),
    'sales': _sales.map((SaleInvoice s) => s.toJson()).toList(),
    'products': _products.map((Product p) => p.toJson()).toList(),
    'expenses': _expenses.map((ExpenseEntry e) => e.toJson()).toList(),
    'suppliers': _suppliers.map((Supplier s) => s.toJson()).toList(),
    'preOrders': _preOrders.map((PreOrder o) => o.toJson()).toList(),
    'shopSettings': _shopSettings.toJson(),
    // Non-secret link data + chain counters only; the private key and
    // CSID secrets NEVER enter the backup (re-link with a fresh OTP).
    'zatcaConfig': _zatcaConfig?.toJson(),
  });

  Future<void> importJsonString(String rawJson) async {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is Map<String, dynamic>) {
      final List<Client> imported =
          ((decoded['clients'] as List<dynamic>? ?? <dynamic>[])
                  .cast<Map<String, dynamic>>())
              .map(Client.fromJson)
              .toList();
      final List<Client> normalized = _normalizeImportedClients(imported);
      _clients
        ..clear()
        ..addAll(normalized);
      _sales
        ..clear()
        ..addAll(
          ((decoded['sales'] as List<dynamic>? ?? <dynamic>[])
                  .cast<Map<String, dynamic>>())
              .map(SaleInvoice.fromJson),
        );
      // Older backups have no products/shop/zatca: keep current values
      // only when the keys are absent (never wipe on an old restore
      // unless the backup explicitly carries empty lists).
      if (decoded.containsKey('products')) {
        _products
          ..clear()
          ..addAll(
            ((decoded['products'] as List<dynamic>? ?? <dynamic>[])
                    .cast<Map<String, dynamic>>())
                .map(Product.fromJson),
          );
        await _saveProducts();
      }
      // Older backups have no expenses/suppliers: keep current values
      // when the keys are absent.
      if (decoded.containsKey('expenses')) {
        _expenses
          ..clear()
          ..addAll(
            ((decoded['expenses'] as List<dynamic>? ?? <dynamic>[])
                    .cast<Map<String, dynamic>>())
                .map(ExpenseEntry.fromJson),
          );
        await _saveExpenses();
      }
      if (decoded.containsKey('suppliers')) {
        _suppliers
          ..clear()
          ..addAll(
            ((decoded['suppliers'] as List<dynamic>? ?? <dynamic>[])
                    .cast<Map<String, dynamic>>())
                .map(Supplier.fromJson),
          );
        await _saveSuppliers();
      }
      // Older backups have no pre-orders: keep current values when absent.
      if (decoded.containsKey('preOrders')) {
        _preOrders
          ..clear()
          ..addAll(
            ((decoded['preOrders'] as List<dynamic>? ?? <dynamic>[])
                    .cast<Map<String, dynamic>>())
                .map(PreOrder.fromJson),
          );
        await _savePreOrders();
      }
      if (decoded['shopSettings'] is Map<String, dynamic>) {
        _shopSettings = ShopSettings.fromJson(
          decoded['shopSettings'] as Map<String, dynamic>,
        );
        await _saveShop();
      }
      if (decoded['zatcaConfig'] is Map<String, dynamic>) {
        final ZatcaConfigInfo? restored = await ZatcaChannel.instance
            .restoreConfig(decoded['zatcaConfig'] as Map<String, dynamic>);
        _zatcaConfig =
            restored ??
            ZatcaConfigInfo.fromJson(
              decoded['zatcaConfig'] as Map<String, dynamic>,
            );
        await _saveZatcaMirror();
      }
      _invalidateComputedCaches();
      await _save();
      await _saveSales();
      await _refreshSmartReminders();
      notifyListeners();
      return;
    }
    final List<Client> imported = clientsFromJson(rawJson);
    final List<Client> normalized = _normalizeImportedClients(imported);
    _clients
      ..clear()
      ..addAll(normalized);
    _invalidateComputedCaches();
    await _save();
    await _refreshSmartReminders();
    notifyListeners();
  }

  ReportSnapshot buildReportSnapshot({DateTimeRange? range, int topLimit = 6}) {
    DateTime start = DateTime.fromMillisecondsSinceEpoch(0);
    DateTime end = DateTime.now().add(const Duration(days: 36500));
    if (range != null) {
      start = DateTime(range.start.year, range.start.month, range.start.day);
      end = DateTime(
        range.end.year,
        range.end.month,
        range.end.day,
        23,
        59,
        59,
      );
    }

    final List<Client> scopedClients = _clients
        .map((Client client) {
          final List<DebtEntry> scopedDebts = client.debts
              .where(
                (DebtEntry debt) =>
                    !debt.createdAt.isBefore(start) &&
                    !debt.createdAt.isAfter(end),
              )
              .toList(growable: false);
          if (scopedDebts.isEmpty) {
            return null;
          }
          return client.copyWith(debts: scopedDebts);
        })
        .whereType<Client>()
        .toList(growable: false);

    final double totalDebt = scopedClients.fold<double>(
      0,
      (double sum, Client c) => sum + c.totalDebt,
    );
    final double totalPaid = scopedClients.fold<double>(
      0,
      (double sum, Client c) => sum + c.paidDebt,
    );
    final double totalOutstanding = totalDebt - totalPaid;

    final DateTime now = DateTime.now();
    final DateTime dueSoonEdge = now.add(Duration(days: _dueSoonWindowDays));

    final int overdueCount = scopedClients.fold<int>(
      0,
      (int sum, Client c) =>
          sum +
          c.debts
              .where(
                (DebtEntry debt) => !debt.isPaid && debt.dueDate.isBefore(now),
              )
              .length,
    );
    final int dueSoonCount = scopedClients.fold<int>(
      0,
      (int sum, Client c) =>
          sum +
          c.debts
              .where(
                (DebtEntry debt) =>
                    !debt.isPaid &&
                    !debt.dueDate.isBefore(now) &&
                    debt.dueDate.isBefore(dueSoonEdge),
              )
              .length,
    );

    final List<Client> topClients = List<Client>.from(scopedClients)
      ..sort(
        (Client a, Client b) => b.outstandingDebt.compareTo(a.outstandingDebt),
      );

    final double collectionRate = totalDebt <= 0
        ? 0
        : (totalPaid / totalDebt).clamp(0, 1);

    return ReportSnapshot(
      totalDebt: totalDebt,
      totalPaid: totalPaid,
      totalOutstanding: totalOutstanding,
      overdueDebtsCount: overdueCount,
      dueSoonDebtsCount: dueSoonCount,
      collectionRate: collectionRate,
      topClients: topClients.take(topLimit).toList(growable: false),
    );
  }

  String _fixMojibake(String value) {
    // Common mojibake markers when UTF-8 bytes are read as Latin-1.
    if (!(value.contains('Ø') || value.contains('Ù') || value.contains('Ã'))) {
      return value;
    }
    try {
      return utf8.decode(latin1.encode(value));
    } catch (_) {
      return value;
    }
  }

  List<Client> _normalizeImportedClients(List<Client> imported) {
    return imported
        .map(
          (Client client) => client.copyWith(
            name: _fixMojibake(client.name),
            ledgerNumber: _fixMojibake(client.ledgerNumber),
            pageNumber: _fixMojibake(client.pageNumber),
            phone: _fixMojibake(client.phone),
            debts: client.debts
                .map(
                  (DebtEntry debt) => debt.copyWith(
                    description: _fixMojibake(debt.description),
                  ),
                )
                .toList(),
          ),
        )
        .toList();
  }

  Future<File> createLocalBackupJsonFile() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    final File file = File('${dir.path}/debt_backup.json');
    await file.writeAsString(exportJsonString());
    return file;
  }

  Future<File> createCsvExportFile() async {
    final Directory dir = await getApplicationDocumentsDirectory();
    final File file = File('${dir.path}/debt_export.csv');
    final StringBuffer csv = StringBuffer()
      ..writeln(
        'Client,Phone,Ledger,Page,Debt Description,Amount,Due Date,Status',
      );
    for (final Client client in _clients) {
      for (final DebtEntry debt in client.debts) {
        csv.writeln(
          '${client.name},${client.phone},${client.ledgerNumber},${client.pageNumber},${debt.description},${debt.amount.toStringAsFixed(2)},${debt.dueDate.toIso8601String()},${debt.isPaid ? 'Paid' : 'Unpaid'}',
        );
      }
    }
    await file.writeAsString(csv.toString());
    return file;
  }

  Future<void> importJsonFromPicker() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: <String>['json'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) {
      return;
    }

    final PlatformFile picked = result.files.first;
    final String raw;

    if (picked.bytes != null) {
      raw = utf8.decode(picked.bytes!, allowMalformed: true);
    } else if (picked.path != null) {
      final List<int> bytes = await File(picked.path!).readAsBytes();
      raw = utf8.decode(bytes, allowMalformed: true);
    } else {
      return;
    }

    await importJsonString(raw);
  }

  Future<File> createClientPdf(Client client) async {
    final Directory dir = await getTemporaryDirectory();
    final File file = File('${dir.path}/client_${client.id}.pdf');
    final pw.Document doc = pw.Document();

    // تحميل الخط العربي من الأصول باستخدام rootBundle
    final fontData = await rootBundle.load('assets/Cairo-Regular.ttf');
    final arabicFont = pw.Font.ttf(fontData);

    final DateFormat dateFormat = DateFormat('yyyy/MM/dd');

    final List<DebtEntry> debts = List<DebtEntry>.from(client.debts)
      ..sort((DebtEntry a, DebtEntry b) => a.dueDate.compareTo(b.dueDate));

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(24),
        build: (pw.Context context) => <pw.Widget>[
          pw.Directionality(
            textDirection: pw.TextDirection.rtl,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: <pw.Widget>[
                pw.Container(
                  padding: const pw.EdgeInsets.all(16),
                  decoration: pw.BoxDecoration(
                    color: PdfColors.green50,
                    borderRadius: pw.BorderRadius.circular(12),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: <pw.Widget>[
                      pw.Text(
                        'كشف مديونية العميل',
                        style: pw.TextStyle(
                          font: arabicFont,
                          fontSize: 18,
                          fontWeight: pw.FontWeight.bold,
                        ),
                      ),
                      pw.SizedBox(height: 6),
                      pw.Text(
                        'الاسم: ${client.name}',
                        style: pw.TextStyle(font: arabicFont),
                      ),
                      pw.Text(
                        'الهاتف: ${client.phone}',
                        style: pw.TextStyle(font: arabicFont),
                      ),
                      pw.Text(
                        'دفتر/صفحة: ${client.ledgerNumber}/${client.pageNumber}',
                        style: pw.TextStyle(font: arabicFont),
                      ),
                      pw.Text(
                        'تاريخ الإصدار: ${dateFormat.format(DateTime.now())}',
                        style: pw.TextStyle(font: arabicFont),
                      ),
                    ],
                  ),
                ),
                pw.SizedBox(height: 14),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: <pw.Widget>[
                    pw.Text(
                      'الإجمالي: ${client.totalDebt.toStringAsFixed(2)} ر.س',
                      style: pw.TextStyle(
                        font: arabicFont,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.Text(
                      'المدفوع: ${client.paidDebt.toStringAsFixed(2)} ر.س',
                      style: pw.TextStyle(
                        font: arabicFont,
                        color: PdfColors.green800,
                      ),
                    ),
                    pw.Text(
                      'المتبقي: ${client.outstandingDebt.toStringAsFixed(2)} ر.س',
                      style: pw.TextStyle(
                        font: arabicFont,
                        color: PdfColors.red700,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 12),
                pw.TableHelper.fromTextArray(
                  headerStyle: pw.TextStyle(
                    font: arabicFont,
                    color: PdfColors.white,
                    fontWeight: pw.FontWeight.bold,
                  ),
                  headerDecoration: const pw.BoxDecoration(
                    color: PdfColors.green800,
                  ),
                  cellStyle: pw.TextStyle(font: arabicFont, fontSize: 10),
                  cellAlignment: pw.Alignment.centerRight,
                  cellPadding: const pw.EdgeInsets.symmetric(
                    vertical: 6,
                    horizontal: 6,
                  ),
                  headers: <String>[
                    'الحالة',
                    'تاريخ الاستحقاق',
                    'المبلغ',
                    'الوصف',
                  ],
                  data: debts
                      .map(
                        (DebtEntry debt) => <String>[
                          debt.isPaid ? 'مسدد' : 'متبقي',
                          dateFormat.format(debt.dueDate),
                          '${debt.amount.toStringAsFixed(2)} ر.س',
                          debt.description,
                        ],
                      )
                      .toList(),
                  rowDecoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.blueGrey100),
                  ),
                  oddRowDecoration: const pw.BoxDecoration(
                    color: PdfColors.blueGrey50,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    await file.writeAsBytes(await doc.save());
    return file;
  }
}

class ReportSnapshot {
  const ReportSnapshot({
    required this.totalDebt,
    required this.totalPaid,
    required this.totalOutstanding,
    required this.overdueDebtsCount,
    required this.dueSoonDebtsCount,
    required this.collectionRate,
    required this.topClients,
  });

  final double totalDebt;
  final double totalPaid;
  final double totalOutstanding;
  final int overdueDebtsCount;
  final int dueSoonDebtsCount;
  final double collectionRate;
  final List<Client> topClients;
}
