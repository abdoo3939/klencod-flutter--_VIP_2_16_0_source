import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models.dart';

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();
  static const String _lastSyncKey = 'smart_reminder_last_sync';
  static const String _upcomingCountKey = 'smart_reminder_upcoming_count';
  static const String _overdueCountKey = 'smart_reminder_overdue_count';
  static const String _dueSoonCountKey = 'smart_reminder_due_soon_count';
  static const String _lastSummaryTextKey = 'smart_reminder_summary_text';
  static const String _campaignPromptReadyKey = 'campaign_prompt_ready';
  static const String _campaignPromptTextKey = 'campaign_prompt_text';
  static const String _campaignPromptTypeKey = 'campaign_prompt_type';

  Future<void> initialize() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    debugPrint(
      'NotificationService: ready '
      'lastSync=${prefs.getString(_lastSyncKey) ?? 'none'}',
    );
  }

  Future<void> scheduleDebtReminder({
    required String debtId,
    required String clientName,
    required DateTime dueDate,
    required double amount,
  }) async {
    debugPrint(
      'NotificationService: reminder scheduled (stub) '
      'debtId=$debtId client=$clientName due=${dueDate.toIso8601String()} amount=$amount',
    );
  }

  Future<void> scheduleSummaryReminder({
    required int overdueCount,
    required int dueSoonCount,
  }) async {
    debugPrint(
      'NotificationService: summary reminder scheduled (stub) '
      'overdue=$overdueCount dueSoon=$dueSoonCount',
    );
  }

  Future<void> syncSmartReminders({
    required List<Client> clients,
    required bool notificationsEnabled,
    required bool summaryEnabled,
    required int reminderHour,
    required int dueSoonWindowDays,
    required bool monthlyCampaignAlertEnabled,
    required int monthlyCampaignLeadDays,
    required bool overdueMonthAlertEnabled,
  }) async {
    final DateTime now = DateTime.now();
    final DateTime dueSoonEdge = now.add(Duration(days: dueSoonWindowDays));

    int overdueCount = 0;
    int dueSoonCount = 0;
    int upcomingCount = 0;
    int overdueMoreThanMonthCount = 0;

    for (final Client client in clients) {
      for (final DebtEntry debt in client.debts) {
        if (debt.isPaid) {
          continue;
        }
        if (debt.dueDate.isBefore(now)) {
          overdueCount++;
          if (now.difference(debt.dueDate).inDays >= 30) {
            overdueMoreThanMonthCount++;
          }
          continue;
        }
        if (debt.dueDate.isBefore(dueSoonEdge)) {
          dueSoonCount++;
          upcomingCount++;
          if (notificationsEnabled) {
            await scheduleDebtReminder(
              debtId: debt.id,
              clientName: client.name,
              dueDate: debt.dueDate,
              amount: debt.amount,
            );
          }
        }
      }
    }

    if (notificationsEnabled && summaryEnabled) {
      await scheduleSummaryReminder(
        overdueCount: overdueCount,
        dueSoonCount: dueSoonCount,
      );
    }

    final String summary =
        'ذكاء الإشعارات: متأخر=$overdueCount قريب الاستحقاق=$dueSoonCount '
        'ساعة التذكير=$reminderHour:00';

    final DateTime monthEnd = DateTime(now.year, now.month + 1, 0);
    final DateTime normalizedNow = DateTime(now.year, now.month, now.day);
    final int daysToMonthEnd = monthEnd.difference(normalizedNow).inDays;

    final bool monthEndPromptReady =
        monthlyCampaignAlertEnabled &&
        daysToMonthEnd <= monthlyCampaignLeadDays;
    final bool overdueMonthPromptReady =
        overdueMonthAlertEnabled && overdueMoreThanMonthCount > 0;

    bool campaignPromptReady = false;
    String campaignPromptType = 'none';
    String campaignPromptText = '';

    if (monthEndPromptReady && overdueMonthPromptReady) {
      campaignPromptReady = true;
      campaignPromptType = 'mixed';
      campaignPromptText =
          'تنبيه: اقتربت نهاية الشهر ويوجد $overdueMoreThanMonthCount مديونية متأخرة أكثر من 30 يوم. افتح رسائل المديونيات وأرسل يدويًا.';
    } else if (monthEndPromptReady) {
      campaignPromptReady = true;
      campaignPromptType = 'month_end';
      campaignPromptText =
          'تنبيه: تبقّى $daysToMonthEnd يوم على نهاية الشهر. جهّز إرسال رسائل المدينين يدويًا من شاشة رسائل المديونيات.';
    } else if (overdueMonthPromptReady) {
      campaignPromptReady = true;
      campaignPromptType = 'overdue_month';
      campaignPromptText =
          'تنبيه: يوجد $overdueMoreThanMonthCount مديونية متأخرة أكثر من شهر. افتح رسائل المديونيات للإرسال اليدوي.';
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_lastSyncKey, now.toIso8601String());
    await prefs.setInt(_upcomingCountKey, upcomingCount);
    await prefs.setInt(_overdueCountKey, overdueCount);
    await prefs.setInt(_dueSoonCountKey, dueSoonCount);
    await prefs.setString(_lastSummaryTextKey, summary);
    await prefs.setBool(_campaignPromptReadyKey, campaignPromptReady);
    await prefs.setString(_campaignPromptTypeKey, campaignPromptType);
    await prefs.setString(_campaignPromptTextKey, campaignPromptText);
  }

  Future<SmartReminderSnapshot> loadSnapshot() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    return SmartReminderSnapshot(
      lastSyncIso: prefs.getString(_lastSyncKey),
      upcomingCount: prefs.getInt(_upcomingCountKey) ?? 0,
      overdueCount: prefs.getInt(_overdueCountKey) ?? 0,
      dueSoonCount: prefs.getInt(_dueSoonCountKey) ?? 0,
      summaryText: prefs.getString(_lastSummaryTextKey) ?? '',
      campaignPromptReady: prefs.getBool(_campaignPromptReadyKey) ?? false,
      campaignPromptType: prefs.getString(_campaignPromptTypeKey) ?? 'none',
      campaignPromptText: prefs.getString(_campaignPromptTextKey) ?? '',
    );
  }
}

class SmartReminderSnapshot {
  const SmartReminderSnapshot({
    required this.lastSyncIso,
    required this.upcomingCount,
    required this.overdueCount,
    required this.dueSoonCount,
    required this.summaryText,
    required this.campaignPromptReady,
    required this.campaignPromptType,
    required this.campaignPromptText,
  });

  final String? lastSyncIso;
  final int upcomingCount;
  final int overdueCount;
  final int dueSoonCount;
  final String summaryText;
  final bool campaignPromptReady;
  final String campaignPromptType;
  final String campaignPromptText;
}
