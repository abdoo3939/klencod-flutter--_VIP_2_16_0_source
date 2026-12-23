import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../common/state_widgets.dart';

class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen>
    with SingleTickerProviderStateMixin {
  String _status = 'جاهز للنسخ الاحتياطي';
  bool _loading = false;
  late final AnimationController _successController;
  late final Animation<double> _successAnimation;

  @override
  void initState() {
    super.initState();
    _successController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _successAnimation = CurvedAnimation(
      parent: _successController,
      curve: Curves.elasticOut,
    );
  }

  @override
  void dispose() {
    _successController.dispose();
    super.dispose();
  }

  void _showSuccess() {
    _successController.forward().then((_) {
      Future<void>.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) _successController.reverse();
      });
    });
  }

  void _setStatus(String s) {
    if (mounted) setState(() => _status = s);
  }

  void _setLoading(bool v) {
    if (mounted) setState(() => _loading = v);
  }

  // ─── حفظ ملف في مجلد يختاره المستخدم ───────────────────────
  Future<void> _saveToFolder(
    File src,
    String suggestedName, {
    bool markExternal = false,
  }) async {
    try {
      final String? outputPath = await FilePicker.platform.saveFile(
        dialogTitle: 'اختر مجلد الحفظ',
        fileName: suggestedName,
        bytes: await src.readAsBytes(),
      );
      if (outputPath != null) {
        if (markExternal && mounted) {
          await context.read<DebtStore>().markExternalBackup();
        }
        _setStatus('تم الحفظ في: $outputPath');
        _showSuccess();
      } else {
        _setStatus('تم إلغاء الحفظ');
      }
    } catch (_) {
      // fallback – share sheet if FilePicker save not supported
      await SharePlus.instance.share(
        ShareParams(
          files: <XFile>[XFile(src.path)],
          text: 'نسخة احتياطية – $suggestedName',
        ),
      );
      if (markExternal && mounted) {
        await context.read<DebtStore>().markExternalBackup();
      }
      _setStatus('تمت المشاركة بنجاح');
      _showSuccess();
    }
  }

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_forward_ios_rounded, color: scheme.onSurface),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'النسخ الاحتياطي',
          style: TextStyle(
            color: scheme.onSurface,
            fontWeight: FontWeight.w800,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: <Widget>[
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _HeaderSection(),
                const SizedBox(height: 10),
                _BackupStatusCard(
                  lastAutoBackupAt: store.lastAutoBackupAt,
                  lastExternalBackupAt: store.lastExternalBackupAt,
                  needsReminder: store.needsExternalBackupReminder,
                  loading: _loading,
                  onAutoBackupNow: () async {
                    _setLoading(true);
                    _setStatus('جاري النسخ التلقائي المحلي...');
                    try {
                      final File? file = await store.maybeRunAutoBackup(
                        force: true,
                      );
                      if (file != null) {
                        _setStatus('تم النسخ التلقائي المحلي بنجاح ✓');
                        _showSuccess();
                      } else {
                        _setStatus('فشل النسخ التلقائي المحلي');
                      }
                    } catch (_) {
                      _setStatus('فشل النسخ التلقائي المحلي');
                    }
                    _setLoading(false);
                  },
                ),
                const SizedBox(height: 24),

                // ── القسم المحلي ──
                _SectionTitle(
                  label: 'النسخ الاحتياطي المحلي',
                  icon: Icons.phone_android_rounded,
                  gradient: gradients.primary,
                ),
                const SizedBox(height: 10),

                _ActionCard(
                  icon: Icons.save_alt_rounded,
                  title: 'حفظ نسخة JSON',
                  subtitle: 'احفظ ملف نسخة احتياطية في أي مجلد على جهازك.',
                  gradient: gradients.primary,
                  loading: _loading,
                  onTap: () async {
                    _setLoading(true);
                    _setStatus('جاري إنشاء النسخة...');
                    try {
                      final File file = await store.createLocalBackupJsonFile();
                      await _saveToFolder(
                        file,
                        'debt_backup.json',
                        markExternal: true,
                      );
                    } catch (_) {
                      _setStatus('فشل إنشاء النسخة');
                    }
                    _setLoading(false);
                  },
                ),
                const SizedBox(height: 10),

                _ActionCard(
                  icon: Icons.table_chart_rounded,
                  title: 'حفظ كـ Excel (CSV)',
                  subtitle: 'احفظ ملف CSV متوافق مع Excel في أي مجلد.',
                  gradient: gradients.clients,
                  loading: _loading,
                  onTap: () async {
                    _setLoading(true);
                    _setStatus('جاري إنشاء ملف CSV...');
                    try {
                      final File file = await store.createCsvExportFile();
                      await _saveToFolder(file, 'debt_export.csv');
                    } catch (_) {
                      _setStatus('فشل تصدير CSV');
                    }
                    _setLoading(false);
                  },
                ),
                const SizedBox(height: 10),

                _ActionCard(
                  icon: Icons.upload_file_rounded,
                  title: 'استعادة من ملف JSON',
                  subtitle: 'اختر ملف JSON من جهازك لاستعادة بياناتك.',
                  gradient: gradients.addClient,
                  loading: _loading,
                  onTap: () async {
                    final bool? confirm = await _confirmRestore(context);
                    if (confirm != true) return;
                    _setLoading(true);
                    _setStatus('جاري استيراد البيانات...');
                    try {
                      await store.importJsonFromPicker();
                      _setStatus('تمت الاستعادة من الملف بنجاح ✓');
                      _showSuccess();
                    } catch (_) {
                      _setStatus('فشل الاستعادة – تحقق من صيغة الملف');
                    }
                    _setLoading(false);
                  },
                ),

                const SizedBox(height: 24),
                _buildStatusCard(),
                const SizedBox(height: 100),
              ],
            ),
          ),
          AnimatedBuilder(
            animation: _successAnimation,
            builder: (BuildContext context, Widget? _) {
              if (_successAnimation.value == 0) return const SizedBox.shrink();
              return Positioned(
                bottom: 100 * _successAnimation.value,
                left: 0,
                right: 0,
                child: Center(
                  child: Transform.scale(
                    scale: _successAnimation.value,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 24,
                        vertical: 16,
                      ),
                      decoration: BoxDecoration(
                        gradient: gradients.paidStatus,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppTheme.modernGreen.withValues(alpha: 0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.check_circle_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'تم بنجاح!',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Future<bool?> _confirmRestore(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return showDialog<bool>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: <Widget>[
            Icon(Icons.warning_amber_rounded, color: AppTheme.warningOrange),
            SizedBox(width: 10),
            Text(
              'تأكيد الاستعادة',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: const Text(
          'سيتم استبدال جميع البيانات الحالية بالنسخة المستعادة.\nهل تريد المتابعة؟',
          style: TextStyle(height: 1.5),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.warningOrange,
            ),
            child: const Text('نعم، استعادة'),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusCard() {
    final String trimmed = _status.trim();
    final bool isLoading = _loading || trimmed.startsWith('جاري');
    final bool isError = trimmed.contains('فشل') || trimmed.contains('خطأ');

    if (isLoading) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: Theme.of(context).colorScheme.outline.withValues(alpha: 0.1),
          ),
        ),
        child: AppLoadingState(message: trimmed),
      );
    }

    if (isError) {
      return AppErrorState(title: 'تعذر تنفيذ العملية', details: trimmed);
    }

    return _StatusCard(status: trimmed);
  }
}

// ─── Helper Widgets ──────────────────────────────────────────────────────────

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.label,
    required this.icon,
    required this.gradient,
  });

  final String label;
  final IconData icon;
  final LinearGradient gradient;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
        const SizedBox(width: 10),
        Text(
          label,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ],
    );
  }
}

