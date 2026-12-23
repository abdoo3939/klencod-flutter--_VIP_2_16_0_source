import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

/// Brand gradients used across the app. Names are kept stable so legacy
/// screens keep working while the visual identity evolves underneath.
class AppGradients extends ThemeExtension<AppGradients> {
  const AppGradients({
    required this.primary,
    required this.secondary,
    required this.clients,
    required this.addClient,
    required this.reports,
    required this.backup,
    required this.appBar,
    required this.paidStatus,
    required this.partialStatus,
    required this.overdueStatus,
  });

  final LinearGradient primary;
  final LinearGradient secondary;
  final LinearGradient clients;
  final LinearGradient addClient;
  final LinearGradient reports;
  final LinearGradient backup;
  final LinearGradient appBar;
  final LinearGradient paidStatus;
  final LinearGradient partialStatus;
  final LinearGradient overdueStatus;

  @override
  AppGradients copyWith({
    LinearGradient? primary,
    LinearGradient? secondary,
    LinearGradient? clients,
    LinearGradient? addClient,
    LinearGradient? reports,
    LinearGradient? backup,
    LinearGradient? appBar,
    LinearGradient? paidStatus,
    LinearGradient? partialStatus,
    LinearGradient? overdueStatus,
  }) {
    return AppGradients(
      primary: primary ?? this.primary,
      secondary: secondary ?? this.secondary,
      clients: clients ?? this.clients,
      addClient: addClient ?? this.addClient,
      reports: reports ?? this.reports,
      backup: backup ?? this.backup,
      appBar: appBar ?? this.appBar,
      paidStatus: paidStatus ?? this.paidStatus,
      partialStatus: partialStatus ?? this.partialStatus,
      overdueStatus: overdueStatus ?? this.overdueStatus,
    );
  }

  @override
  AppGradients lerp(ThemeExtension<AppGradients>? other, double t) {
    if (other is! AppGradients) return this;
    return AppGradients(
      primary: LinearGradient.lerp(primary, other.primary, t) ?? primary,
      secondary:
          LinearGradient.lerp(secondary, other.secondary, t) ?? secondary,
      clients: LinearGradient.lerp(clients, other.clients, t) ?? clients,
      addClient:
          LinearGradient.lerp(addClient, other.addClient, t) ?? addClient,
      reports: LinearGradient.lerp(reports, other.reports, t) ?? reports,
      backup: LinearGradient.lerp(backup, other.backup, t) ?? backup,
      appBar: LinearGradient.lerp(appBar, other.appBar, t) ?? appBar,
      paidStatus:
          LinearGradient.lerp(paidStatus, other.paidStatus, t) ?? paidStatus,
      partialStatus:
          LinearGradient.lerp(partialStatus, other.partialStatus, t) ??
          partialStatus,
      overdueStatus:
          LinearGradient.lerp(overdueStatus, other.overdueStatus, t) ??
          overdueStatus,
    );
  }
}

/// Standardized corner radii used to keep silhouettes consistent.
class AppRadii extends ThemeExtension<AppRadii> {
  const AppRadii({
    this.xs = 8,
    this.sm = 12,
    this.md = 16,
    this.lg = 20,
    this.xl = 28,
    this.xxl = 36,
    this.pill = 999,
  });

  final double xs;
  final double sm;
  final double md;
  final double lg;
  final double xl;
  final double xxl;
  final double pill;

  @override
  AppRadii copyWith({
    double? xs,
    double? sm,
    double? md,
    double? lg,
    double? xl,
    double? xxl,
    double? pill,
  }) => AppRadii(
    xs: xs ?? this.xs,
    sm: sm ?? this.sm,
    md: md ?? this.md,
    lg: lg ?? this.lg,
    xl: xl ?? this.xl,
    xxl: xxl ?? this.xxl,
    pill: pill ?? this.pill,
  );

  @override
  AppRadii lerp(ThemeExtension<AppRadii>? other, double t) => this;
}

/// Soft, layered shadows used for the "expressive" surfaces.
class AppShadows extends ThemeExtension<AppShadows> {
  const AppShadows({
    required this.tile,
    required this.card,
    required this.floating,
    required this.glow,
  });

  final List<BoxShadow> tile;
  final List<BoxShadow> card;
  final List<BoxShadow> floating;
  final List<BoxShadow> glow;

  @override
  AppShadows copyWith({
    List<BoxShadow>? tile,
    List<BoxShadow>? card,
    List<BoxShadow>? floating,
    List<BoxShadow>? glow,
  }) => AppShadows(
    tile: tile ?? this.tile,
    card: card ?? this.card,
    floating: floating ?? this.floating,
    glow: glow ?? this.glow,
  );

