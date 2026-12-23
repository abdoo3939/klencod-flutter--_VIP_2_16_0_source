import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/models.dart';
import '../common/formatters.dart';
import '../common/state_widgets.dart';
import '../../core/services/notification_service.dart';
import '../../core/services/statement_image.dart';
import 'add_client_screen.dart';

class ClientDetailsScreen extends StatelessWidget {
  const ClientDetailsScreen({super.key, required this.clientId});

  final String clientId;

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.read<DebtStore>();
    final List<Client> clients = context.select<DebtStore, List<Client>>(
      (DebtStore s) => s.clients,
    );
    final Client? client = clients
        .where((Client c) => c.id == clientId)
        .firstOrNull;
    if (client == null) {
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: AppErrorState(
          title: 'العميل غير موجود',
          details: 'تعذر العثور على العميل المطلوب، ربما تم حذفه.',
          onRetry: () => Navigator.of(context).maybePop(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: CustomScrollView(
        slivers: <Widget>[
          _buildSliverAppBar(context, store, client),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: <Widget>[
                  _ClientHeader(client: client),
                  const SizedBox(height: 10),
                  _MetricsRow(client: client),
                  const SizedBox(height: 10),
                  _ActionsRow(client: client, store: store, context: context),
                  const SizedBox(height: 10),
                  _DebtsList(client: client, store: store),
                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSliverAppBar(
    BuildContext context,
    DebtStore store,
    Client client,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return SliverAppBar(
      expandedHeight: 0,
      pinned: true,
      backgroundColor: scheme.surface,
      leading: IconButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          Navigator.pop(context);
        },
        icon: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            Icons.arrow_forward_ios_rounded,
            color: scheme.onSurface,
            size: 18,
          ),
        ),
      ),
      title: Text(
        client.name,
        style: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w800,
          fontSize: 18,
        ),
      ),
      centerTitle: true,
      actions: <Widget>[
        IconButton(
          onPressed: () {
            HapticFeedback.lightImpact();
            Navigator.of(context).push(
              PageRouteBuilder(
                pageBuilder:
                    (
                      BuildContext context,
                      Animation<double> animation,
                      Animation<double> secondaryAnimation,
                    ) => AddClientScreen(editingClient: client),
                transitionsBuilder:
                    (
                      BuildContext context,
                      Animation<double> transitionAnimation,
                      Animation<double> secondaryAnimation,
                      Widget child,
                    ) {
                      return SlideTransition(
                        position:
                            Tween<Offset>(
                              begin: const Offset(0, 1),
                              end: Offset.zero,
                            ).animate(
                              CurvedAnimation(
                                parent: transitionAnimation,
                                curve: Curves.easeOutCubic,
                              ),
                            ),
                        child: child,
                      );
                    },
                transitionDuration: const Duration(milliseconds: 400),
              ),
            );
          },
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.royalBlue.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.edit_outlined,
              color: AppTheme.royalBlue,
              size: 20,
            ),
          ),
        ),
        IconButton(
          onPressed: () => _showDeleteDialog(context, store, client),
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppTheme.danger.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.delete_outline_rounded,
              color: AppTheme.danger,
              size: 20,
            ),
          ),
        ),
        const SizedBox(width: 8),
      ],
    );
  }

  Future<void> _showDeleteDialog(
    BuildContext context,
    DebtStore store,
    Client client,
  ) async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    HapticFeedback.mediumImpact();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.delete_rounded, color: AppTheme.danger),
            ),
            const SizedBox(width: 12),
            Text(
              'حذف العميل',
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'هل أنت متأكد من حذف العميل "${client.name}"؟',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Text(
              'سيتم حذف جميع البيانات المرتبطة بالعميل نهائياً.',
              style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'إلغاء',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await store.deleteClient(client.id);
      if (context.mounted) {
        Navigator.pop(context);
        HapticFeedback.heavyImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: <Widget>[
                Icon(Icons.check_circle_rounded, color: Colors.white),
                SizedBox(width: 8),
                Text('تم حذف العميل'),
              ],
            ),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }
}

