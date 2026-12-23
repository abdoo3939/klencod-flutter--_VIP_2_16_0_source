import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/app_theme.dart';
import '../../core/debt_store.dart';
import '../common/state_widgets.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final FocusNode _identityFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();

  bool _obscurePassword = true;
  bool _loading = false;
  bool _rememberMe = true;
  bool _passwordFocused = false;
  String? _errorMessage;

  late final AnimationController _shakeController;

  @override
  void initState() {
    super.initState();
    _identityFocus.addListener(() {
      if (mounted) setState(() {});
    });
    _passwordFocus.addListener(() {
      if (mounted) setState(() => _passwordFocused = _passwordFocus.hasFocus);
    });
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _identityFocus.dispose();
    _passwordFocus.dispose();
    _shakeController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    setState(() => _errorMessage = message);
    _shakeController.forward(from: 0);
  }

  Future<void> _login() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final DebtStore store = context.read<DebtStore>();
      final bool success = await store.login(
        _usernameController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;

      if (success) {
        Navigator.of(context).pushReplacementNamed('/home');
      } else {
        _showError('اسم المستخدم/البريد الإلكتروني أو كلمة المرور غير صحيحة');
      }
    } catch (_) {
      if (mounted) _showError('حدث خطأ ما، حاول مرة أخرى');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    const Color bg = AppTheme.lightBackground;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: AppTheme.backgroundGradient,
                ),
              ),
            ),
            Positioned(
              top: -110,
              left: -90,
              child: _bgBlob(const Size(260, 260), AppTheme.indigo),
            ),
            Positioned(
              top: 120,
              right: -100,
              child: _bgBlob(const Size(240, 240), AppTheme.gold),
            ),
            Positioned(
              bottom: -120,
              left: -70,
              child: _bgBlob(const Size(300, 300), AppTheme.skyBlue),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                child: Form(
                  key: _formKey,
                  child: AnimatedBuilder(
                    animation: _shakeController,
                    builder: (BuildContext context, Widget? child) {
                      final double dx =
                          math.sin(_shakeController.value * math.pi * 8) *
                          (1 - _shakeController.value) *
                          10;
                      return Transform.translate(
                        offset: Offset(dx, 0),
                        child: child,
                      );
                    },
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 430),
                      child: Container(
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: scheme.outlineVariant),
                          boxShadow: <BoxShadow>[
                            BoxShadow(
                              color: AppTheme.indigoDeep.withValues(alpha: 0.08),
                              blurRadius: 28,
                              offset: const Offset(0, 12),
                            ),
                            BoxShadow(
                              color: AppTheme.gold.withValues(alpha: 0.06),
                              blurRadius: 18,
                              offset: const Offset(0, 8),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: <Widget>[
                            Center(
                              child: Container(
                                width: 78,
                                height: 78,
                                decoration: BoxDecoration(
                                  gradient: gradients.primary,
                                  borderRadius: BorderRadius.circular(26),
                                  boxShadow: <BoxShadow>[
                                    BoxShadow(
                                      color: gradients.primary.colors.first
                                          .withValues(alpha: 0.25),
                                      blurRadius: 18,
                                      offset: const Offset(0, 8),
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.account_balance_wallet_rounded,
                                  color: Colors.white,
                                  size: 42,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'مرحبا بعودتك',
                              textAlign: TextAlign.center,
                              style: (textTheme.headlineMedium ??
                                      const TextStyle(fontSize: 22))
                                  .copyWith(
                                    color: scheme.onSurface,
                                    fontWeight: FontWeight.w800,
                                    height: 1.1,
                                  ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'سجل دخولك للمتابعة',
                              textAlign: TextAlign.center,
                              style: (textTheme.bodyMedium ??
                                      const TextStyle(fontSize: 14))
                                  .copyWith(
                                    color: scheme.onSurfaceVariant,
                                    height: 1.4,
                                  ),
                            ),
                            const SizedBox(height: 10),
                            _buildInputField(
                              controller: _usernameController,
                              label: 'اسم المستخدم أو البريد الإلكتروني',
                              icon: Icons.alternate_email_rounded,
                              validator: (String? value) {
                                if ((value ?? '').trim().isEmpty) {
                                  return 'هذا الحقل مطلوب';
                                }
                                return null;
                              },
                            ),
                            const SizedBox(height: 10),
                            _buildPasswordField(gradients: gradients),
                            const SizedBox(height: 10),
                            Row(
                              children: <Widget>[
                                Transform.scale(
                                  scale: 0.95,
                                  child: Checkbox(
                                    value: _rememberMe,
                                    onChanged: (bool? v) =>
                                        setState(() => _rememberMe = v ?? false),
                                    activeColor: gradients.primary.colors.first,
                                    side: BorderSide(color: scheme.outlineVariant),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                ),
                                Text(
                                  'تذكرني',
                                  style: (textTheme.bodyMedium ??
                                          const TextStyle(fontSize: 14))
                                      .copyWith(
                                        color: scheme.onSurface,
                                        fontWeight: FontWeight.w600,
                                      ),
                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: () {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'ميزة استعادة كلمة المرور غير متاحة حاليا',
                                        ),
                                      ),
                                    );
                                  },
                                  child: Text(
                                    'نسيت كلمة المرور؟',
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (_errorMessage != null) ...<Widget>[
                              const SizedBox(height: 8),
                              AppInlineErrorBanner(message: _errorMessage!),
                            ],
                            const SizedBox(height: 10),
                            _buildLoginButton(gradients),
                            const SizedBox(height: 10),
                            _socialButton(
                              label: 'تسجيل عبر Google',
                              icon: const Text(
                                'G',
                                style: TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: AppTheme.indigo,
                                ),
                              ),
                              backgroundColor: scheme.surfaceContainerLow,
                              borderColor: scheme.outlineVariant,
                              textColor: scheme.onSurface,
                              onTap: () {},
                            ),
                            const SizedBox(height: 8),
                            _socialButton(
                              label: 'تسجيل عبر Apple',
                              icon: Icon(Icons.apple, color: scheme.onSurface),
                              backgroundColor: scheme.surfaceContainerLow,
                              borderColor: scheme.outlineVariant,
                              textColor: scheme.onSurface,
                              onTap: () {},
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: <Widget>[
                                Text(
                                  'ليس لديك حساب؟',
                                  style: TextStyle(
                                    color: scheme.onSurfaceVariant,
                                  ),
                                ),
                                TextButton(
                                  onPressed: () =>
                                      Navigator.pushNamed(context, '/register'),
                                  child: Text(
                                    'إنشاء حساب',
                                    style: TextStyle(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bgBlob(Size size, Color color) {
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[
            color.withValues(alpha: 0.55),
            color.withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _identityFocus.hasFocus
              ? scheme.primary
              : scheme.outlineVariant,
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        focusNode: _identityFocus,
        cursorColor: scheme.primary,
        style: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          hintText: label,
          hintStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Icon(
            icon,
            color: _identityFocus.hasFocus
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          filled: true,
          fillColor: Colors.transparent,
          border: InputBorder.none,
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildPasswordField({required AppGradients gradients}) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: _passwordFocused
              ? scheme.secondary
              : scheme.outlineVariant,
          width: _passwordFocused ? 1.5 : 1,
        ),
        boxShadow: _passwordFocused
            ? <BoxShadow>[
                BoxShadow(
                  color: scheme.secondary.withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : <BoxShadow>[],
      ),
      child: TextFormField(
        controller: _passwordController,
        focusNode: _passwordFocus,
        obscureText: _obscurePassword,
        cursorColor: scheme.primary,
        style: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          hintText: 'كلمة المرور',
          hintStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Icon(
            Icons.lock_outline_rounded,
            color: _passwordFocused
                ? scheme.secondary
                : scheme.onSurfaceVariant,
          ),
          suffixIcon: IconButton(
            icon: Icon(
              _obscurePassword
                  ? Icons.visibility_off_rounded
                  : Icons.visibility_rounded,
              color: scheme.onSurfaceVariant,
            ),
            onPressed: () =>
                setState(() => _obscurePassword = !_obscurePassword),
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          filled: true,
          fillColor: Colors.transparent,
          border: InputBorder.none,
        ),
        validator: (String? value) {
          if ((value ?? '').isEmpty) return 'كلمة المرور مطلوبة';
          if (value!.length < 4) return 'كلمة المرور قصيرة جدا';
          return null;
        },
      ),
    );
  }

  Widget _buildLoginButton(AppGradients gradients) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _loading ? null : _login,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 56,
          decoration: BoxDecoration(
            gradient: gradients.primary,
            borderRadius: BorderRadius.circular(18),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: gradients.primary.colors.first.withValues(alpha: 0.46),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Center(
            child: _loading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 3,
                    ),
                  )
                : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      Icon(Icons.login_rounded, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'تسجيل الدخول',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _socialButton({
    required String label,
    required Widget icon,
    required Color backgroundColor,
    required Color borderColor,
    required Color textColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          height: 52,
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              icon,
              const SizedBox(width: 10),
              Text(
                label,
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();

  final FocusNode _nameFocus = FocusNode();
  final FocusNode _usernameFocus = FocusNode();
  final FocusNode _emailFocus = FocusNode();
  final FocusNode _passwordFocus = FocusNode();
  final FocusNode _confirmFocus = FocusNode();

  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _loading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() => _onFocusChange());
    _usernameFocus.addListener(() => _onFocusChange());
    _emailFocus.addListener(() => _onFocusChange());
    _passwordFocus.addListener(() => _onFocusChange());
    _confirmFocus.addListener(() => _onFocusChange());
  }

  void _onFocusChange() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _nameFocus.dispose();
    _usernameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmFocus.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_passwordController.text != _confirmPasswordController.text) {
      setState(() => _errorMessage = 'كلمتا المرور غير متطابقتين');
      return;
    }

    setState(() {
      _loading = true;
      _errorMessage = null;
    });

    try {
      final DebtStore store = context.read<DebtStore>();
      final bool success = await store.register(
        _nameController.text.trim(),
        _usernameController.text.trim(),
        _emailController.text.trim(),
        _passwordController.text,
      );

      if (!mounted) return;
      if (success) {
        Navigator.of(context).pushReplacementNamed('/home');
      } else {
        setState(
          () => _errorMessage = 'اسم المستخدم أو البريد الإلكتروني موجود مسبقا',
        );
      }
    } catch (_) {
      if (mounted) {
        setState(() => _errorMessage = 'حدث خطأ أثناء إنشاء الحساب');
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    const Color bg = AppTheme.lightBackground;

    return Scaffold(
      backgroundColor: bg,
      body: SafeArea(
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: DecoratedBox(
                decoration: const BoxDecoration(
                  gradient: AppTheme.backgroundGradient,
                ),
              ),
            ),
            Positioned(
              top: -110,
              left: -90,
              child: _bgBlob(const Size(260, 260), AppTheme.indigo),
            ),
            Positioned(
              top: 120,
              right: -100,
              child: _bgBlob(const Size(240, 240), AppTheme.gold),
            ),
            Positioned(
              bottom: -120,
              left: -70,
              child: _bgBlob(const Size(300, 300), AppTheme.skyBlue),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 18,
                ),
                child: Form(
                  key: _formKey,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),
                    child: Container(
                      padding: const EdgeInsets.all(22),
                      decoration: BoxDecoration(
                        color: scheme.surface,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: scheme.outlineVariant),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: AppTheme.indigoDeep.withValues(alpha: 0.08),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                          BoxShadow(
                            color: AppTheme.gold.withValues(alpha: 0.06),
                            blurRadius: 18,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: <Widget>[
                          Center(
                            child: Container(
                              width: 78,
                              height: 78,
                              decoration: BoxDecoration(
                                gradient: gradients.secondary,
                                borderRadius: BorderRadius.circular(26),
                                boxShadow: <BoxShadow>[
                                  BoxShadow(
                                    color: gradients.secondary.colors.first
                                        .withValues(alpha: 0.25),
                                    blurRadius: 18,
                                    offset: const Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: const Icon(
                                Icons.person_add_alt_1_rounded,
                                color: Colors.white,
                                size: 42,
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'إنشاء حساب جديد',
                            textAlign: TextAlign.center,
                            style: (textTheme.headlineMedium ??
                                    const TextStyle(fontSize: 22))
                                .copyWith(
                                  color: scheme.onSurface,
                                  fontWeight: FontWeight.w800,
                                  height: 1.1,
                                ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'أدخل بياناتك لبدء استخدام التطبيق',
                            textAlign: TextAlign.center,
                            style: (textTheme.bodyMedium ??
                                    const TextStyle(fontSize: 14))
                                .copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.4,
                                ),
                          ),
                          const SizedBox(height: 10),
                          _buildInputField(
                            controller: _nameController,
                            focusNode: _nameFocus,
                            label: 'الاسم',
                            icon: Icons.badge_outlined,
                            validator: (String? value) =>
                                (value ?? '').trim().isEmpty
                                    ? 'الاسم مطلوب'
                                    : null,
                          ),
                          const SizedBox(height: 10),
                          _buildInputField(
                            controller: _usernameController,
                            focusNode: _usernameFocus,
                            label: 'اسم المستخدم',
                            icon: Icons.person_outline_rounded,
                            validator: (String? value) {
                              if ((value ?? '').trim().isEmpty) {
                                return 'اسم المستخدم مطلوب';
                              }
                              if ((value ?? '').trim().length < 3) {
                                return 'اسم المستخدم قصير';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 10),
                          _buildInputField(
                            controller: _emailController,
                            focusNode: _emailFocus,
                            label: 'البريد الإلكتروني',
                            icon: Icons.mail_outline_rounded,
                            validator: (String? value) {
                              final String raw = (value ?? '').trim();
                              if (raw.isEmpty) return 'البريد الإلكتروني مطلوب';
                              if (!RegExp(
                                r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                              ).hasMatch(raw)) {
                                return 'صيغة البريد الإلكتروني غير صحيحة';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 10),
                          _buildPasswordField(
                            controller: _passwordController,
                            focusNode: _passwordFocus,
                            label: 'كلمة المرور',
                            obscure: _obscurePassword,
                            onToggle: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                            validator: (String? value) {
                              if ((value ?? '').isEmpty) {
                                return 'كلمة المرور مطلوبة';
                              }
                              if (value!.length < 4) {
                                return 'كلمة المرور قصيرة جدا';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 10),
                          _buildPasswordField(
                            controller: _confirmPasswordController,
                            focusNode: _confirmFocus,
                            label: 'تأكيد كلمة المرور',
                            obscure: _obscureConfirm,
                            onToggle: () => setState(
                                () => _obscureConfirm = !_obscureConfirm),
                            validator: (String? value) => (value ?? '').isEmpty
                                ? 'تأكيد كلمة المرور مطلوب'
                                : null,
                          ),
                          if (_errorMessage != null) ...<Widget>[
                            const SizedBox(height: 10),
                            AppInlineErrorBanner(message: _errorMessage!),
                          ],
                          const SizedBox(height: 18),
                          _buildRegisterButton(gradients),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              Text(
                                'لديك حساب بالفعل؟',
                                style: TextStyle(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(context),
                                child: Text(
                                  'تسجيل الدخول',
                                  style: TextStyle(
                                    color: scheme.primary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bgBlob(Size size, Color color) {
    return Container(
      width: size.width,
      height: size.height,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: <Color>[
            color.withValues(alpha: 0.55),
            color.withValues(alpha: 0.0),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required IconData icon,
    String? Function(String?)? validator,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: focusNode.hasFocus ? scheme.primary : scheme.outlineVariant,
          width: 1,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: scheme.primary.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        cursorColor: scheme.primary,
        style: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          hintText: label,
          hintStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Icon(
            icon,
            color: focusNode.hasFocus ? scheme.primary : scheme.onSurfaceVariant,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          filled: true,
          fillColor: Colors.transparent,
          border: InputBorder.none,
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildPasswordField({
    required TextEditingController controller,
    required FocusNode focusNode,
    required String label,
    required bool obscure,
    required VoidCallback onToggle,
    String? Function(String?)? validator,
  }) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool hasFocus = focusNode.hasFocus;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: hasFocus ? scheme.secondary : scheme.outlineVariant,
          width: hasFocus ? 1.5 : 1,
        ),
        boxShadow: hasFocus
            ? <BoxShadow>[
                BoxShadow(
                  color: scheme.secondary.withValues(alpha: 0.16),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : <BoxShadow>[],
      ),
      child: TextFormField(
        controller: controller,
        focusNode: focusNode,
        obscureText: obscure,
        cursorColor: scheme.primary,
        style: TextStyle(
          color: scheme.onSurface,
          fontWeight: FontWeight.w700,
        ),
        decoration: InputDecoration(
          hintText: label,
          hintStyle: TextStyle(color: scheme.onSurfaceVariant),
          prefixIcon: Icon(
            Icons.lock_outline_rounded,
            color: hasFocus ? scheme.secondary : scheme.onSurfaceVariant,
          ),
          suffixIcon: IconButton(
            icon: Icon(
              obscure ? Icons.visibility_off_rounded : Icons.visibility_rounded,
              color: scheme.onSurfaceVariant,
            ),
            onPressed: onToggle,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
          filled: true,
          fillColor: Colors.transparent,
          border: InputBorder.none,
        ),
        validator: validator,
      ),
    );
  }

  Widget _buildRegisterButton(AppGradients gradients) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: _loading ? null : _register,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 56,
          decoration: BoxDecoration(
            gradient: gradients.primary,
            borderRadius: BorderRadius.circular(18),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: gradients.primary.colors.first.withValues(alpha: 0.46),
                blurRadius: 22,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Center(
            child: _loading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 3,
                    ),
                  )
                : const Text(
                    'إنشاء الحساب',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