  @override
  AppShadows lerp(ThemeExtension<AppShadows>? other, double t) => this;
}

class AppTheme {
  /// v2.16.0: معامل الخط الأساسي الأصغر لكل الواجهات.
  static const double baseFontScale = 0.92;
  // -------- Emerald + gold identity (v2.7.0, مثل الشعار والفواتير) --------
  // الأسماء القديمة باقية كأسماء مستقرة حتى لا تنكسر الشاشات،
  // لكن قيمها صارت زمردية/ذهبية.
  static const Color emeraldDeep = Color(0xFF063F2E);
  static const Color emeraldRich = Color(0xFF065F46);
  static const Color goldBright = Color(0xFFF3D27A);
  static const Color indigo = emeraldRich;
  static const Color indigoDeep = emeraldDeep;
  static const Color indigoSoft = Color(0xFF10B981);
  static const Color royalBlue = Color(0xFF0F766E);
  static const Color skyBlue = Color(0xFF5B9DB8);
  static const Color gold = Color(0xFFC9A227);
  static const Color goldDeep = Color(0xFF9A7B1C);
  static const Color champagne = goldBright;

  static const Color emerald = Color(0xFF10B981);
  static const Color mint = Color(0xFF34D399);
  static const Color amber = Color(0xFFF59E0B);
  static const Color ruby = Color(0xFFE11D48);
  static const Color rose = Color(0xFFF43F5E);

  // Backwards-compatible aliases used by existing screens.
  static const Color purple = indigoSoft;
  static const Color deepPurple = indigoDeep;
  static const Color modernGreen = emerald;
  static const Color cyan = skyBlue;
  static const Color warningOrange = amber;
  static const Color danger = ruby;
  static const Color pink = indigo;
  static const Color maroon = indigo;
  static const Color darkMaroon = indigoDeep;

  // Surfaces.
  static const Color lightBackground = Color(0xFFF7F4EA);
  static const Color lightSurface = Color(0xFFFFFEFA);
  static const Color darkBackground = Color(0xFF07120D);
  static const Color darkSurface = Color(0xFF0C1F16);
  static const Color highContrastBlack = Color(0xFF0F172A);
  static const Color textSecondary = Color(0xFF68766D);