class _ClientHeader extends StatelessWidget {
  const _ClientHeader({required this.client});

  final Client client;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: gradients.primary,
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: gradients.primary.colors.first.withValues(alpha: 0.4),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(
                    _avatarChar(client.name),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      client.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.phone_android_rounded,
                          color: Colors.white.withValues(alpha: 0.8),
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            client.phone,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 14,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.menu_book_rounded,
                          color: Colors.white.withValues(alpha: 0.8),
                          size: 16,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'دفتر ${client.ledgerNumber} / صفحة ${client.pageNumber}',
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.8),
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  _getStatusLabel(client),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Column(
              children: <Widget>[
                currencyText(
                  client.outstandingDebt,
                  symbolSize: 22,
                  symbolColor: Colors.white,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: 36,
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  'المتبقي',
                  style: TextStyle(color: Colors.white70, fontSize: 16),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _avatarChar(String name) {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.substring(0, 1);
  }

  String _getStatusLabel(Client client) {
    if (client.outstandingDebt <= 0) return 'مسدد';
    if (client.paidDebt > 0) return 'جزئي';
    return 'متبقي';
  }
}

class _MetricsRow extends StatelessWidget {
  const _MetricsRow({required this.client});

  final Client client;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _MetricItem(
            title: 'الإجمالي',
            value: client.totalDebt,
            color: AppTheme.royalBlue,
            icon: Icons.account_balance_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MetricItem(
            title: 'المدفوع',
            value: client.paidDebt,
            color: AppTheme.modernGreen,
            icon: Icons.check_circle_rounded,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _MetricItem(
            title: 'المتبقي',
            value: client.outstandingDebt,
            color: AppTheme.danger,
            icon: Icons.pending_actions_rounded,
          ),
        ),
      ],
    );
  }
}

class _MetricItem extends StatelessWidget {
  const _MetricItem({
    required this.title,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String title;
  final double value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.2)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: color, size: 22),
          ),
          const SizedBox(height: 10),
          currencyText(
            value,
            symbolSize: 12,
            symbolColor: color,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionsRow extends StatelessWidget {
  const _ActionsRow({
    required this.client,
    required this.store,
    required this.context,
  });

  final Client client;
  final DebtStore store;
  final BuildContext context;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: <Widget>[
        _ActionButton(
          label: 'إضافة دين',
          icon: Icons.add_circle_outline_rounded,
          gradient: gradients.primary,
          onTap: () => _showAddDebtDialog(context),
        ),
        _ActionButton(
          label: 'تعديل',
          icon: Icons.edit_note_rounded,
          gradient: gradients.secondary,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => AddClientScreen(editingClient: client),
            ),
          ),
        ),
        _ActionButton(
          label: 'PDF',
          icon: Icons.picture_as_pdf_outlined,
          gradient: gradients.overdueStatus,
          onTap: () => _exportPdf(context),
        ),
        _ActionButton(
          label: 'واتساب',
          icon: Icons.share_outlined,
          gradient: gradients.paidStatus,
          onTap: () => _shareWhatsApp(context),
        ),
        _ActionButton(
          label: 'كشف صورة',
          icon: Icons.image_outlined,
          gradient: const LinearGradient(
            colors: <Color>[Color(0xFF0B7656), Color(0xFF168A73)],
          ),
          onTap: () => _shareStatementImage(context),
        ),
      ],
    );
  }

  Future<void> _exportPdf(BuildContext context) async {
    HapticFeedback.mediumImpact();
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const CircularProgressIndicator(),
              const SizedBox(height: 10),
              Text(
                'جاري إنشاء PDF...',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    try {
      final File pdfFile = await store.createClientPdf(client);
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
      }
      if (await pdfFile.exists()) {
        await SharePlus.instance.share(
          ShareParams(
            files: <XFile>[XFile(pdfFile.path)],
            subject: 'كشف مديونية - ${client.name}',
            text: 'كشف مديونية ${client.name}',
          ),
        );
      } else if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('تعذر إنشاء ملف PDF')));
      }
    } catch (e) {
      if (context.mounted) {
        Navigator.of(context, rootNavigator: true).pop();
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('فشل إنشاء/مشاركة PDF: $e')));
      }
    }
  }

  /// كشف حساب كصورة PNG أنيقة تُشارك (واتساب وغيره) مع نص مرافق قصير.
  Future<void> _shareStatementImage(BuildContext context) async {
    HapticFeedback.lightImpact();
    try {
      final bytes = await buildClientStatementPng(
        client: client,
        shopName: store.shopSettings.name,
      );
      final Directory dir = await getTemporaryDirectory();
      final File file = File(
        '${dir.path}/statement_${client.id}_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(file.path, mimeType: 'image/png')],
          subject: 'كشف مديونية - ${client.name}',
          text: 'كشف مديونية ${client.name} — ${store.shopSettings.name}',
        ),
      );
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تعذّر إنشاء كشف الصورة، حاول مرة أخرى'),
          ),
        );
      }
    }
  }

  Future<void> _shareWhatsApp(BuildContext context) async {
    HapticFeedback.lightImpact();
    final String message = _buildWhatsAppStatement();
    await SharePlus.instance.share(
      ShareParams(text: message, subject: 'كشف مديونية - ${client.name}'),
    );
  }

  String _buildWhatsAppStatement() {
    final DateFormat dateFormat = DateFormat('yyyy/MM/dd');
    final List<DebtEntry> debts = List<DebtEntry>.from(client.debts)
      ..sort((DebtEntry a, DebtEntry b) => a.dueDate.compareTo(b.dueDate));

    final StringBuffer buffer = StringBuffer()
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('📘 *كشف مديونية عميل*')
      ..writeln('👤 *الاسم:* ${client.name}')
      ..writeln('📱 *الهاتف:* ${client.phone}')
      ..writeln('📚 *دفتر/صفحة:* ${client.ledgerNumber}/${client.pageNumber}')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('🔵 *الإجمالي:* ${formatCurrencyInt(client.totalDebt)}')
      ..writeln('🟢 *المدفوع:* ${formatCurrencyInt(client.paidDebt)}')
      ..writeln('🔴 *المتبقي:* ${formatCurrencyInt(client.outstandingDebt)}')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('🧾 *تفاصيل الديون:*');

    if (debts.isEmpty) {
      buffer.writeln('— لا توجد ديون حالياً');
    } else {
      for (int i = 0; i < debts.length; i++) {
        final DebtEntry debt = debts[i];
        final String statusIcon = debt.isPaid ? '✅' : '🔔';
        final String statusText = debt.isPaid ? 'مسدد' : 'متبقي';
        buffer
          ..writeln('')
          ..writeln('• *${i + 1}) ${debt.description}*')
          ..writeln('   $statusIcon الحالة: _${statusText}_')
          ..writeln('   💰 المبلغ: ${formatCurrencyInt(debt.amount)}')
          ..writeln('   📅 الاستحقاق: ${dateFormat.format(debt.dueDate)}');
      }
    }

    buffer
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('🤝 شكراً لتعاونكم');

    return buffer.toString();
  }

  void _showAddDebtDialog(BuildContext context) {
    final TextEditingController descController = TextEditingController();
    final TextEditingController amountController = TextEditingController();
    DateTime dueDate = client.deliveryDate;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext dialogContext) {
        final ColorScheme scheme = Theme.of(dialogContext).colorScheme;
        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(dialogContext).viewInsets.bottom,
          ),
          decoration: BoxDecoration(
            color: scheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: scheme.outline.withValues(alpha: 0.45),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: <Widget>[
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: AppTheme.primaryGradient,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.add_card_rounded,
                          color: Colors.white,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        'إضافة دين جديد',
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontWeight: FontWeight.w800,
                          fontSize: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  _BottomSheetTextField(
                    controller: descController,
                    label: 'وصف الدين',
                    icon: Icons.notes_rounded,
                    color: AppTheme.indigo,
                  ),
                  const SizedBox(height: 10),
                  _BottomSheetTextField(
                    controller: amountController,
                    label: 'المبلغ',
                    icon: Icons.payments_outlined,
                    color: const Color(0xFF00C853),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GestureDetector(
                    onTap: () async {
                      final DateTime? picked = await showDatePicker(
                        context: dialogContext,
                        initialDate: dueDate,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        builder: (BuildContext context, Widget? child) {
                          return Theme(
                            data: Theme.of(context).copyWith(
                              colorScheme: ColorScheme.light(
                                primary: AppTheme.indigo,
                                onPrimary: Colors.white,
                                surface: Theme.of(context).colorScheme.surface,
                                onSurface: Theme.of(
                                  context,
                                ).colorScheme.onSurface,
                              ),
                            ),
                            child: child ?? const SizedBox.shrink(),
                          );
                        },
                      );
                      if (picked != null) {
                        dueDate = picked;
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: scheme.outline.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppTheme.warningOrange.withValues(
                                alpha: 0.16,
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.calendar_month_rounded,
                              color: AppTheme.warningOrange,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  'تاريخ السداد',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 11,
                                  ),
                                ),
                                Text(
                                  DateFormat('yyyy/MM/dd').format(dueDate),
                                  style: TextStyle(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.edit_calendar_rounded,
                            color: scheme.onSurfaceVariant,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  GestureDetector(
                    onTap: () async {
                      final DebtEntry debt = DebtEntry(
                        id: DateTime.now().microsecondsSinceEpoch.toString(),
                        description: descController.text.trim().isEmpty
                            ? 'دين جديد'
                            : descController.text.trim(),
                        amount:
                            double.tryParse(amountController.text.trim()) ?? 0,
                        createdAt: DateTime.now(),
                        dueDate: dueDate,
                      );
                      await store.addDebt(client.id, debt);
                      await NotificationService.instance.scheduleDebtReminder(
                        debtId: debt.id,
                        clientName: client.name,
                        dueDate: debt.dueDate,
                        amount: debt.amount,
                      );
                      HapticFeedback.mediumImpact();
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext);
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(
                            content: const Row(
                              children: <Widget>[
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: Colors.white,
                                ),
                                SizedBox(width: 8),
                                Text('تم إضافة الدين بنجاح'),
                              ],
                            ),
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            backgroundColor: AppTheme.modernGreen,
                          ),
                        );
                      }
                    },
                    child: Container(
                      height: 56,
                      decoration: BoxDecoration(
                        gradient: AppTheme.primaryGradient,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppTheme.indigo.withValues(alpha: 0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: const Center(
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.save_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                            SizedBox(width: 10),
                            Text(
                              'حفظ',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BottomSheetTextField extends StatelessWidget {
  const _BottomSheetTextField({
    required this.controller,
    required this.label,
    required this.icon,
    required this.color,
    this.keyboardType,
  });

  final TextEditingController controller;
  final String label;
  final IconData icon;
  final Color color;
  final TextInputType? keyboardType;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.45)),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: TextStyle(color: scheme.onSurface),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Padding(
            padding: const EdgeInsets.all(14),
            child: Icon(icon, color: color),
          ),
          filled: true,
          fillColor: Colors.transparent,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: color, width: 2),
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final LinearGradient gradient;
  final VoidCallback onTap;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: 0.95,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => _controller.forward(),
      onTapUp: (_) => _controller.reverse(),
      onTapCancel: () => _controller.reverse(),
      onTap: () {
        HapticFeedback.lightImpact();
        widget.onTap();
      },
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
          decoration: BoxDecoration(
            gradient: widget.gradient,
            borderRadius: BorderRadius.circular(18),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: widget.gradient.colors.first.withValues(alpha: 0.4),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(widget.icon, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              Text(
                widget.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebtsList extends StatefulWidget {
  const _DebtsList({required this.client, required this.store});

  final Client client;
  final DebtStore store;

  @override
  State<_DebtsList> createState() => _DebtsListState();
}

class _DebtsListState extends State<_DebtsList> {
  _DebtFilter _filter = _DebtFilter.all;

  List<DebtEntry> _filteredDebts(List<DebtEntry> debts) {
    final DateTime now = DateTime.now();
    switch (_filter) {
      case _DebtFilter.paid:
        return debts.where((DebtEntry d) => d.isPaid).toList();
      case _DebtFilter.unpaid:
        return debts.where((DebtEntry d) => !d.isPaid).toList();
      case _DebtFilter.overdue:
        return debts
            .where((DebtEntry d) => !d.isPaid && d.dueDate.isBefore(now))
            .toList();
      case _DebtFilter.all:
        return debts;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    final List<DebtEntry> visibleDebts = _filteredDebts(widget.client.debts);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: gradients.primary,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Icon(
                Icons.receipt_long_rounded,
                color: Colors.white,
                size: 22,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'قائمة الديون (${widget.client.debts.length})',
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            _DebtFilterChip(
              label: 'الكل',
              selected: _filter == _DebtFilter.all,
              onTap: () => setState(() => _filter = _DebtFilter.all),
            ),
            _DebtFilterChip(
              label: 'غير مسدد',
              selected: _filter == _DebtFilter.unpaid,
              onTap: () => setState(() => _filter = _DebtFilter.unpaid),
            ),
            _DebtFilterChip(
              label: 'مسدد',
              selected: _filter == _DebtFilter.paid,
              onTap: () => setState(() => _filter = _DebtFilter.paid),
            ),
            _DebtFilterChip(
              label: 'متأخر',
              selected: _filter == _DebtFilter.overdue,
              onTap: () => setState(() => _filter = _DebtFilter.overdue),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (visibleDebts.isEmpty)
          Container(
            padding: const EdgeInsets.all(32),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.outline.withValues(alpha: 0.1)),
            ),
            child: Center(
              child: Column(
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.receipt_long_outlined,
                      size: 36,
                      color: scheme.primary.withValues(alpha: 0.6),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'لا توجد عناصر مطابقة للفلتر',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          ListView.builder(
            itemCount: visibleDebts.length,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemBuilder: (BuildContext context, int index) {
              return _DebtItem(
                clientId: widget.client.id,
                debt: visibleDebts[index],
                index: index,
                store: widget.store,
              );
            },
          ),
      ],
    );
  }
}

enum _DebtFilter { all, paid, unpaid, overdue }

class _DebtFilterChip extends StatelessWidget {
  const _DebtFilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          gradient: selected ? gradients.primary : null,
          color: selected ? null : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected
                ? Colors.transparent
                : scheme.outline.withValues(alpha: 0.25),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 12,
            color: selected ? Colors.white : scheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _DebtItem extends StatefulWidget {
  const _DebtItem({
    required this.clientId,
    required this.debt,
    required this.index,
    required this.store,
  });

  final String clientId;
  final DebtEntry debt;
  final int index;
  final DebtStore store;

  @override
  State<_DebtItem> createState() => _DebtItemState();
}

class _DebtItemState extends State<_DebtItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: 300 + (widget.index * 50).clamp(0, 200)),
    );
    _scaleAnimation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    Future<void>.delayed(Duration(milliseconds: widget.index * 80), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color statusColor = widget.debt.isPaid
        ? AppTheme.modernGreen
        : AppTheme.danger;

    return ScaleTransition(
      scale: _scaleAnimation,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: <Color>[
              statusColor.withValues(alpha: 0.08),
              scheme.surface,
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: statusColor.withValues(alpha: 0.2)),
        ),
        child: Column(
          children: <Widget>[
            Row(
              children: <Widget>[
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    gradient: widget.debt.isPaid
                        ? const LinearGradient(
                            colors: <Color>[
                              AppTheme.modernGreen,
                              Color(0xFF22C55E),
                            ],
                          )
                        : null,
                    color: widget.debt.isPaid ? null : Colors.transparent,
                    borderRadius: BorderRadius.circular(10),
                    border: widget.debt.isPaid
                        ? null
                        : Border.all(
                            color: scheme.onSurfaceVariant.withValues(
                              alpha: 0.5,
                            ),
                            width: 2,
                          ),
                    boxShadow: widget.debt.isPaid
                        ? <BoxShadow>[
                            BoxShadow(
                              color: AppTheme.modernGreen.withValues(
                                alpha: 0.3,
                              ),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: widget.debt.isPaid
                      ? const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 20,
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.debt.description,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: widget.debt.isPaid
                              ? scheme.onSurfaceVariant
                              : scheme.onSurface,
                          decoration: widget.debt.isPaid
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: scheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'الاستحقاق: ${DateFormat('yyyy/MM/dd').format(widget.debt.dueDate)}',
                            style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: 12,
                              decoration: widget.debt.isPaid
                                  ? TextDecoration.lineThrough
                                  : null,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                currencyText(
                  widget.debt.amount,
                  symbolSize: 12,
                  symbolColor: statusColor,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: statusColor,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                if (!widget.debt.isPaid)
                  GestureDetector(
                    onTap: () => _showPayConfirmation(context),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.modernGreen.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppTheme.modernGreen.withValues(alpha: 0.3),
                        ),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.check_circle_rounded,
                            color: AppTheme.modernGreen,
                            size: 16,
                          ),
                          SizedBox(width: 4),
                          Text(
                            'تسديد',
                            style: TextStyle(
                              color: AppTheme.modernGreen,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _showDeleteConfirmation(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppTheme.danger.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppTheme.danger.withValues(alpha: 0.3),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        Icon(
                          Icons.delete_rounded,
                          color: AppTheme.danger,
                          size: 16,
                        ),
                        SizedBox(width: 4),
                        Text(
                          'حذف',
                          style: TextStyle(
                            color: AppTheme.danger,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showPayConfirmation(BuildContext context) async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    HapticFeedback.lightImpact();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.modernGreen.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.check_circle_rounded,
                color: AppTheme.modernGreen,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              'تسديد الدين',
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'هل تريد تسديد هذا الدين؟',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'المبلغ:',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  currencyText(
                    widget.debt.amount,
                    symbolSize: 12,
                    symbolColor: AppTheme.danger,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 14,
                      color: AppTheme.danger,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'إلغاء',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.modernGreen,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('تسديد'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      HapticFeedback.mediumImpact();
      await widget.store.toggleDebtPaid(
        clientId: widget.clientId,
        debtId: widget.debt.id,
        isPaid: true,
      );
    }
  }

  Future<void> _showDeleteConfirmation(BuildContext context) async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    HapticFeedback.lightImpact();
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppTheme.danger.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.delete_rounded, color: AppTheme.danger),
            ),
            const SizedBox(width: 10),
            Text(
              'حذف الدين',
              style: TextStyle(
                color: scheme.onSurface,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'هل تريد حذف هذا الدين؟',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'الوصف: ${widget.debt.description}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'المبلغ:',
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontSize: 12,
                        ),
                      ),
                      currencyText(
                        widget.debt.amount,
                        symbolSize: 10,
                        symbolColor: AppTheme.danger,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: AppTheme.danger,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'لا يمكن التراجع عن هذه العملية',
              style: TextStyle(
                color: AppTheme.danger,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(
              'إلغاء',
              style: TextStyle(color: scheme.onSurfaceVariant),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.danger,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      HapticFeedback.heavyImpact();
      await widget.store.deleteDebt(
        clientId: widget.clientId,
        debtId: widget.debt.id,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: <Widget>[
                Icon(Icons.check_circle_rounded, color: Colors.white),
                SizedBox(width: 8),
                Text('تم حذف الدين'),
              ],
            ),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            backgroundColor: AppTheme.danger,
          ),
        );
      }
    }
  }
}
