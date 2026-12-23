import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_theme.dart';
import '../core/debt_store.dart';
import '../core/services/app_lock_service.dart';
import '../core/services/notification_service.dart';
import '../features/new_design/new_design_shell.dart';
import '../features/auth/auth_screen.dart';

class DebtApp extends StatefulWidget {
  const DebtApp({super.key});

  @override
  State<DebtApp> createState() => _DebtAppState();
}

class _DebtAppState extends State<DebtApp> {
  final DebtStore _store = DebtStore();
  late final Future<void> _initFuture = _initializeApp();

  Future<void> _initializeApp() async {
    await _store.initialize();
    await NotificationService.instance.initialize();
  }

  Map<String, WidgetBuilder> _appRoutes() {
    return <String, WidgetBuilder>{
      '/home': (_) => const NewDesignShell(),
      '/register': (_) => const RegisterScreen(),
      '/login': (_) => const LoginScreen(),
    };
  }

  Widget _withDirection(Widget? child) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: child ?? const SizedBox.shrink(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _initFuture,
      builder: (BuildContext context, AsyncSnapshot<void> snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.system,
            builder: (BuildContext context, Widget? child) =>
                _withDirection(child),
            home: const _SplashScreen(),
          );
        }

        if (snapshot.hasError) {
          return MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: ThemeMode.system,
            builder: (BuildContext context, Widget? child) =>
                _withDirection(child),
            home: Builder(
              builder: (BuildContext context) {
                final ColorScheme scheme = Theme.of(context).colorScheme;
                return Scaffold(
                  backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                  body: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Icon(
                            Icons.error_outline_rounded,
                            color: scheme.error,
                            size: 42,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'حدث خطا اثناء تهيئة التطبيق',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '${snapshot.error}',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        }

        return ChangeNotifierProvider<DebtStore>.value(
          value: _store,
          child: Consumer<DebtStore>(
            builder: (BuildContext context, DebtStore store, Widget? child) {
              return MaterialApp(
                debugShowCheckedModeBanner: false,
                title: 'سجلّي',
                theme: AppTheme.light(),
                darkTheme: AppTheme.dark(),
                themeMode: switch (store.themeModeSetting) {
                  'dark' => ThemeMode.dark,
                  'light' => ThemeMode.light,
                  _ => ThemeMode.system,
                },
                routes: _appRoutes(),
                builder: (BuildContext context, Widget? child) {
                  final MediaQueryData mq = MediaQuery.of(context);
                  final double systemScale = mq.textScaler.scale(1);
                  return _withDirection(
                    MediaQuery(
                      data: mq.copyWith(
                        textScaler: TextScaler.linear(
                          // v2.15.0: خط أساسي أصغر وأرتب في كل الواجهات،
                          // وإعداد حجم الخط ما زال يضرب فيه فيعمل كما هو.
                          (systemScale *
                                  store.fontScaleSetting *
                                  AppTheme.baseFontScale)
                              .clamp(0.72, 1.5),
                        ),
                      ),
                      child: child ?? const SizedBox.shrink(),
                    ),
                  );
                },
                home: store.isLoggedIn
                    ? (store.lockEnabled
                          ? _AppLockGate(store: store)
                          : const NewDesignShell())
                    : const LoginScreen(),
              );
            },
          ),
        );
      },
    );
  }
}

class _AppLockGate extends StatefulWidget {
  const _AppLockGate({required this.store});

  final DebtStore store;

