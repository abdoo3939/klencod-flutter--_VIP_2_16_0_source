import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:share_plus/share_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../../core/services/error_log.dart';
import '../../core/services/notification_service.dart';
import '../backup/backup_screen.dart';
import '../common/premium_widgets.dart';
import '../messages/bulk_reminders_screen.dart';
import '../shop/shop_zatca_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, this.onDrawerTap, this.topSpacer});

  final VoidCallback? onDrawerTap;
  final Widget? topSpacer;

  @override
  Widget build(BuildContext context) {
    final DebtStore store = context.watch<DebtStore>();
    final User? user = store.currentUser;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return SafeArea(
      child: Container(
        color: Theme.of(context).scaffoldBackgroundColor,
        child: SingleChildScrollView(
          // v2.13.0: أقسام أعرض وأقصر مثل الرئيسية المرتبة.
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              topSpacer ?? const SizedBox(height: 8),
              FadeSlideIn(
                index: 0,
                child: _ProfileCard(user: user, gradients: gradients),
              ),
              const SizedBox(height: 10),
              _SettingsSection(
                title: 'الحساب',
                index: 1,
                icon: Icons.person_rounded,
                gradient: gradients.primary,
                children: <Widget>[
                  _SettingsTile(
                    icon: Icons.person_outline_rounded,
                    title: 'تعديل الملف الشخصي',
                    subtitle: 'تغيير الاسم وبيانات الحساب',
                    gradient: gradients.primary,
                    onTap: () =>
                        _showAccountInfoDialog(context, store, user, gradients),
                  ),
                  _SettingsTile(
                    icon: Icons.photo_camera_rounded,
                    title: 'صورة الملف الشخصي',
                    subtitle: 'تغيير صورة الحساب',
                    gradient: gradients.clients,
                    onTap: () =>
                        _showProfileImageDialog(context, store, gradients),
                  ),
                  _SettingsTile(
                    icon: Icons.notifications_active_rounded,
                    title: 'الإشعارات الذكية',
                    subtitle: store.notificationsEnabled
                        ? 'مفعلة - تذكير ${store.reminderHour}:00'
                        : 'متوقفة',
                    gradient: gradients.reports,
                    onTap: () =>
                        _showNotificationSettingsDialog(context, store),
                  ),
                  _SettingsTile(
                    icon: Icons.lock_rounded,
                    title: 'الأمان',
                    subtitle: store.lockEnabled
                        ? 'القفل مفعّل'
                        : 'القفل غير مفعّل',
                    trailing: Switch(
                      value: store.lockEnabled,
                      onChanged: (bool value) =>
                          _showLockDialog(context, store),
                      activeThumbColor: scheme.primary,
                    ),
                    gradient: gradients.secondary,
                    onTap: () => _showLockDialog(context, store),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _SettingsSection(
                title: 'المحل والمبيعات',
                index: 2,
                icon: Icons.storefront_rounded,
                gradient: gradients.reports,
                children: <Widget>[
                  _SettingsTile(
                    icon: Icons.storefront_rounded,
                    title: 'اسم المحل أعلى الشاشة',
                    subtitle: store.shopSettings.name.trim().isEmpty
                        ? 'اضغط لكتابة الاسم الظاهر أعلى الصفحة الرئيسية'
                        : store.shopSettings.name.trim(),
                    gradient: gradients.primary,
                    onTap: () => _showShopNameDialog(context, store),
                  ),
                  _SettingsTile(
                    icon: Icons.receipt_long_rounded,
                    title: 'إعدادات المحل والربط مع الهيئة',
                    subtitle: store.zatcaConfig?.isLinked == true
                        ? 'مربوط مع ZATCA (${store.zatcaConfig!.envLabelAr}) • ترويسة الفاتورة'
                        : 'اسم المحل والرقم الضريبي وربط ZATCA المرحلة الثانية',
                    gradient: gradients.reports,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => const ShopZatcaScreen(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _SettingsSection(
                title: 'البيانات والنسخ الاحتياطي',
                index: 3,
                icon: Icons.cloud_sync_rounded,
                gradient: gradients.backup,
                children: <Widget>[
                  _SettingsTile(
                    icon: Icons.cloud_upload_rounded,
                    title: 'نسخ احتياطي',
                    subtitle: 'حفظ نسخة من بياناتك',
                    gradient: gradients.primary,
                    onTap: () => _navigateToBackup(context),
                  ),
                  _SettingsTile(
                    icon: Icons.cloud_download_rounded,
                    title: 'استعادة البيانات',
                    subtitle: 'استعادة نسخة سابقة',
                    gradient: gradients.secondary,
                    onTap: () => _navigateToBackup(context),
                  ),
                  _SettingsTile(
                    icon: Icons.sms_rounded,
                    title: 'رسائل المديونيات',
                    subtitle: 'إرسال تذكيرات حسب حالة العميل',
                    gradient: gradients.reports,
                    onTap: () => _navigateToBulkReminders(context),
                  ),
                  _SettingsTile(
                    icon: Icons.edit_note_rounded,
                    title: 'نص رسالة التذكير',
                    subtitle: 'تخصيص قالب الرسالة قبل خاتمة التسديد',
                    gradient: gradients.clients,
                    onTap: () =>
                        _showReminderMessageTemplateDialog(context, store),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _AppearanceSection(store: store, gradients: gradients),
              const SizedBox(height: 10),
              _SettingsSection(
                title: 'عام',
                index: 5,
                icon: Icons.info_rounded,
                gradient: gradients.clients,
                children: <Widget>[
                  _SettingsTile(
                    icon: Icons.info_outline_rounded,
                    title: 'عن التطبيق',
                    subtitle: 'الإصدار 2.16.0',
                    gradient: gradients.primary,
                    onTap: () => _showAboutDialog(context),
                  ),
                  _SettingsTile(
                    icon: Icons.bug_report_outlined,
                    title: 'سجل آخر خطأ',
                    subtitle: 'عرض ونسخ ومشاركة سجل الأخطاء للتشخيص',
                    gradient: gradients.backup,
                    onTap: () => _showErrorLogDialog(context),
                  ),
                  _SettingsTile(
                    icon: Icons.help_outline_rounded,
                    title: 'المساعدة',
                    subtitle: 'الدعم الفني والأسئلة الشائعة',
                    gradient: gradients.secondary,
                    onTap: () => _showHelpDialog(context),
                  ),
                ],
              ),
              const SizedBox(height: 120),
            ],
          ),
        ),
      ),
    );
  }

  /// تعديل اسم المحل الظاهر أعلى الصفحة الرئيسية (v2.11.0):
  /// يُحفظ في إعدادات المحل نفسها فيظهر فورًا ويبقى بعد الإغلاق
  /// ويدخل النسخ الاحتياطي مع بقية إعدادات المحل.
  Future<void> _showShopNameDialog(
    BuildContext context,
    DebtStore store,
  ) async {
    final TextEditingController controller = TextEditingController(
      text: store.shopSettings.name,
    );
    final String? saved = await showDialog<String>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('اسم المحل أعلى الشاشة'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'اسم المحل',
            hintText: 'مثال: ملحمة رمز الميعاد',
            prefixIcon: Icon(Icons.storefront_rounded),
          ),
          onSubmitted: (String v) => Navigator.pop(ctx, v),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, controller.text),
            child: const Text('حفظ'),
          ),
        ],
      ),
    );
    // لا نتخلص من المتحكم فورًا: حركة إغلاق الحوار ما زالت تستخدمه.
    Future<void>.delayed(const Duration(milliseconds: 400), controller.dispose);
    if (saved == null || !context.mounted) return;
    final String name = saved.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('اكتب اسم المحل أولًا')));
      return;
    }
    await store.saveShopSettings(store.shopSettings.copyWith(name: name));
    if (!context.mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('تم حفظ اسم المحل: $name')));
  }

  Future<void> _showErrorLogDialog(BuildContext context) async {
    final String log = await ErrorLog.read();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) => AlertDialog(
        title: const Text('سجل آخر خطأ'),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: SelectableText(
              log.isEmpty ? 'لا توجد أخطاء مسجلة ✅' : log,
              style: const TextStyle(fontSize: 12),
            ),
          ),
        ),
        actions: <Widget>[
          if (log.isNotEmpty) ...<Widget>[
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: log));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('نسخ'),
            ),
            TextButton(
              onPressed: () => SharePlus.instance.share(
                ShareParams(text: log, subject: 'سجل أخطاء تطبيق سجلّي'),
              ),
              child: const Text('مشاركة'),
            ),
            TextButton(
              onPressed: () async {
                await ErrorLog.clear();
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('مسح'),
            ),
          ],
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  void _navigateToBackup(BuildContext context) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const BackupScreen(),
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                .animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  void _navigateToBulkReminders(BuildContext context) {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      PageRouteBuilder(
        pageBuilder: (_, _, _) => const BulkRemindersScreen(),
        transitionsBuilder: (_, Animation<double> animation, _, Widget child) {
          return SlideTransition(
            position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
                .animate(
                  CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeOutCubic,
                  ),
                ),
            child: child,
          );
        },
        transitionDuration: const Duration(milliseconds: 350),
      ),
    );
  }

  Future<void> _showReminderMessageTemplateDialog(
    BuildContext context,
    DebtStore store,
  ) async {
    HapticFeedback.lightImpact();
    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext sheetContext) =>
          _ReminderTemplateEditorSheet(store: store),
    );
  }

  void _showAccountInfoDialog(
    BuildContext context,
    DebtStore store,
    User? user,
    AppGradients gradients,
  ) {
    final TextEditingController nameController = TextEditingController(
      text: user?.name ?? '',
    );
    final TextEditingController usernameController = TextEditingController(
      text: user?.username ?? '',
    );
    final TextEditingController emailController = TextEditingController(
      text: user?.email ?? '',
    );
    final ColorScheme scheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Container(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      gradient: gradients.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'تعديل معلومات الحساب',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _textFieldWidget(
                context: context,
                controller: nameController,
                label: 'الاسم',
                icon: Icons.badge_outlined,
                gradient: gradients.primary.colors.first,
              ),
              const SizedBox(height: 10),
              _textFieldWidget(
                context: context,
                controller: usernameController,
                label: 'اسم المستخدم',
                icon: Icons.person_outline_rounded,
                gradient: gradients.primary.colors.first,
              ),
              const SizedBox(height: 10),
              _textFieldWidget(
                context: context,
                controller: emailController,
                label: 'البريد الإلكتروني',
                icon: Icons.mail_outline_rounded,
                gradient: gradients.secondary.colors.first,
                keyboardType: TextInputType.emailAddress,
              ),
              const SizedBox(height: 24),
              GestureDetector(
                onTap: () async {
                  final String name = nameController.text.trim();
                  final String username = usernameController.text.trim();
                  final String email = emailController.text.trim();

                  if (name.isEmpty || username.isEmpty || email.isEmpty) {
                    return;
                  }

                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Text('صيغة البريد الإلكتروني غير صحيحة'),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: AppTheme.warningOrange,
                      ),
                    );
                    return;
                  }

                  final bool success = await store.updateUser(
                    name: name,
                    username: username,
                    email: email,
                  );

                  HapticFeedback.mediumImpact();
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: <Widget>[
                            const Icon(
                              Icons.check_circle_rounded,
                              color: Colors.white,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              success
                                  ? 'تم تحديث المعلومات بنجاح'
                                  : 'اسم المستخدم أو البريد مستخدم مسبقا',
                            ),
                          ],
                        ),
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: success
                            ? AppTheme.modernGreen
                            : AppTheme.warningOrange,
                      ),
                    );
                  }
                },
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(
                    gradient: gradients.primary,
                    borderRadius: BorderRadius.circular(18),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: gradients.primary.colors.first.withValues(
                          alpha: 0.4,
                        ),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(Icons.save_rounded, color: Colors.white),
                        SizedBox(width: 10),
                        Text(
                          'حفظ التغييرات',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
          ),
        ),
      ),
    );
  }

  Widget _textFieldWidget({
    required BuildContext context,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required Color gradient,
    TextInputType? keyboardType,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outline.withValues(alpha: 0.2)),
      ),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        style: TextStyle(color: scheme.onSurface),
        decoration: InputDecoration(
          labelText: label,
          labelStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Container(
            padding: const EdgeInsets.all(14),
            child: ShaderMask(
              shaderCallback: (Rect bounds) => LinearGradient(
                colors: [gradient, gradient],
              ).createShader(bounds),
              child: Icon(icon, color: Colors.white, size: 22),
            ),
          ),
          filled: true,
          fillColor: Colors.transparent,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide.none,
          ),
        ),
      ),
    );
  }

  void _showProfileImageDialog(
    BuildContext context,
    DebtStore store,
    AppGradients gradients,
  ) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: scheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (BuildContext context) => Container(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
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
            Text(
              'تغيير صورة الملف الشخصي',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
              ),
            ),
            const SizedBox(height: 24),
            _ImageOptionTile(
              icon: Icons.photo_camera_rounded,
              gradient: gradients.primary,
              title: 'التقط صورة',
              subtitle: 'استخدم الكاميرا',
              onTap: () async {
                Navigator.pop(context);
                await _pickImage(context, store, ImageSource.camera);
              },
            ),
            _ImageOptionTile(
              icon: Icons.photo_library_rounded,
              gradient: gradients.secondary,
              title: 'اختر من المعرض',
              subtitle: 'حدد صورة موجودة',
              onTap: () async {
                Navigator.pop(context);
                await _pickImage(context, store, ImageSource.gallery);
              },
            ),
            if ((store.currentUser?.profileImagePath ?? '').isNotEmpty)
              _ImageOptionTile(
                icon: Icons.delete_rounded,
                gradient: const LinearGradient(
                  colors: [AppTheme.danger, Color(0xFFDC2626)],
                ),
                title: 'حذف الصورة',
                subtitle: 'إزالة الصورة الحالية',
                onTap: () async {
                  await store.updateUser(profileImagePath: '');
                  HapticFeedback.mediumImpact();
                  if (context.mounted) {
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: const Row(
                          children: <Widget>[
                            Icon(
                              Icons.check_circle_rounded,
                              color: Colors.white,
                            ),
                            SizedBox(width: 8),
                            Text('تم حذف الصورة'),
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
                },
              ),
            const SizedBox(height: 10),
          ],
        ),
      ),
    );
  }

  Future<void> _pickImage(
    BuildContext context,
    DebtStore store,
    ImageSource source,
  ) async {
    try {
      // بدون تصغير الإضافة الأصلي (يفكّ الصورة كاملة ويقتل العملية
      // مع الصور الكبيرة) ومع منتقي صور النظام للمعرض.
      final ImagePickerPlatform platform = ImagePickerPlatform.instance;
      if (platform is ImagePickerAndroid) {
        platform.useAndroidPhotoPicker = true;
      }
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        requestFullMetadata: false,
      );

      if (image != null) {
        final Directory appDir = await getApplicationDocumentsDirectory();
        final String fileName =
            'profile_${DateTime.now().millisecondsSinceEpoch}.jpg';
        final File savedImage = File('${appDir.path}/$fileName');
        await File(image.path).copy(savedImage.path);

        await store.updateUser(profileImagePath: savedImage.path);
        HapticFeedback.mediumImpact();

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Row(
                children: <Widget>[
                  Icon(Icons.check_circle_rounded, color: Colors.white),
                  SizedBox(width: 8),
                  Text('تم تغيير الصورة بنجاح'),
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
      }
    } catch (e, st) {
      await ErrorLog.record('اختيار صورة الملف الشخصي', e, st);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Row(
              children: <Widget>[
                Icon(Icons.error_outline_rounded, color: Colors.white),
                SizedBox(width: 8),
                Text('فشل في اختيار الصورة'),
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

  void _showLockDialog(BuildContext context, DebtStore store) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    HapticFeedback.mediumImpact();

    bool enabled = store.lockEnabled;
    String selectedMode = store.lockMode;
    final TextEditingController pinController = TextEditingController(
      text: store.pin ?? '',
    );

    showDialog<void>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder:
            (
              BuildContext context,
              void Function(void Function()) setDialogState,
            ) {
              return AlertDialog(
                backgroundColor: scheme.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                title: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: scheme.primary.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.lock_rounded, color: scheme.primary),
                    ),
                    const SizedBox(width: 12),
                    const Text(
                      'الحماية والقفل',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
                content: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    SwitchListTile(
                      value: enabled,
                      onChanged: (bool v) => setDialogState(() => enabled = v),
                      title: Text(enabled ? 'القفل مفعل' : 'القفل غير مفعل'),
                      activeThumbColor: scheme.primary,
                    ),
                    const SizedBox(height: 8),
                    RadioGroup<String>(
                      groupValue: selectedMode,
                      onChanged: (String? value) {
                        if (!enabled || value == null) return;
                        setDialogState(() => selectedMode = value);
                      },
                      child: Column(
                        children: const <Widget>[
                          RadioListTile<String>(
                            value: 'pin',
                            title: Text('رمز سري (4 ارقام)'),
                          ),
                          RadioListTile<String>(
                            value: 'biometric',
                            title: Text('بصمة الجوال'),
                          ),
                        ],
                      ),
                    ),
                    if (enabled && selectedMode == 'pin') ...<Widget>[
                      const SizedBox(height: 8),
                      TextField(
                        controller: pinController,
                        keyboardType: TextInputType.number,
                        maxLength: 4,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'رمز القفل (4 ارقام)',
                          counterText: '',
                        ),
                      ),
                    ],
                  ],
                ),
                actions: <Widget>[
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      'إلغاء',
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: scheme.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      if (enabled &&
                          selectedMode == 'pin' &&
                          pinController.text.trim().length != 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text(
                              'رمز القفل يجب ان يكون 4 ارقام',
                            ),
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            backgroundColor: AppTheme.warningOrange,
                          ),
                        );
                        return;
                      }

                      await store.setAppLock(
                        enabled: enabled,
                        mode: selectedMode,
                        pin: selectedMode == 'pin'
                            ? pinController.text.trim()
                            : null,
                      );

                      if (context.mounted) {
                        Navigator.pop(context);
                      }
                    },
                    child: Text(enabled ? 'حفظ الإعدادات' : 'إلغاء القفل'),
                  ),
                ],
              );
            },
      ),
    );
  }

  void _showAboutDialog(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: AppTheme.primaryGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.account_balance_wallet_rounded,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            const Text('سجلّي', style: TextStyle(fontWeight: FontWeight.w800)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _AboutRow(label: 'الإصدار', value: '2.16.0'),
            const SizedBox(height: 8),
            _AboutRow(label: 'النوع', value: 'مبيعات ومحاسبة وديون'),
            const SizedBox(height: 8),
            const Text(
              'سجلّي: تطبيق متكامل للمبيعات والمحاسبة وإدارة الديون والمديونيات.',
              style: TextStyle(height: 1.4),
            ),
            const SizedBox(height: 10),
            const Text(
              '© 2024 جميع الحقوق محفوظة',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    showDialog<void>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        backgroundColor: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: AppTheme.clientsGradient,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.help_outline_rounded,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            const Text(
              'المساعدة',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'كيفية استخدام التطبيق:',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            SizedBox(height: 10),
            Text('• أضف عميل جديد من زر +'),
            SizedBox(height: 8),
            Text('• سجل الديون والمبالغ المستحقة'),
            SizedBox(height: 8),
            Text('• تابع المدفوع والمتبقي'),
            SizedBox(height: 8),
            Text('• صدّر التقارير كـ PDF'),
            SizedBox(height: 10),
            Text(
              'للمساعدة الإضافية، تواصل معنا عبر البريد الإلكتروني.',
              style: TextStyle(fontSize: 12),
            ),
          ],
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    );
  }

  Future<void> _showNotificationSettingsDialog(
    BuildContext context,
    DebtStore store,
  ) async {
    bool enabled = store.notificationsEnabled;
    bool summaryEnabled = store.summaryNotificationsEnabled;
    int reminderHour = store.reminderHour;
    int dueSoonDays = store.dueSoonWindowDays;
    bool monthlyCampaignAlertEnabled = store.monthlyCampaignAlertEnabled;
    int monthlyCampaignLeadDays = store.monthlyCampaignLeadDays;
    bool overdueMonthAlertEnabled = store.overdueMonthAlertEnabled;

    final SmartReminderSnapshot snapshot = await NotificationService.instance
        .loadSnapshot();

    if (!context.mounted) return;
    final ColorScheme scheme = Theme.of(context).colorScheme;

    await showDialog<void>(
      context: context,
      builder: (BuildContext context) => StatefulBuilder(
        builder: (BuildContext context, void Function(void Function()) setDialog) {
          return AlertDialog(
            backgroundColor: scheme.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text(
              'إعدادات الإشعارات الذكية',
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: enabled,
                    onChanged: (bool value) => setDialog(() => enabled = value),
                    title: const Text('تفعيل الإشعارات'),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: summaryEnabled,
                    onChanged: enabled
                        ? (bool value) =>
                              setDialog(() => summaryEnabled = value)
                        : null,
                    title: const Text('ملخص يومي'),
                  ),
                  const SizedBox(height: 8),
                  Text('ساعة التذكير: $reminderHour:00'),
                  Slider(
                    value: reminderHour.toDouble(),
                    min: 0,
                    max: 23,
                    divisions: 23,
                    label: '$reminderHour:00',
                    onChanged: enabled
                        ? (double value) =>
                              setDialog(() => reminderHour = value.round())
                        : null,
                  ),
                  Text('نطاق "قريب الاستحقاق": $dueSoonDays يوم'),
                  Slider(
                    value: dueSoonDays.toDouble(),
                    min: 1,
                    max: 30,
                    divisions: 29,
                    label: '$dueSoonDays',
                    onChanged: enabled
                        ? (double value) =>
                              setDialog(() => dueSoonDays = value.round())
                        : null,
                  ),
                  const SizedBox(height: 8),
                  const Divider(),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: monthlyCampaignAlertEnabled,
                    onChanged: enabled
                        ? (bool value) => setDialog(
                            () => monthlyCampaignAlertEnabled = value,
                          )
                        : null,
                    title: const Text('تنبيه قبل نهاية الشهر'),
                  ),
                  Text(
                    'التنبيه قبل نهاية الشهر بـ $monthlyCampaignLeadDays يوم',
                  ),
                  Slider(
                    value: monthlyCampaignLeadDays.toDouble(),
                    min: 1,
                    max: 7,
                    divisions: 6,
                    label: '$monthlyCampaignLeadDays',
                    onChanged: enabled && monthlyCampaignAlertEnabled
                        ? (double value) => setDialog(
                            () => monthlyCampaignLeadDays = value.round(),
                          )
                        : null,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: overdueMonthAlertEnabled,
                    onChanged: enabled
                        ? (bool value) =>
                              setDialog(() => overdueMonthAlertEnabled = value)
                        : null,
                    title: const Text('تنبيه للمتأخرين أكثر من شهر'),
                  ),
                  const Divider(),
                  Text(
                    'آخر مزامنة: ${snapshot.lastSyncIso ?? 'لا يوجد'}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'المتأخرات: ${snapshot.overdueCount} | قريب الاستحقاق: ${snapshot.dueSoonCount}',
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('إلغاء'),
              ),
              FilledButton(
                onPressed: () async {
                  await store.setNotificationSettings(
                    enabled: enabled,
                    summaryEnabled: summaryEnabled,
                    reminderHour: reminderHour,
                    dueSoonWindowDays: dueSoonDays,
                    monthlyCampaignAlertEnabled: monthlyCampaignAlertEnabled,
                    monthlyCampaignLeadDays: monthlyCampaignLeadDays,
                    overdueMonthAlertEnabled: overdueMonthAlertEnabled,
                  );
                  if (context.mounted) {
                    Navigator.pop(context);
                  }
                },
                child: const Text('حفظ'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.user, required this.gradients});

  final User? user;
  final AppGradients gradients;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: gradients.primary,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(
          color: AppTheme.goldBright.withValues(alpha: 0.75),
          width: 1.4,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: gradients.primary.colors.first.withValues(alpha: 0.4),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.3),
                width: 3,
              ),
            ),
            child: CircleAvatar(
              radius: 30,
              backgroundColor: Colors.white24,
              backgroundImage: _getValidImage(user?.profileImagePath),
              child: !_hasValidImage(user?.profileImagePath)
                  ? const Icon(
                      Icons.person_rounded,
                      color: Colors.white,
                      size: 40,
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FitText(
                  user?.name ?? 'مستخدم',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                FitText(
                  '@${user?.username ?? 'user'}',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.8),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Icon(
                        Icons.verified_rounded,
                        color: AppTheme.goldBright,
                        size: 16,
                      ),
                      SizedBox(width: 6),
                      Text(
                        'عضو نشط',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _hasValidImage(String? path) {
    if (path == null || path.isEmpty) return false;
    try {
      final file = File(path);
      return file.existsSync();
    } catch (_) {
      return false;
    }
  }

  ImageProvider? _getValidImage(String? path) {
    if (path == null || path.isEmpty) return null;
    try {
      final file = File(path);
      if (file.existsSync()) {
        return FileImage(file);
      }
    } catch (_) {
      return null;
    }
    return null;
  }
}

class _SettingsSection extends StatelessWidget {
  const _SettingsSection({
    required this.title,
    required this.icon,
    required this.gradient,
    required this.children,
    this.index = 1,
  });

  final int index;
  final String title;
  final IconData icon;
  final LinearGradient gradient;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return FadeSlideIn(
      index: index,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.goldBright.withValues(alpha: 0.65),
                  ),
                ),
                child: Icon(icon, color: Colors.white, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: FitText(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w900,
                    color: scheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: scheme.surface,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: AppTheme.gold.withValues(alpha: 0.4)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }
}

class _SettingsTile extends StatelessWidget {
  const _SettingsTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.gradient,
    required this.onTap,
    this.trailing,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final LinearGradient gradient;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        borderRadius: BorderRadius.circular(20),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppTheme.goldBright.withValues(alpha: 0.6),
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: gradient.colors.first.withValues(alpha: 0.3),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    FitText(
                      title,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    // النص الفرعي كامل: يلتف لسطر ثانٍ بدل القص بنقاط.
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              trailing ??
                  Icon(
                    Icons.chevron_left_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ImageOptionTile extends StatelessWidget {
  const _ImageOptionTile({
    required this.icon,
    required this.gradient,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final LinearGradient gradient;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: <Widget>[
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  gradient: gradient,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(icon, color: Colors.white),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: scheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _AboutRow extends StatelessWidget {
  const _AboutRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Row(
      children: <Widget>[
        Text(
          '$label: ',
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            color: scheme.onSurface,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

// ============================================================
// Reminder Message Template Editor — Premium luxe sheet
// ============================================================
class _ReminderTemplateEditorSheet extends StatefulWidget {
  const _ReminderTemplateEditorSheet({required this.store});
  final DebtStore store;

  @override
  State<_ReminderTemplateEditorSheet> createState() =>
      _ReminderTemplateEditorSheetState();
}

class _ReminderTemplateEditorSheetState
    extends State<_ReminderTemplateEditorSheet> {
  late final TextEditingController _controller;
  late final FocusNode _focusNode;
  bool _showPreview = true;

  static const List<_PlaceholderSpec> _placeholders = <_PlaceholderSpec>[
    _PlaceholderSpec(key: '{name}', label: 'الاسم', icon: Icons.person_rounded),
    _PlaceholderSpec(
      key: '{amount}',
      label: 'المبلغ',
      icon: Icons.payments_rounded,
    ),
    _PlaceholderSpec(
      key: '{phone}',
      label: 'الهاتف',
      icon: Icons.phone_iphone_rounded,
    ),
    _PlaceholderSpec(
      key: '{unpaidCount}',
      label: 'عدد غير المسدد',
      icon: Icons.format_list_numbered_rounded,
    ),
    _PlaceholderSpec(
      key: '{delayDays}',
      label: 'أيام التأخير',
      icon: Icons.schedule_rounded,
    ),
    _PlaceholderSpec(
      key: '{delayLine}',
      label: 'سطر التأخير',
      icon: Icons.timeline_rounded,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(
      text: widget.store.reminderMessageTemplate,
    );
    _focusNode = FocusNode();
    _controller.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _insertPlaceholder(String key) {
    HapticFeedback.selectionClick();
    final TextEditingValue value = _controller.value;
    final int start = value.selection.start >= 0
        ? value.selection.start
        : value.text.length;
    final int end = value.selection.end >= 0
        ? value.selection.end
        : value.text.length;
    final String newText = value.text.replaceRange(start, end, key);
    final int cursor = start + key.length;
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: cursor),
    );
    _focusNode.requestFocus();
  }

  String _previewText() {
    final String delayDays = '5';
    final String delayLine = 'أقدم تأخير: $delayDays يوم';
    String body = _controller.text
        .replaceAll('{name}', 'أحمد المثال')
        .replaceAll('{phone}', '+966500000000')
        .replaceAll('{amount}', '1,250 ر.س')
        .replaceAll('{unpaidCount}', '3')
        .replaceAll('{delayDays}', delayDays)
        .replaceAll('{delayLine}', delayLine);
    return body.replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
  }

  Future<void> _confirmReset() async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool? ok = await showDialog<bool>(
      context: context,
      builder: (BuildContext c) => AlertDialog(
        icon: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: scheme.tertiary.withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.restart_alt_rounded, color: scheme.tertiary),
        ),
        title: const Text('استعادة النص الافتراضي'),
        content: const Text(
          'سيتم استبدال النص الحالي بالقالب الافتراضي.\nهل أنت متأكد؟',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('استعادة'),
          ),
        ],
      ),
    );
    if (ok == true) {
      _controller.text = DebtStore.kDefaultReminderMessageTemplate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    final MediaQueryData mq = MediaQuery.of(context);
    final double maxH = mq.size.height * 0.92;

    return Padding(
      padding: EdgeInsets.only(bottom: mq.viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: maxH),
        decoration: BoxDecoration(
          color: scheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: gradients.primary.colors.first.withValues(alpha: 0.18),
              blurRadius: 32,
              offset: const Offset(0, -8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            // drag handle
            Padding(
              padding: const EdgeInsets.only(top: 10, bottom: 6),
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant,
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            // hero header
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: gradients.primary,
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: gradients.primary.colors.first.withValues(
                        alpha: 0.32,
                      ),
                      blurRadius: 18,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Stack(
                  children: <Widget>[
                    Positioned(
                      right: -24,
                      top: -24,
                      child: Container(
                        width: 90,
                        height: 90,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: 0.10),
                        ),
                      ),
                    ),
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.20),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.edit_note_rounded,
                            color: Colors.white,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                'نص رسالة التذكير',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              SizedBox(height: 2),
                              Text(
                                'صمّم رسالتك بالكلمات المتغيّرة وستُستبدل تلقائياً',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // content
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    // placeholders
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.code_rounded,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          'إدراج كلمة متغيّرة',
                          style: TextStyle(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w900,
                            fontSize: 11,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final _PlaceholderSpec p in _placeholders)
                          _PlaceholderChip(
                            spec: p,
                            onTap: () => _insertPlaceholder(p.key),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    // text field
                    Container(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Row(
                            children: <Widget>[
                              Icon(
                                Icons.message_rounded,
                                size: 14,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'نص الرسالة',
                                style: TextStyle(
                                  color: scheme.primary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                '${_controller.text.length} حرفًا',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                          TextField(
                            controller: _controller,
                            focusNode: _focusNode,
                            minLines: 6,
                            maxLines: 12,
                            textAlignVertical: TextAlignVertical.top,
                            style: TextStyle(
                              color: scheme.onSurface,
                              fontSize: 14,
                              height: 1.7,
                              fontWeight: FontWeight.w600,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              hintText: 'اكتب نص رسالة التذكير هنا...',
                              hintStyle: TextStyle(
                                color: scheme.onSurfaceVariant.withValues(
                                  alpha: 0.7,
                                ),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 6,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    // preview toggle
                    AnimatedScaleTap(
                      onTap: () => setState(() => _showPreview = !_showPreview),
                      scaleTo: 0.98,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Row(
                          children: <Widget>[
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                gradient: gradients.reports,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.visibility_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    'معاينة الرسالة',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  Text(
                                    'بمعلومات تجريبية لمعاينة الشكل النهائي',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              _showPreview
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutCubic,
                      child: _showPreview
                          ? Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: _PreviewBubble(text: _previewText()),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
            // footer
            Container(
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 18),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _confirmReset,
                      icon: const Icon(Icons.restart_alt_rounded, size: 18),
                      label: const Text('استعادة'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('إلغاء'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    flex: 2,
                    child: AnimatedScaleTap(
                      onTap: () async {
                        HapticFeedback.mediumImpact();
                        final NavigatorState navigator = Navigator.of(context);
                        await widget.store.setReminderMessageTemplate(
                          _controller.text,
                        );
                        if (!mounted) return;
                        navigator.pop();
                      },
                      scaleTo: 0.96,
                      child: Container(
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: gradients.primary,
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: gradients.primary.colors.first.withValues(
                                alpha: 0.34,
                              ),
                              blurRadius: 14,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.check_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'حفظ',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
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
          ],
        ),
      ),
    );
  }
}

class _PlaceholderSpec {
  const _PlaceholderSpec({
    required this.key,
    required this.label,
    required this.icon,
  });

  final String key;
  final String label;
  final IconData icon;
}

class _PlaceholderChip extends StatelessWidget {
  const _PlaceholderChip({required this.spec, required this.onTap});
  final _PlaceholderSpec spec;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.94,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: scheme.primary.withValues(alpha: 0.28)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(spec.icon, color: scheme.primary, size: 14),
            const SizedBox(width: 6),
            Text(
              spec.label,
              style: TextStyle(
                color: scheme.primary,
                fontSize: 12,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(width: 6),
            Icon(Icons.add_rounded, color: scheme.primary, size: 14),
          ],
        ),
      ),
    );
  }
}

class _PreviewBubble extends StatelessWidget {
  const _PreviewBubble({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: <Color>[
            const Color(0xFFE7F8EC),
            const Color(0xFFE7F8EC).withValues(alpha: 0.7),
          ],
        ),
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
          bottomRight: Radius.circular(20),
          bottomLeft: Radius.circular(4),
        ),
        border: Border.all(
          color: const Color(0xFF22C55E).withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: Color(0xFF22C55E),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.chat_rounded,
                  color: Colors.white,
                  size: 12,
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                'معاينة فورية',
                style: TextStyle(
                  color: Color(0xFF166534),
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                ),
              ),
              const Spacer(),
              Text(
                'كما ستصل للعميل',
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          SelectableText(
            text.isEmpty ? '— ابدأ بكتابة الرسالة في الأعلى —' : text,
            style: TextStyle(
              color: text.isEmpty
                  ? scheme.onSurfaceVariant
                  : const Color(0xFF0F2747),
              fontSize: 13,
              height: 1.7,
              fontWeight: FontWeight.w600,
              fontStyle: text.isEmpty ? FontStyle.italic : FontStyle.normal,
            ),
          ),
        ],
      ),
    );
  }
}

/// المظهر وحجم الخط (v2.9.0): وضع ليلي زمردي فاخر اختياري + خط أكبر/أصغر.
class _AppearanceSection extends StatelessWidget {
  const _AppearanceSection({required this.store, required this.gradients});

  final DebtStore store;
  final AppGradients gradients;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    const List<(String, String, IconData)> modes = <(String, String, IconData)>[
      ('system', 'حسب الجهاز', Icons.brightness_auto_rounded),
      ('light', 'نهاري', Icons.light_mode_rounded),
      ('dark', 'ليلي زمردي', Icons.dark_mode_rounded),
    ];
    const List<(double, String)> sizes = <(double, String)>[
      (0.9, 'أصغر'),
      (1.0, 'عادي'),
      (1.15, 'أكبر'),
      (1.3, 'كبير جدًا'),
    ];
    return Material(
      type: MaterialType.transparency,
      child: _SettingsSection(
        title: 'المظهر والخط',
        index: 4,
        icon: Icons.palette_rounded,
        gradient: gradients.primary,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(
              children: <Widget>[
                const Icon(Icons.dark_mode_rounded, size: 19),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'الوضع الليلي الفاخر',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                Text(
                  store.themeModeSetting == 'dark'
                      ? 'مفعّل'
                      : store.themeModeSetting == 'light'
                      ? 'نهاري'
                      : 'حسب الجهاز',
                  style: TextStyle(
                    color: scheme.onSurfaceVariant,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                for (final (String value, String label, IconData icon) in modes)
                  ChoiceChip(
                    avatar: Icon(
                      icon,
                      size: 16,
                      color: store.themeModeSetting == value
                          ? Colors.white
                          : null,
                    ),
                    label: Text(label, maxLines: 1, softWrap: false),
                    selected: store.themeModeSetting == value,
                    onSelected: (_) => store.setThemeModeSetting(value),
                    selectedColor: AppTheme.emeraldRich,
                    labelStyle: TextStyle(
                      color: store.themeModeSetting == value
                          ? Colors.white
                          : null,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: Row(
              children: <Widget>[
                const Icon(Icons.format_size_rounded, size: 19),
                const SizedBox(width: 8),
                const Text(
                  'حجم الخط',
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 16),
            child: Wrap(
              spacing: 8,
              children: <Widget>[
                for (final (double value, String label) in sizes)
                  ChoiceChip(
                    label: Text(label, maxLines: 1, softWrap: false),
                    selected: (store.fontScaleSetting - value).abs() < 0.01,
                    onSelected: (_) => store.setFontScaleSetting(value),
                    selectedColor: AppTheme.goldDeep,
                    labelStyle: TextStyle(
                      color: (store.fontScaleSetting - value).abs() < 0.01
                          ? Colors.white
                          : null,
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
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
