import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../../core/services/notification_service.dart';
import '../common/formatters.dart';
import '../common/premium_widgets.dart';
import '../common/state_widgets.dart';
import '../common/unified_app_bar.dart';

class BulkRemindersScreen extends StatefulWidget {
  const BulkRemindersScreen({super.key});

  @override
  State<BulkRemindersScreen> createState() => _BulkRemindersScreenState();
}

class _BulkRemindersScreenState extends State<BulkRemindersScreen>
    with TickerProviderStateMixin {
  static const String _sendLogKey = 'bulk_reminders_send_log_v1';

  ReminderAudience _audience = ReminderAudience.allDebtors;
  SmartReminderSnapshot? _snapshot;
  bool _sendingAll = false;
  List<_SendLogEntry> _sendLogs = <_SendLogEntry>[];
  ReminderListSection _listSection = ReminderListSection.pending;

  late final AnimationController _entryController;

  @override
  void initState() {
    super.initState();
    _entryController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    )..forward();
    _loadSnapshot();
    _loadSendLogs();
  }

  @override
  void dispose() {
    _entryController.dispose();
    super.dispose();
  }

  Future<void> _loadSnapshot() async {
    final SmartReminderSnapshot snapshot = await NotificationService.instance
        .loadSnapshot();
    if (!mounted) return;
    setState(() => _snapshot = snapshot);
  }

  Future<void> _loadSendLogs() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final List<String> raw = prefs.getStringList(_sendLogKey) ?? <String>[];
    final List<_SendLogEntry> logs = raw
        .map(_SendLogEntry.tryParse)
        .whereType<_SendLogEntry>()
        .toList(growable: false);
    if (!mounted) return;
    setState(() => _sendLogs = logs);
  }

  Future<void> _saveSendLogs() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _sendLogKey,
      _sendLogs.map((_SendLogEntry e) => e.toStorage()).toList(growable: false),
    );
  }

  @override
  Widget build(BuildContext context) {
    final List<Client> clients = context.select<DebtStore, List<Client>>(
      (DebtStore store) => store.clients,
    );
    final String messageTemplate = context.select<DebtStore, String>(
      (DebtStore store) => store.reminderMessageTemplate,
    );
    final List<_ReminderTarget> targets = _buildTargets(
      clients,
      messageTemplate,
    );
    final List<_ReminderTarget> pendingTargets = targets
        .where((_ReminderTarget t) => !_isClientSent(t.client.id))
        .toList(growable: false);
    final List<_ReminderTarget> sentTargets = targets
        .where((_ReminderTarget t) => _isClientSent(t.client.id))
        .toList(growable: false);
    final List<_ReminderTarget> visibleTargets =
        _listSection == ReminderListSection.pending
        ? pendingTargets
        : sentTargets;

    final double totalAmount = targets.fold<double>(
      0,
      (double s, _ReminderTarget t) => s + t.client.outstandingDebt,
    );

    return Scaffold(
      appBar: const CustomAppBar(
        title: 'رسائل المديونيات',
        subtitle: 'إرسال وتذكير ذكي',
        showBackButton: true,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        physics: const BouncingScrollPhysics(),
        children: <Widget>[
          _HeroSummaryCard(
            total: targets.length,
            sent: sentTargets.length,
            pending: pendingTargets.length,
            totalAmount: totalAmount,
            controller: _entryController,
          ),
          if (_snapshot?.campaignPromptReady ?? false) ...<Widget>[
            const SizedBox(height: 10),
            _SmartPromptBanner(
              text: _snapshot?.campaignPromptText ?? '',
              onApply: _applySuggestedFilter,
            ),
          ],
          const SizedBox(height: 10),
          _SectionTabs(
            pendingCount: pendingTargets.length,
            sentCount: sentTargets.length,
            section: _listSection,
            onChanged: (ReminderListSection v) {
              HapticFeedback.selectionClick();
              setState(() {
                _listSection = v;
                _audience = ReminderAudience.allDebtors;
              });
            },
          ),
          const SizedBox(height: 10),
          _AudienceFilters(
            current: _audience,
            onChanged: (ReminderAudience v) {
              HapticFeedback.selectionClick();
              setState(() => _audience = v);
            },
          ),
          const SizedBox(height: 10),
          _BulkActionsCard(
            count: visibleTargets.length,
            sending: _sendingAll,
            onWhatsApp: visibleTargets.isEmpty || _sendingAll
                ? null
                : () => _sendAllIndividually(
                    visibleTargets,
                    channel: DeliveryChannel.whatsApp,
                  ),
            onSms: visibleTargets.isEmpty || _sendingAll
                ? null
                : () => _sendAllIndividually(
                    visibleTargets,
                    channel: DeliveryChannel.sms,
                  ),
            onCopyAll: visibleTargets.isEmpty || _sendingAll
                ? null
                : () => _copyAllMessages(visibleTargets),
          ),
          const SizedBox(height: 18),
          SectionHeader(
            title: _listSection == ReminderListSection.pending
                ? 'بانتظار الإرسال'
                : 'تم الإرسال',
            subtitle: '${visibleTargets.length} عميل في القائمة',
            icon: _listSection == ReminderListSection.pending
                ? Icons.hourglass_top_rounded
                : Icons.task_alt_rounded,
            gradient: _listSection == ReminderListSection.pending
                ? context.appGradients.partialStatus
                : context.appGradients.paidStatus,
            trailing: AnimatedScaleTap(
              onTap: () => _showSendLogSheet(context),
              scaleTo: 0.94,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: Theme.of(context).colorScheme.outlineVariant,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(
                      Icons.history_rounded,
                      size: 16,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'السجل (${_sendLogs.length})',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (visibleTargets.isEmpty)
            LuxeCard(
              padding: const EdgeInsets.all(20),
              child: AppEmptyState(
                title: _listSection == ReminderListSection.pending
                    ? 'لا يوجد عملاء بانتظار الإرسال'
                    : 'لا يوجد عملاء تم إرسال رسائل لهم',
                subtitle: _audience == ReminderAudience.allDebtors
                    ? 'لا توجد مديونيات نشطة في الفلتر الحالي'
                    : 'جرّب فلتر "كل المدينين"',
                icon: _listSection == ReminderListSection.pending
                    ? Icons.send_rounded
                    : Icons.check_circle_outline_rounded,
                action: _audience != ReminderAudience.allDebtors
                    ? FilledButton.tonalIcon(
                        onPressed: () => setState(() {
                          _audience = ReminderAudience.allDebtors;
                          _listSection = ReminderListSection.pending;
                        }),
                        icon: const Icon(Icons.tune_rounded),
                        label: const Text('عرض كل المدينين'),
                      )
                    : null,
              ),
            )
          else
            for (int i = 0; i < visibleTargets.length; i++)
              _AnimatedListEntry(
                index: i,
                controller: _entryController,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _TargetCard(
                    target: visibleTargets[i],
                    isSent: _isClientSent(visibleTargets[i].client.id),
                    onShare: () => _shareOne(visibleTargets[i]),
                    onWhatsApp: () => _openWhatsApp(visibleTargets[i]),
                    onSms: () => _openSms(visibleTargets[i]),
                    onCopy: () => _copyOne(visibleTargets[i]),
                    onPreview: () =>
                        _showMessagePreview(context, visibleTargets[i]),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  // ---------------- targets / messaging logic ----------------

  List<_ReminderTarget> _buildTargets(
    List<Client> clients,
    String messageTemplate,
  ) {
    final DateTime now = DateTime.now();
    final DateTime weekEdge = now.add(const Duration(days: 7));
    final List<_ReminderTarget> targets = <_ReminderTarget>[];

    for (final Client client in clients) {
      if (client.outstandingDebt <= 0) continue;

      final List<DebtEntry> unpaid = client.debts
          .where((DebtEntry d) => !d.isPaid)
          .toList(growable: false);
      final List<DebtEntry> overdue = unpaid
          .where((DebtEntry d) => d.dueDate.isBefore(now))
          .toList(growable: false);

      final bool match = switch (_audience) {
        ReminderAudience.allDebtors => true,
        ReminderAudience.overdue => overdue.isNotEmpty,
        ReminderAudience.overdueMoreThanMonth => overdue.any(
          (DebtEntry d) => now.difference(d.dueDate).inDays >= 30,
        ),
        ReminderAudience.dueThisWeek => unpaid.any(
          (DebtEntry d) =>
              !d.dueDate.isBefore(now) && d.dueDate.isBefore(weekEdge),
        ),
      };
      if (!match) continue;

      final int oldestOverdueDays = overdue.isEmpty
          ? 0
          : overdue
                .map((DebtEntry d) => now.difference(d.dueDate).inDays)
                .reduce((int a, int b) => a > b ? a : b);

      final String message = _buildMessage(
        template: messageTemplate,
        client: client,
        unpaidDebts: unpaid,
        oldestOverdueDays: oldestOverdueDays,
      );

      targets.add(
        _ReminderTarget(
          client: client,
          unpaidCount: unpaid.length,
          oldestOverdueDays: oldestOverdueDays,
          message: message,
        ),
      );
    }

    targets.sort(
      (_ReminderTarget a, _ReminderTarget b) =>
          b.client.outstandingDebt.compareTo(a.client.outstandingDebt),
    );
    return targets;
  }

  String _buildMessage({
    required String template,
    required Client client,
    required List<DebtEntry> unpaidDebts,
    required int oldestOverdueDays,
  }) {
    final String delayLine = oldestOverdueDays > 0
        ? 'أقدم تأخير: $oldestOverdueDays يوم'
        : '';
    String body = template
        .replaceAll('{name}', client.name)
        .replaceAll('{phone}', client.phone)
        .replaceAll('{amount}', formatCurrencyInt(client.outstandingDebt))
        .replaceAll('{unpaidCount}', unpaidDebts.length.toString())
        .replaceAll('{delayDays}', oldestOverdueDays.toString())
        .replaceAll('{delayLine}', delayLine);
    return body.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  // ---------------- send helpers ----------------

  Future<void> _copyAllMessages(List<_ReminderTarget> targets) async {
    final String merged = targets
        .map((_ReminderTarget target) => target.message)
        .join('\n\n--------------------\n\n');
    await Clipboard.setData(ClipboardData(text: merged));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('تم نسخ كل الرسائل')),
    );
  }

  Future<void> _shareOne(_ReminderTarget target) async {
    await SharePlus.instance.share(
      ShareParams(
        subject: 'تذكير مديونية - ${target.client.name}',
        text: target.message,
      ),
    );
  }

  Future<void> _openWhatsApp(_ReminderTarget target) async {
    if (!await _confirmResendIfNeeded(target, DeliveryChannel.whatsApp)) {
      return;
    }
    final String phone = _normalizePhone(target.client.phone);
    if (phone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('رقم ${target.client.name} غير صالح للواتساب')),
      );
      return;
    }
    final Uri uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(target.message)}',
    );
    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      await _shareOne(target);
      return;
    }
    await _recordSend(target, DeliveryChannel.whatsApp);
  }

  Future<bool> _openWhatsAppForBulk(_ReminderTarget target) async {
    final String phone = _normalizePhone(target.client.phone);
    if (phone.isEmpty) return false;
    final Uri uri = Uri.parse(
      'https://wa.me/$phone?text=${Uri.encodeComponent(target.message)}',
    );
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _openSms(_ReminderTarget target) async {
    if (!await _confirmResendIfNeeded(target, DeliveryChannel.sms)) return;
    final String phone = _normalizePhone(target.client.phone);
    if (phone.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('رقم ${target.client.name} غير صالح للرسائل')),
      );
      return;
    }
    final String body = Uri.encodeComponent(target.message);
    final Uri uri = Uri.parse('sms:$phone?body=$body');
    final bool launched = await launchUrl(
      uri,
      mode: LaunchMode.externalApplication,
    );
    if (!launched) {
      await _shareOne(target);
      return;
    }
    await _recordSend(target, DeliveryChannel.sms);
  }

  Future<bool> _openSmsForBulk(_ReminderTarget target) async {
    final String phone = _normalizePhone(target.client.phone);
    if (phone.isEmpty) return false;
    final String body = Uri.encodeComponent(target.message);
    final Uri uri = Uri.parse('sms:$phone?body=$body');
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  String _normalizePhone(String value) {
    String cleaned = value.trim().replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.startsWith('00')) cleaned = cleaned.substring(2);
    if (cleaned.startsWith('+')) cleaned = cleaned.substring(1);
    if (cleaned.startsWith('0')) {
      cleaned = '966${cleaned.substring(1)}';
    }
    return cleaned;
  }

  Future<void> _sendAllIndividually(
    List<_ReminderTarget> targets, {
    required DeliveryChannel channel,
  }) async {
    if (targets.isEmpty || _sendingAll) return;

    setState(() => _sendingAll = true);
    HapticFeedback.mediumImpact();
    final String label = channel == DeliveryChannel.whatsApp ? 'واتساب' : 'SMS';
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'سيتم فتح $label لكل عميل بالتتابع. أكمل الإرسال من التطبيق المفتوح.',
          ),
        ),
      );
    }

    int sentCount = 0;
    int skippedCount = 0;
    final List<String> skippedNames = <String>[];
    int skippedAlreadySent = 0;

    for (final _ReminderTarget target in targets) {
      if (_isAlreadySent(target, channel)) {
        skippedCount++;
        skippedAlreadySent++;
        skippedNames.add('${target.client.name} (مرسل سابقًا)');
        continue;
      }
      bool opened = false;
      if (channel == DeliveryChannel.whatsApp) {
        opened = await _openWhatsAppForBulk(target);
      } else {
        opened = await _openSmsForBulk(target);
      }
      if (opened) {
        sentCount++;
        await _recordSend(target, channel);
      } else {
        skippedCount++;
        skippedNames.add(target.client.name);
      }
      await Future<void>.delayed(const Duration(milliseconds: 900));
    }

    if (!mounted) return;
    setState(() => _sendingAll = false);
    final String skippedPreview = skippedNames.isEmpty
        ? ''
        : ' • المتخطّين: ${skippedNames.take(3).join('، ')}${skippedNames.length > 3 ? '...' : ''}';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'تم الفتح لـ $sentCount عميل، وتم تخطي $skippedCount (منهم $skippedAlreadySent مرسل سابقًا).$skippedPreview',
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Future<void> _copyOne(_ReminderTarget target) async {
    await Clipboard.setData(ClipboardData(text: target.message));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('تم نسخ رسالة ${target.client.name}')),
    );
  }

  void _applySuggestedFilter() {
    final String promptType = _snapshot?.campaignPromptType ?? 'none';
    final ReminderAudience next = switch (promptType) {
      'overdue_month' => ReminderAudience.overdueMoreThanMonth,
      'month_end' => ReminderAudience.allDebtors,
      'mixed' => ReminderAudience.overdueMoreThanMonth,
      _ => ReminderAudience.overdue,
    };
    HapticFeedback.lightImpact();
    setState(() => _audience = next);
  }

  bool _isAlreadySent(_ReminderTarget target, DeliveryChannel channel) {
    return _sendLogs.any(
      (_SendLogEntry e) =>
          e.clientId == target.client.id && e.channel == channel.name,
    );
  }

  bool _isClientSent(String clientId) {
    return _sendLogs.any((_SendLogEntry e) => e.clientId == clientId);
  }

  Future<bool> _confirmResendIfNeeded(
    _ReminderTarget target,
    DeliveryChannel channel,
  ) async {
    final _SendLogEntry? previous = _sendLogs.cast<_SendLogEntry?>().lastWhere(
      (_SendLogEntry? e) =>
          e?.clientId == target.client.id && e?.channel == channel.name,
      orElse: () => null,
    );
    if (previous == null || !mounted) return true;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return (await showDialog<bool>(
          context: context,
          builder: (BuildContext ctx) => AlertDialog(
            icon: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.tertiary.withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.replay_circle_filled_rounded,
                color: scheme.tertiary,
              ),
            ),
            title: const Text('تم الإرسال مسبقًا'),
            content: Text(
              'تم الإرسال إلى ${target.client.name} عبر ${channel == DeliveryChannel.whatsApp ? 'واتساب' : 'SMS'} في ${_formatLogDate(previous.sentAt)}.\nهل تريد إعادة الإرسال؟',
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('لا'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('إعادة الإرسال'),
              ),
            ],
          ),
        )) ??
        false;
  }

  Future<void> _recordSend(
    _ReminderTarget target,
    DeliveryChannel channel,
  ) async {
    final _SendLogEntry entry = _SendLogEntry(
      clientId: target.client.id,
      clientName: target.client.name,
      phone: target.client.phone,
      channel: channel.name,
      sentAt: DateTime.now(),
      amount: target.client.outstandingDebt,
    );
    _sendLogs = <_SendLogEntry>[entry, ..._sendLogs].take(150).toList();
    await _saveSendLogs();
    if (mounted) setState(() {});
  }

  String _formatLogDate(DateTime date) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${date.year}/${two(date.month)}/${two(date.day)} ${two(date.hour)}:${two(date.minute)}';
  }

  // ---------------- bottom sheets ----------------

  void _showMessagePreview(BuildContext context, _ReminderTarget target) {
    HapticFeedback.lightImpact();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    IconBadge(
                      icon: Icons.message_rounded,
                      gradient: gradients.primary,
                      size: 42,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            target.client.name,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                          Text(
                            'معاينة الرسالة',
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: SelectableText(
                    target.message,
                    style: TextStyle(
                      color: scheme.onSurface,
                      height: 1.65,
                      fontSize: 14,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _copyOne(target);
                        },
                        icon: const Icon(Icons.copy_rounded),
                        label: const Text('نسخ'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          Navigator.pop(ctx);
                          _shareOne(target);
                        },
                        icon: const Icon(Icons.share_rounded),
                        label: const Text('مشاركة'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showSendLogSheet(BuildContext context) {
    HapticFeedback.lightImpact();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext ctx) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.7,
          maxChildSize: 0.92,
          minChildSize: 0.4,
          builder: (BuildContext ctx, ScrollController controller) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      IconBadge(
                        icon: Icons.history_rounded,
                        gradient: gradients.reports,
                        size: 42,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            const Text(
                              'سجل الإرسال',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                            Text(
                              '${_sendLogs.length} عملية مسجّلة',
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (_sendLogs.isNotEmpty)
                        TextButton.icon(
                          onPressed: () async {
                            final bool? ok = await showDialog<bool>(
                              context: ctx,
                              builder: (BuildContext c) => AlertDialog(
                                title: const Text('مسح سجل الإرسال'),
                                content: const Text(
                                  'سيُحذف كل السجل ولن تتمكن من استرجاعه.',
                                ),
                                actions: <Widget>[
                                  TextButton(
                                    onPressed: () => Navigator.pop(c, false),
                                    child: const Text('إلغاء'),
                                  ),
                                  FilledButton(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: scheme.error,
                                      foregroundColor: scheme.onError,
                                    ),
                                    onPressed: () => Navigator.pop(c, true),
                                    child: const Text('مسح'),
                                  ),
                                ],
                              ),
                            );
                            if (ok != true) return;
                            setState(() => _sendLogs = <_SendLogEntry>[]);
                            await _saveSendLogs();
                          },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: scheme.error,
                          ),
                          label: Text(
                            'مسح',
                            style: TextStyle(color: scheme.error),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _sendLogs.isEmpty
                        ? const AppEmptyState(
                            title: 'لا يوجد إرسال سابق',
                            subtitle: 'سيظهر هنا كل ما يتم إرساله من رسائل',
                            icon: Icons.outgoing_mail,
                          )
                        : ListView.separated(
                            controller: controller,
                            itemCount: _sendLogs.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (BuildContext ctx, int index) {
                              final _SendLogEntry log = _sendLogs[index];
                              final bool wa =
                                  log.channel == DeliveryChannel.whatsApp.name;
                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: scheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  children: <Widget>[
                                    Container(
                                      width: 40,
                                      height: 40,
                                      alignment: Alignment.center,
                                      decoration: BoxDecoration(
                                        gradient: wa
                                            ? const LinearGradient(
                                                colors: <Color>[
                                                  Color(0xFF22C55E),
                                                  Color(0xFF16A34A),
                                                ],
                                              )
                                            : gradients.primary,
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: Icon(
                                        wa
                                            ? Icons.chat_rounded
                                            : Icons.sms_rounded,
                                        color: Colors.white,
                                        size: 18,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: <Widget>[
                                          Text(
                                            log.clientName,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${wa ? 'واتساب' : 'SMS'} • ${_formatLogDate(log.sentAt)}',
                                            style: TextStyle(
                                              color: scheme.onSurfaceVariant,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          Text(
                                            log.phone,
                                            style: TextStyle(
                                              color: scheme.onSurfaceVariant,
                                              fontSize: 11,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.emerald.withValues(
                                          alpha: 0.14,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          999,
                                        ),
                                      ),
                                      child: Text(
                                        formatCurrencyInt(log.amount),
                                        style: const TextStyle(
                                          color: AppTheme.emerald,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

// ============= Hero Summary =============

class _HeroSummaryCard extends StatelessWidget {
  const _HeroSummaryCard({
    required this.total,
    required this.sent,
    required this.pending,
    required this.totalAmount,
    required this.controller,
  });

  final int total;
  final int sent;
  final int pending;
  final double totalAmount;
  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    final double rate = total == 0 ? 0 : sent / total;

    return AnimatedBuilder(
      animation: controller,
      builder: (BuildContext context, Widget? child) {
        return Opacity(
          opacity: controller.value.clamp(0, 1),
          child: Transform.translate(
            offset: Offset(0, (1 - controller.value) * 16),
            child: child,
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
        decoration: BoxDecoration(
          gradient: gradients.primary,
          borderRadius: BorderRadius.circular(28),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: gradients.primary.colors.first.withValues(alpha: 0.40),
              blurRadius: 24,
              offset: const Offset(0, 14),
            ),
          ],
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              right: -36,
              top: -36,
              child: Container(
                width: 130,
                height: 130,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.10),
                ),
              ),
            ),
            Positioned(
              left: -50,
              bottom: -56,
              child: Container(
                width: 160,
                height: 160,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withValues(alpha: 0.06),
                ),
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.campaign_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            'حملة التذكير',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            'إجمالي مستحق وقابل للتذكير',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.percent_rounded,
                            color: Colors.white,
                            size: 13,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '${(rate * 100).toStringAsFixed(0)}%',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                currencyText(
                  totalAmount,
                  symbolColor: Colors.white,
                  symbolSize: 16,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(999),
                  child: Stack(
                    children: <Widget>[
                      Container(
                        height: 7,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                        ),
                      ),
                      AnimatedFractionallySizedBox(
                        widthFactor: rate.clamp(0, 1),
                        duration: const Duration(milliseconds: 700),
                        curve: Curves.easeOutCubic,
                        child: Container(
                          height: 7,
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              colors: <Color>[AppTheme.gold, Colors.white],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: _HeroStatTile(
                        icon: Icons.groups_rounded,
                        label: 'الإجمالي',
                        value: '$total',
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HeroStatTile(
                        icon: Icons.check_circle_rounded,
                        label: 'تم الإرسال',
                        value: '$sent',
                        accent: AppTheme.gold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _HeroStatTile(
                        icon: Icons.hourglass_top_rounded,
                        label: 'بانتظار',
                        value: '$pending',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroStatTile extends StatelessWidget {
  const _HeroStatTile({
    required this.icon,
    required this.label,
    required this.value,
    this.accent,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final Color color = accent ?? Colors.white;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, color: color, size: 14),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 18,
              fontWeight: FontWeight.w900,
            ),
          ),
        ],
      ),
    );
  }
}

// ============= Smart Prompt =============

class _SmartPromptBanner extends StatelessWidget {
  const _SmartPromptBanner({required this.text, required this.onApply});

  final String text;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.tertiary.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.tertiary.withValues(alpha: 0.30)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: scheme.tertiary.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.auto_awesome_rounded,
              color: scheme.tertiary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'اقتراح ذكي',
                  style: TextStyle(
                    color: scheme.tertiary,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  text,
                  style: TextStyle(
                    color: scheme.onSurface,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          AnimatedScaleTap(
            onTap: onApply,
            scaleTo: 0.94,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                color: scheme.tertiary,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(Icons.tune_rounded, color: Colors.white, size: 16),
                  SizedBox(width: 4),
                  Text(
                    'تطبيق',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ============= Section Tabs =============

class _SectionTabs extends StatelessWidget {
  const _SectionTabs({
    required this.pendingCount,
    required this.sentCount,
    required this.section,
    required this.onChanged,
  });

  final int pendingCount;
  final int sentCount;
  final ReminderListSection section;
  final ValueChanged<ReminderListSection> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: _TabButton(
              label: 'بانتظار الإرسال',
              icon: Icons.hourglass_top_rounded,
              count: pendingCount,
              selected: section == ReminderListSection.pending,
              onTap: () => onChanged(ReminderListSection.pending),
            ),
          ),
          Expanded(
            child: _TabButton(
              label: 'تم الإرسال',
              icon: Icons.task_alt_rounded,
              count: sentCount,
              selected: section == ReminderListSection.sent,
              onTap: () => onChanged(ReminderListSection.sent),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton({
    required this.label,
    required this.icon,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.97,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        decoration: BoxDecoration(
          gradient: selected ? gradients.primary : null,
          borderRadius: BorderRadius.circular(14),
          boxShadow: selected
              ? <BoxShadow>[
                  BoxShadow(
                    color: gradients.primary.colors.first.withValues(
                      alpha: 0.32,
                    ),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              icon,
              color: selected ? Colors.white : scheme.onSurfaceVariant,
              size: 18,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : scheme.onSurface,
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 7,
                vertical: 2,
              ),
              decoration: BoxDecoration(
                color: selected
                    ? Colors.white.withValues(alpha: 0.22)
                    : scheme.surface,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '$count',
                style: TextStyle(
                  color: selected ? Colors.white : scheme.onSurface,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============= Audience Filters =============

class _AudienceFilters extends StatelessWidget {
  const _AudienceFilters({required this.current, required this.onChanged});

  final ReminderAudience current;
  final ValueChanged<ReminderAudience> onChanged;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(right: 4, bottom: 8),
          child: Row(
            children: <Widget>[
              Icon(
                Icons.tune_rounded,
                size: 14,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(width: 6),
              Text(
                'فلترة الفئة',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          child: Row(
            children: <Widget>[
              for (final ReminderAudience v in ReminderAudience.values)
                Padding(
                  padding: const EdgeInsetsDirectional.only(end: 8),
                  child: LuxeChip(
                    label: v.label,
                    icon: v.icon,
                    selected: current == v,
                    onTap: () => onChanged(v),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ============= Bulk Actions Card =============

class _BulkActionsCard extends StatelessWidget {
  const _BulkActionsCard({
    required this.count,
    required this.sending,
    required this.onWhatsApp,
    required this.onSms,
    required this.onCopyAll,
  });

  final int count;
  final bool sending;
  final VoidCallback? onWhatsApp;
  final VoidCallback? onSms;
  final VoidCallback? onCopyAll;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: gradients.primary.colors.first.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              IconBadge(
                icon: Icons.send_rounded,
                gradient: gradients.primary,
                size: 38,
                iconSize: 18,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const Text(
                      'الإرسال الجماعي',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    Text(
                      sending
                          ? 'جارٍ التحضير... لا تُغلق التطبيق'
                          : 'سيُفتح التطبيق المختار لكل عميل بالتتابع',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              if (sending)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2.4),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: _BulkBtn(
                  label: 'واتساب',
                  count: count,
                  icon: Icons.chat_rounded,
                  gradient: const LinearGradient(
                    colors: <Color>[Color(0xFF22C55E), Color(0xFF16A34A)],
                  ),
                  onTap: onWhatsApp,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _BulkBtn(
                  label: 'SMS',
                  count: count,
                  icon: Icons.sms_rounded,
                  gradient: gradients.primary,
                  onTap: onSms,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: onCopyAll,
            icon: const Icon(Icons.copy_all_rounded),
            label: Text('نسخ كل الرسائل ($count)'),
          ),
        ],
      ),
    );
  }
}

class _BulkBtn extends StatelessWidget {
  const _BulkBtn({
    required this.label,
    required this.count,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  final String label;
  final int count;
  final IconData icon;
  final Gradient gradient;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final bool enabled = onTap != null;
    final Color seed = (gradient is LinearGradient)
        ? (gradient as LinearGradient).colors.first
        : AppTheme.indigo;
    return AnimatedOpacity(
      opacity: enabled ? 1 : 0.5,
      duration: const Duration(milliseconds: 200),
      child: AnimatedScaleTap(
        onTap: onTap,
        scaleTo: 0.96,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(16),
            boxShadow: enabled
                ? <BoxShadow>[
                    BoxShadow(
                      color: seed.withValues(alpha: 0.32),
                      blurRadius: 14,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 7,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============= Animated List Entry =============

class _AnimatedListEntry extends StatelessWidget {
  const _AnimatedListEntry({
    required this.index,
    required this.controller,
    required this.child,
  });

  final int index;
  final AnimationController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final double start = (0.05 * index).clamp(0, 0.7).toDouble();
    final double end = (start + 0.35).clamp(0, 1).toDouble();
    final Animation<double> anim = CurvedAnimation(
      parent: controller,
      curve: Interval(start, end, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: anim,
      builder: (BuildContext context, Widget? c) {
        return Opacity(
          opacity: anim.value,
          child: Transform.translate(
            offset: Offset(0, (1 - anim.value) * 16),
            child: c,
          ),
        );
      },
      child: child,
    );
  }
}

// ============= Target Card =============

class _TargetCard extends StatelessWidget {
  const _TargetCard({
    required this.target,
    required this.isSent,
    required this.onShare,
    required this.onWhatsApp,
    required this.onSms,
    required this.onCopy,
    required this.onPreview,
  });

  final _ReminderTarget target;
  final bool isSent;
  final VoidCallback onShare;
  final VoidCallback onWhatsApp;
  final VoidCallback onSms;
  final VoidCallback onCopy;
  final VoidCallback onPreview;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    final Color statusColor = isSent
        ? AppTheme.emerald
        : (target.oldestOverdueDays > 30
              ? AppTheme.ruby
              : (target.oldestOverdueDays > 0
                    ? AppTheme.amber
                    : AppTheme.indigo));
    final Gradient statusGradient = isSent
        ? gradients.paidStatus
        : (target.oldestOverdueDays > 30
              ? gradients.overdueStatus
              : (target.oldestOverdueDays > 0
                    ? gradients.partialStatus
                    : gradients.primary));

    return AnimatedScaleTap(
      onTap: onPreview,
      scaleTo: 0.99,
      child: Container(
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: scheme.outlineVariant),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: statusColor.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          children: <Widget>[
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: statusGradient,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: statusColor.withValues(alpha: 0.32),
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Text(
                      target.client.name.isNotEmpty
                          ? target.client.name[0]
                          : '?',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          target.client.name,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 3),
                        Row(
                          children: <Widget>[
                            Icon(
                              Icons.phone_iphone_rounded,
                              size: 12,
                              color: scheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              target.client.phone.isEmpty
                                  ? '—'
                                  : target.client.phone,
                              style: TextStyle(
                                color: scheme.onSurfaceVariant,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: <Widget>[
                            _TargetBadge(
                              icon: isSent
                                  ? Icons.check_circle_rounded
                                  : Icons.schedule_rounded,
                              text: isSent ? 'تم الإرسال' : 'لم يُرسل',
                              color: statusColor,
                            ),
                            _TargetBadge(
                              icon: Icons.receipt_long_rounded,
                              text: 'غير مسدد ${target.unpaidCount}',
                              color: AppTheme.indigo,
                            ),
                            if (target.oldestOverdueDays > 0)
                              _TargetBadge(
                                icon: Icons.timelapse_rounded,
                                text: 'تأخير ${target.oldestOverdueDays} يوم',
                                color: target.oldestOverdueDays > 30
                                    ? AppTheme.ruby
                                    : AppTheme.amber,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: <Widget>[
                      Text(
                        'المتبقي',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      currencyText(
                        target.client.outstandingDebt,
                        symbolColor: statusColor,
                        symbolSize: 11,
                        style: TextStyle(
                          color: statusColor,
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(24),
                ),
                border: Border(
                  top: BorderSide(color: scheme.outlineVariant),
                ),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: _ActionPill(
                      icon: Icons.chat_rounded,
                      label: 'واتساب',
                      gradient: const LinearGradient(
                        colors: <Color>[Color(0xFF22C55E), Color(0xFF16A34A)],
                      ),
                      onTap: onWhatsApp,
                      filled: true,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ActionPill(
                      icon: Icons.sms_rounded,
                      label: 'SMS',
                      gradient: gradients.primary,
                      onTap: onSms,
                      filled: true,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _ActionIconBtn(
                    icon: Icons.share_rounded,
                    onTap: onShare,
                  ),
                  const SizedBox(width: 6),
                  _ActionIconBtn(icon: Icons.copy_rounded, onTap: onCopy),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TargetBadge extends StatelessWidget {
  const _TargetBadge({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, color: color, size: 11),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    required this.gradient,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final Gradient gradient;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final Color seed = (gradient is LinearGradient)
        ? (gradient as LinearGradient).colors.first
        : AppTheme.indigo;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.95,
      child: Container(
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(12),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: seed.withValues(alpha: 0.28),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(icon, color: Colors.white, size: 16),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w900,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionIconBtn extends StatelessWidget {
  const _ActionIconBtn({required this.icon, required this.onTap});

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.9,
      child: Container(
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Icon(icon, color: scheme.onSurface, size: 18),
      ),
    );
  }
}

// ============= Models / Enums =============

enum ReminderAudience { allDebtors, overdue, overdueMoreThanMonth, dueThisWeek }

extension ReminderAudienceX on ReminderAudience {
  String get label {
    switch (this) {
      case ReminderAudience.allDebtors:
        return 'كل المدينين';
      case ReminderAudience.overdue:
        return 'المتأخرين';
      case ReminderAudience.overdueMoreThanMonth:
        return 'متأخر أكثر من شهر';
      case ReminderAudience.dueThisWeek:
        return 'استحقاق خلال أسبوع';
    }
  }

  IconData get icon {
    switch (this) {
      case ReminderAudience.allDebtors:
        return Icons.groups_rounded;
      case ReminderAudience.overdue:
        return Icons.priority_high_rounded;
      case ReminderAudience.overdueMoreThanMonth:
        return Icons.event_busy_rounded;
      case ReminderAudience.dueThisWeek:
        return Icons.event_available_rounded;
    }
  }
}

enum DeliveryChannel { whatsApp, sms }

enum ReminderListSection { pending, sent }

class _ReminderTarget {
  const _ReminderTarget({
    required this.client,
    required this.unpaidCount,
    required this.oldestOverdueDays,
    required this.message,
  });

  final Client client;
  final int unpaidCount;
  final int oldestOverdueDays;
  final String message;
}

class _SendLogEntry {
  const _SendLogEntry({
    required this.clientId,
    required this.clientName,
    required this.phone,
    required this.channel,
    required this.sentAt,
    required this.amount,
  });

  final String clientId;
  final String clientName;
  final String phone;
  final String channel;
  final DateTime sentAt;
  final double amount;

  String toStorage() {
    return <String, String>{
          'clientId': clientId,
          'clientName': clientName,
          'phone': phone,
          'channel': channel,
          'sentAt': sentAt.toIso8601String(),
          'amount': amount.toString(),
        }.entries
        .map((MapEntry<String, String> e) => '${e.key}=${e.value}')
        .join('|');
  }

  static _SendLogEntry? tryParse(String raw) {
    try {
      final Map<String, String> map = <String, String>{};
      for (final String pair in raw.split('|')) {
        final int idx = pair.indexOf('=');
        if (idx <= 0) continue;
        map[pair.substring(0, idx)] = pair.substring(idx + 1);
      }
      return _SendLogEntry(
        clientId: map['clientId'] ?? '',
        clientName: map['clientName'] ?? '',
        phone: map['phone'] ?? '',
        channel: map['channel'] ?? DeliveryChannel.whatsApp.name,
        sentAt: DateTime.tryParse(map['sentAt'] ?? '') ?? DateTime.now(),
        amount: double.tryParse(map['amount'] ?? '') ?? 0,
      );
    } catch (_) {
      return null;
    }
  }
}