  @override
  State<_AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<_AppLockGate> {
  final TextEditingController _pinController = TextEditingController();
  bool _unlocking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.store.lockMode == 'biometric') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _unlockWithBiometric();
        }
      });
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _unlockWithBiometric() async {
    setState(() {
      _unlocking = true;
      _error = null;
    });

    final bool ok = await AppLockService.instance.authenticate();
    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const NewDesignShell()),
      );
    } else {
      setState(() {
        _unlocking = false;
        _error = 'فشل التحقق. حاول مرة اخرى';
      });
    }
  }

  void _unlockWithPin() {
    final String pin = _pinController.text.trim();
    if (pin == widget.store.pin) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute<void>(builder: (_) => const NewDesignShell()),
      );
      return;
    }
    setState(() => _error = 'الرمز غير صحيح');
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool biometricMode = widget.store.lockMode == 'biometric';

    return Scaffold(
      resizeToAvoidBottomInset: true,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
            top: 24,
            left: 24,
            right: 24,
          ),
          child: Center(
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: scheme.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: scheme.outline.withValues(alpha: 0.18),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.07),
                    blurRadius: 20,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Icon(
                    biometricMode
                        ? Icons.fingerprint_rounded
                        : Icons.lock_rounded,
                    size: 60,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    biometricMode ? 'افتح بالبصمة' : 'ادخل رمز القفل',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: scheme.onSurface,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    biometricMode
                        ? 'استخدم بصمة الجوال للدخول'
                        : 'أدخل الرمز السري المكون من 4 أرقام',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (biometricMode)
                    FilledButton.icon(
                      onPressed: _unlocking ? null : _unlockWithBiometric,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: Text(
                        _unlocking ? 'جاري التحقق...' : 'فتح بالبصمة',
                      ),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    )
                  else ...<Widget>[
                    TextField(
                      controller: _pinController,
                      keyboardType: TextInputType.number,
                      obscureText: true,
                      maxLength: 4,
                      textAlign: TextAlign.center,
                      autofocus: true,
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 12,
                        color: scheme.onSurface,
                      ),
                      decoration: InputDecoration(
                        hintText: '● ● ● ●',
                        hintStyle: TextStyle(
                          fontSize: 18,
                          color: scheme.onSurfaceVariant,
                          letterSpacing: 8,
                        ),
                        counterText: '',
                        filled: true,
                        fillColor: scheme.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16),
                          borderSide: BorderSide(
                            color: scheme.primary,
                            width: 2,
                          ),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          vertical: 18,
                        ),
                      ),
                      onSubmitted: (_) => _unlockWithPin(),
                    ),
                    const SizedBox(height: 14),
                    FilledButton(
                      onPressed: _unlockWithPin,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 52),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'فتح القفل',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                  if (_error != null) ...<Widget>[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.danger.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(
                            Icons.error_outline_rounded,
                            color: AppTheme.danger,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _error!,
                            style: const TextStyle(
                              color: AppTheme.danger,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// شاشة بداية بشعار «سجلّي» الذهبي على زمردي غامق (v2.9.0).
class _SplashScreen extends StatefulWidget {
  const _SplashScreen();

  @override
  State<_SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<_SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Animation<double> fade = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );
    final Animation<double> scale = Tween<double>(
      begin: 0.82,
      end: 1,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: <Color>[
              Color(0xFF063F2E),
              Color(0xFF065F46),
              Color(0xFF04241B),
            ],
          ),
        ),
        child: Center(
          child: FadeTransition(
            opacity: fade,
            child: ScaleTransition(
              scale: scale,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(34),
                      border: Border.all(
                        color: AppTheme.goldBright.withValues(alpha: 0.85),
                        width: 2,
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: AppTheme.gold.withValues(alpha: 0.45),
                          blurRadius: 36,
                          offset: const Offset(0, 12),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: Image.asset(
                        'assets/branding/sijilli-icon.png',
                        width: 128,
                        height: 128,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.menu_book_rounded,
                          size: 96,
                          color: AppTheme.goldBright,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'سجلّي',
                    style: TextStyle(
                      color: AppTheme.goldBright,
                      fontSize: 36,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'مبيعات • محاسبة • ديون',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 28),
                  const SizedBox(
                    width: 26,
                    height: 26,
                    child: CircularProgressIndicator(
                      color: AppTheme.goldBright,
                      strokeWidth: 2.6,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