  // -------- Brand gradients --------
  static const LinearGradient primaryGradient = LinearGradient(
    colors: <Color>[Color(0xFF043B2B), emeraldDeep, Color(0xFF087653), goldDeep],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient secondaryGradient = LinearGradient(
    colors: <Color>[emeraldRich, Color(0xFF0B8066)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient addClientGradient = LinearGradient(
    colors: <Color>[emeraldDeep, Color(0xFF0B8066), goldDeep],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient clientsGradient = LinearGradient(
    colors: <Color>[Color(0xFF075B4B), Color(0xFF168A73)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient reportsGradient = LinearGradient(
    colors: <Color>[Color(0xFF145B50), Color(0xFF328B78)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient backupGradient = LinearGradient(
    colors: <Color>[goldDeep, champagne],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient paidGradient = LinearGradient(
    colors: <Color>[emerald, mint],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient partialGradient = LinearGradient(
    colors: <Color>[amber, gold],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient overdueGradient = LinearGradient(
    colors: <Color>[ruby, rose],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient backgroundGradient = LinearGradient(
    colors: <Color>[Color(0xFFFFFDF7), Color(0xFFF1EBDD)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static const LinearGradient darkPrimaryGradient = LinearGradient(
    colors: <Color>[Color(0xFF059669), Color(0xFF063F2E)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  static const LinearGradient darkSecondaryGradient = LinearGradient(
    colors: <Color>[Color(0xFF34D399), Color(0xFF065F46)],
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
  );

  /// تدرّج كل قسم رئيسي (الرئيسية، العملاء، نقطة البيع، المنتجات،
  /// التقارير، الإعدادات) حتى يتلوّن الشريط السفلي والقائمة حسب القسم.
  static const List<LinearGradient> sectionGradients = <LinearGradient>[
    LinearGradient(colors: <Color>[Color(0xFF043B2B), Color(0xFF0A7655), goldDeep]),
    LinearGradient(colors: <Color>[Color(0xFF075B4B), Color(0xFF168A73)]),
    LinearGradient(colors: <Color>[Color(0xFF064B38), Color(0xFF0A8060), gold]),
    LinearGradient(colors: <Color>[Color(0xFF0B6048), Color(0xFF16866A)]),
    LinearGradient(colors: <Color>[Color(0xFF145B50), Color(0xFF328B78)]),
    LinearGradient(colors: <Color>[Color(0xFF173E32), Color(0xFF526B4C)]),
  ];

  static const AppGradients fallbackGradients = AppGradients(
    primary: primaryGradient,
    secondary: secondaryGradient,
    clients: clientsGradient,
    addClient: addClientGradient,
    reports: reportsGradient,
    backup: backupGradient,
    appBar: primaryGradient,
    paidStatus: paidGradient,
    partialStatus: partialGradient,
    overdueStatus: overdueGradient,
  );

  static ThemeData light() {
    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: emeraldRich,
          brightness: Brightness.light,
          surface: lightSurface,
        ).copyWith(
          primary: indigo,
          onPrimary: Colors.white,
          secondary: gold,
          onSecondary: Colors.white,
          tertiary: royalBlue,
          onTertiary: Colors.white,
          error: ruby,
          onError: Colors.white,
          surface: lightSurface,
          onSurface: highContrastBlack,
          surfaceContainerLowest: const Color(0xFFFFFFFF),
          surfaceContainerLow: const Color(0xFFFFFCF4),
          surfaceContainer: const Color(0xFFF5F0E4),
          surfaceContainerHigh: const Color(0xFFECE5D4),
          surfaceContainerHighest: const Color(0xFFE1D8C2),
          onSurfaceVariant: textSecondary,
          outline: const Color(0xFFD5C69B),
          outlineVariant: const Color(0xFFE8E0CB),
          primaryContainer: const Color(0xFFD1FAE5),
          onPrimaryContainer: emeraldDeep,
          secondaryContainer: const Color(0xFFFAEFCB),
          onSecondaryContainer: goldDeep,
        );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: lightBackground,
      inputFill: const Color(0xFFFFFFFF),
      gradients: const AppGradients(
        primary: primaryGradient,
        secondary: secondaryGradient,
        clients: clientsGradient,
        addClient: addClientGradient,
        reports: reportsGradient,
        backup: backupGradient,
        appBar: primaryGradient,
        paidStatus: paidGradient,
        partialStatus: partialGradient,
        overdueStatus: overdueGradient,
      ),
      shadows: AppShadows(
        tile: <BoxShadow>[
          BoxShadow(
            color: indigoDeep.withValues(alpha: 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
        card: <BoxShadow>[
          BoxShadow(
            color: indigoDeep.withValues(alpha: 0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
        floating: <BoxShadow>[
          BoxShadow(
            color: indigoDeep.withValues(alpha: 0.18),
            blurRadius: 32,
            offset: const Offset(0, 14),
          ),
        ],
        glow: <BoxShadow>[
          BoxShadow(
            color: gold.withValues(alpha: 0.32),
            blurRadius: 24,
            offset: const Offset(0, 6),
          ),
        ],
      ),
    );
  }

  static ThemeData dark() {
    final ColorScheme scheme =
        ColorScheme.fromSeed(
          seedColor: emeraldRich,
          brightness: Brightness.dark,
          surface: darkSurface,
        ).copyWith(
          primary: const Color(0xFF34D399),
          onPrimary: const Color(0xFF07120D),
          secondary: gold,
          onSecondary: const Color(0xFF1A1306),
          tertiary: const Color(0xFF5EEAD4),
          onTertiary: const Color(0xFF082032),
          error: const Color(0xFFFB7185),
          onError: Colors.white,
          surface: darkSurface,
          onSurface: const Color(0xFFEDF7EF),
          surfaceContainerLowest: const Color(0xFF07120D),
          surfaceContainerLow: const Color(0xFF0A1B12),
          surfaceContainer: const Color(0xFF10271B),
          surfaceContainerHigh: const Color(0xFF173325),
          surfaceContainerHighest: const Color(0xFF1E4030),
          onSurfaceVariant: const Color(0xFFB9D2C0),
          outline: const Color(0xFF1E4030),
          outlineVariant: const Color(0xFF16301F),
          primaryContainer: const Color(0xFF065F46),
          onPrimaryContainer: const Color(0xFFD1FAE5),
          secondaryContainer: const Color(0xFF4B3A0E),
          onSecondaryContainer: champagne,
        );

    return _buildTheme(
      scheme: scheme,
      scaffoldBackground: darkBackground,
      inputFill: const Color(0xFF10271B),
      gradients: const AppGradients(
        primary: darkPrimaryGradient,
        secondary: darkSecondaryGradient,
        clients: LinearGradient(
          colors: <Color>[Color(0xFF075B4B), Color(0xFF168A73)],
        ),
        addClient: LinearGradient(
          colors: <Color>[Color(0xFF059669), Color(0xFFC9A227)],
        ),
        reports: LinearGradient(
          colors: <Color>[Color(0xFF145B50), Color(0xFF328B78)],
        ),
        backup: LinearGradient(
          colors: <Color>[Color(0xFF9A7B1C), Color(0xFFF3D27A)],
        ),
        appBar: darkPrimaryGradient,
        paidStatus: LinearGradient(
          colors: <Color>[Color(0xFF059669), Color(0xFF10B981)],
        ),
        partialStatus: LinearGradient(
          colors: <Color>[Color(0xFFD97706), Color(0xFFF59E0B)],
        ),
        overdueStatus: LinearGradient(
          colors: <Color>[Color(0xFFE11D48), Color(0xFFF43F5E)],
        ),
      ),
      shadows: AppShadows(
        tile: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.4),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
        card: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.55),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
        floating: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.65),
            blurRadius: 36,
            offset: const Offset(0, 18),
          ),
        ],
        glow: <BoxShadow>[
          BoxShadow(
            color: gold.withValues(alpha: 0.28),
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
    );
  }

  static ThemeData _buildTheme({
    required ColorScheme scheme,
    required Color scaffoldBackground,
    required Color inputFill,
    required AppGradients gradients,
    required AppShadows shadows,
  }) {
    final TextTheme baseTextTheme = ThemeData(
      brightness: scheme.brightness,
    ).textTheme;
    final TextTheme cairoTextTheme = GoogleFonts.cairoTextTheme(baseTextTheme)
        .apply(
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
          fontFamilyFallback: <String>['Inter', 'Roboto', 'Noto Sans Arabic'],
        )
        .copyWith(
          displayLarge: GoogleFonts.cairo(
            fontSize: 34,
            fontWeight: FontWeight.w800,
            letterSpacing: -1.2,
            color: scheme.onSurface,
            height: 1.1,
          ),
          displayMedium: GoogleFonts.cairo(
            fontSize: 28,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.6,
            color: scheme.onSurface,
            height: 1.15,
          ),
          headlineLarge: GoogleFonts.cairo(
            fontSize: 23,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
          headlineMedium: GoogleFonts.cairo(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
          headlineSmall: GoogleFonts.cairo(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
          ),
          titleLarge: GoogleFonts.cairo(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
          titleMedium: GoogleFonts.cairo(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
          titleSmall: GoogleFonts.cairo(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: scheme.onSurface,
          ),
          bodyLarge: GoogleFonts.cairo(
            fontSize: 14,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
            height: 1.4,
          ),
          bodyMedium: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: scheme.onSurface,
            height: 1.4,
          ),
          bodySmall: GoogleFonts.cairo(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: scheme.onSurfaceVariant,
            height: 1.4,
          ),
          labelLarge: GoogleFonts.cairo(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.2,
            color: scheme.onSurface,
          ),
          labelMedium: GoogleFonts.cairo(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
            color: scheme.onSurface,
          ),
        );

    final SystemUiOverlayStyle overlay = scheme.brightness == Brightness.dark
        ? SystemUiOverlayStyle.light.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: scaffoldBackground,
            systemNavigationBarIconBrightness: Brightness.light,
          )
        : SystemUiOverlayStyle.dark.copyWith(
            statusBarColor: Colors.transparent,
            systemNavigationBarColor: scaffoldBackground,
            systemNavigationBarIconBrightness: Brightness.dark,
          );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBackground,
      splashFactory: InkSparkle.splashFactory,
      visualDensity: const VisualDensity(horizontal: -1, vertical: -1),
      // انتقالات ناعمة بين الصفحات (تلاشي + انزلاق خفيف).
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      extensions: <ThemeExtension<dynamic>>[
        gradients,
        shadows,
        const AppRadii(),
      ],
      textTheme: cairoTextTheme,
      iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
      primaryIconTheme: const IconThemeData(color: Colors.white, size: 22),
      appBarTheme: AppBarTheme(
        centerTitle: true,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: scheme.onSurface,
        iconTheme: IconThemeData(color: scheme.onSurface, size: 22),
        actionsIconTheme: IconThemeData(color: scheme.onSurface, size: 22),
        titleTextStyle: cairoTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
        ),
        systemOverlayStyle: overlay,
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        elevation: 0,
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.secondary.withValues(alpha: 0.30),
        indicatorShape: const StadiumBorder(),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        labelTextStyle: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          final bool selected = s.contains(WidgetState.selected);
          return cairoTextTheme.labelMedium?.copyWith(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            fontWeight: FontWeight.w800,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          final bool selected = s.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? scheme.primary : scheme.onSurfaceVariant,
            size: selected ? 24 : 22,
          );
        }),
      ),
      drawerTheme: DrawerThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.horizontal(left: Radius.circular(28)),
        ),
        width: 292,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.primary,
        textColor: scheme.onSurface,
        titleTextStyle: cairoTextTheme.titleMedium,
        subtitleTextStyle: cairoTextTheme.bodySmall,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
        minVerticalPadding: 2,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        selectedItemColor: scheme.primary,
        unselectedItemColor: scheme.onSurfaceVariant,
        selectedIconTheme: const IconThemeData(size: 24),
        unselectedIconTheme: const IconThemeData(size: 21),
        showUnselectedLabels: true,
        type: BottomNavigationBarType.fixed,
      ),
      cardTheme: CardThemeData(
        color: scheme.surface,
        elevation: 0,
        shadowColor: Colors.black.withValues(alpha: 0.12),
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: gold.withValues(alpha: 0.28)),
        ),
        surfaceTintColor: Colors.transparent,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        titleTextStyle: cairoTextTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w800,
        ),
        contentTextStyle: cairoTextTheme.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: scheme.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: scheme.surface,
        elevation: 0,
        showDragHandle: true,
        dragHandleColor: scheme.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: scheme.primary,
          foregroundColor: scheme.onPrimary,
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: cairoTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
          foregroundColor: scheme.primary,
          side: BorderSide(color: scheme.primary.withValues(alpha: 0.3)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          textStyle: cairoTextTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: cairoTextTheme.labelLarge,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          foregroundColor: scheme.onSurface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: 8,
        focusElevation: 8,
        hoverElevation: 10,
        highlightElevation: 12,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: inputFill,
        floatingLabelStyle: TextStyle(color: scheme.primary),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 13,
        ),
        hintStyle: cairoTextTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        labelStyle: cairoTextTheme.bodyMedium?.copyWith(
          color: scheme.onSurfaceVariant,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.outline.withValues(alpha: 0.5)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(16),
          borderSide: BorderSide(color: scheme.error, width: 2),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: scheme.surfaceContainerHigh,
        selectedColor: scheme.primary.withValues(alpha: 0.16),
        secondarySelectedColor: scheme.primary,
        side: BorderSide.none,
        shape: const StadiumBorder(),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        labelStyle: cairoTextTheme.labelMedium,
        secondaryLabelStyle: cairoTextTheme.labelMedium?.copyWith(
          color: scheme.primary,
          fontWeight: FontWeight.w800,
        ),
        showCheckmark: false,
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll<OutlinedBorder>(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          textStyle: WidgetStatePropertyAll<TextStyle?>(
            cairoTextTheme.labelMedium,
          ),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: scheme.primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        labelStyle: cairoTextTheme.titleSmall,
        unselectedLabelStyle: cairoTextTheme.titleSmall,
        indicatorSize: TabBarIndicatorSize.label,
        indicator: UnderlineTabIndicator(
          borderSide: BorderSide(color: scheme.primary, width: 3),
          insets: const EdgeInsets.symmetric(horizontal: 24),
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: scheme.surfaceContainerHighest,
        circularTrackColor: scheme.surfaceContainerHighest,
      ),
      dividerTheme: DividerThemeData(
        color: scheme.outlineVariant,
        thickness: 1,
        space: 16,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: cairoTextTheme.bodyMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
        actionTextColor: scheme.tertiary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: scheme.inverseSurface,
          borderRadius: BorderRadius.circular(10),
        ),
        textStyle: cairoTextTheme.labelMedium?.copyWith(
          color: scheme.onInverseSurface,
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.selected)) return scheme.primary;
          return scheme.outline;
        }),
        trackColor: WidgetStateProperty.resolveWith((Set<WidgetState> s) {
          if (s.contains(WidgetState.selected)) {
            return scheme.primary.withValues(alpha: 0.3);
          }
          return scheme.surfaceContainerHigh;
        }),
      ),
    );
  }
}

extension ThemeContextX on BuildContext {
  AppGradients get appGradients =>
      Theme.of(this).extension<AppGradients>() ?? AppTheme.fallbackGradients;

  AppShadows get appShadows =>
      Theme.of(this).extension<AppShadows>() ??
      const AppShadows(
        tile: <BoxShadow>[],
        card: <BoxShadow>[],
        floating: <BoxShadow>[],
        glow: <BoxShadow>[],
      );

  AppRadii get appRadii =>
      Theme.of(this).extension<AppRadii>() ?? const AppRadii();
}