class _HeaderSection extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: gradients.backup,
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: gradients.backup.colors.first.withValues(alpha: 0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.backup_rounded,
              color: Colors.white,
              size: 36,
            ),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'النسخ الاحتياطي',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 20,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'احفظ بياناتك محليًا أو في السحابة واستعدها في أي وقت',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionCard extends StatefulWidget {
  const _ActionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.loading,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final LinearGradient gradient;
  final bool loading;
  final VoidCallback onTap;

  @override
  State<_ActionCard> createState() => _ActionCardState();
}

class _ActionCardState extends State<_ActionCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scale = Tween<double>(
      begin: 1.0,
      end: 0.97,
    ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return GestureDetector(
      onTapDown: widget.loading ? null : (_) => _ctrl.forward(),
      onTapUp: widget.loading ? null : (_) => _ctrl.reverse(),
      onTapCancel: widget.loading ? null : () => _ctrl.reverse(),
      onTap: widget.loading
          ? null
          : () {
              HapticFeedback.mediumImpact();
              widget.onTap();
            },
      child: AnimatedBuilder(
        animation: _scale,
        builder: (_, Widget? child) =>
            Transform.scale(scale: _scale.value, child: child),
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: widget.loading ? 0.7 : 1.0,
          child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: scheme.outline.withValues(alpha: 0.1)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: widget.gradient.colors.first.withValues(alpha: 0.1),
                  blurRadius: 14,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: <Widget>[
                Container(
                  padding: const EdgeInsets.all(13),
                  decoration: BoxDecoration(
                    gradient: widget.gradient,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: widget.gradient.colors.first.withValues(
                          alpha: 0.3,
                        ),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: widget.loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : Icon(widget.icon, color: Colors.white, size: 24),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        widget.title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: scheme.onSurface,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        widget.subtitle,
                        style: TextStyle(
                          color: scheme.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_left_rounded,
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({required this.status});

  final String status;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: gradients.primary.colors.first.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.info_outline_rounded,
              color: gradients.primary.colors.first,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'الحالة',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  status,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: scheme.onSurface,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// حالة النسخ (v2.8.0): آخر نسخ تلقائي محلي وآخر نسخ خارجي،
/// وتذكير عند الحاجة لنسخة خارجية، وزر نسخ تلقائي فوري.
class _BackupStatusCard extends StatelessWidget {
  const _BackupStatusCard({
    required this.lastAutoBackupAt,
    required this.lastExternalBackupAt,
    required this.needsReminder,
    required this.loading,
    required this.onAutoBackupNow,
  });

  final DateTime? lastAutoBackupAt;
  final DateTime? lastExternalBackupAt;
  final bool needsReminder;
  final bool loading;
  final VoidCallback onAutoBackupNow;

  String _fmt(DateTime? value) {
    if (value == null) return 'لا يوجد بعد';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${value.year}/${two(value.month)}/${two(value.day)} '
        '${two(value.hour)}:${two(value.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: AppTheme.goldBright.withValues(alpha: 0.65),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _row(
            context,
            Icons.history_rounded,
            AppTheme.emeraldRich,
            'آخر نسخ تلقائي محلي',
            _fmt(lastAutoBackupAt),
          ),
          const SizedBox(height: 10),
          _row(
            context,
            Icons.cloud_done_rounded,
            const Color(0xFF2563EB),
            'آخر نسخ خارجي',
            _fmt(lastExternalBackupAt),
          ),
          if (needsReminder) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppTheme.amber.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppTheme.amber.withValues(alpha: 0.55),
                ),
              ),
              child: const Row(
                children: <Widget>[
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Color(0xFFB45309),
                    size: 20,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'مرّ وقت على آخر نسخة خارجية — احفظ نسخة JSON خارج الجهاز لحماية بياناتك.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 10),
          FilledButton.icon(
            onPressed: loading ? null : onAutoBackupNow,
            icon: const Icon(Icons.autorenew_rounded, size: 18),
            label: const Text(
              'نسخ تلقائي الآن',
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w900),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: AppTheme.emeraldRich,
              foregroundColor: Colors.white,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(
                  color: AppTheme.goldBright.withValues(alpha: 0.85),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(
    BuildContext context,
    IconData icon,
    Color color,
    String label,
    String value,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(9),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: scheme.onSurface,
            fontSize: 13,
            fontWeight: FontWeight.w900,
          ),
        ),
      ],
    );
  }
}
