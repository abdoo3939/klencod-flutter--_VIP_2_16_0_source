import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';
import 'premium_widgets.dart';

/// Standard top bar used by interior screens. Replaces the legacy heavy
/// gradient AppBar with a lighter, premium one (round leading icon, gradient
/// shader title, subtle separator).
class CustomAppBar extends StatelessWidget implements PreferredSizeWidget {
  const CustomAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.showDrawerButton = true,
    this.showBackButton = false,
    this.actions,
    this.onDrawerTap,
    this.onBackPressed,
  });

  final String title;
  final String? subtitle;
  final bool showDrawerButton;
  final bool showBackButton;
  final List<Widget>? actions;
  final VoidCallback? onDrawerTap;
  final VoidCallback? onBackPressed;

  @override
  Size get preferredSize =>
      Size.fromHeight(kToolbarHeight + (subtitle == null ? 16 : 32));

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    Widget? leading;
    if (showBackButton) {
      leading = _RoundIconButton(
        icon: Icons.arrow_back_rounded,
        gradient: gradients.primary,
        onTap: onBackPressed ?? () => Navigator.pop(context),
      );
    } else if (showDrawerButton) {
      leading = Builder(
        builder: (BuildContext context) => _RoundIconButton(
          icon: Icons.menu_rounded,
          gradient: gradients.primary,
          onTap: onDrawerTap ?? () => Scaffold.of(context).openDrawer(),
        ),
      );
    }

    return AppBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      toolbarHeight: kToolbarHeight + (subtitle == null ? 16 : 32),
      titleSpacing: 0,
      leadingWidth: leading == null ? 0 : 64,
      leading: leading == null
          ? null
          : Padding(
              padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
              child: leading,
            ),
      title: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            ShaderMask(
              shaderCallback: (Rect r) => gradients.primary.createShader(r),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.2,
                ),
              ),
            ),
            if (subtitle != null) ...<Widget>[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 12,
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: actions == null
          ? null
          : <Widget>[...actions!, const SizedBox(width: 8)],
    );
  }
}

class UnifiedTopBar extends StatelessWidget {
  const UnifiedTopBar({
    super.key,
    required this.title,
    this.subtitle,
    this.showDrawerButton = true,
    this.onDrawerTap,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final bool showDrawerButton;
  final VoidCallback? onDrawerTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: <Widget>[
          if (showDrawerButton) ...<Widget>[
            Builder(
              builder: (BuildContext context) => _RoundIconButton(
                icon: Icons.menu_rounded,
                gradient: gradients.primary,
                onTap: onDrawerTap ?? () => Scaffold.of(context).openDrawer(),
              ),
            ),
            const SizedBox(width: 14),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                ShaderMask(
                  shaderCallback: (Rect r) => gradients.primary.createShader(r),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -0.3,
                    ),
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

class UnifiedDrawer extends StatelessWidget {
  const UnifiedDrawer({
    super.key,
    required this.onLockNow,
    required this.onLogout,
    required this.onHome,
    required this.onSecurity,
    this.userName,
    this.userEmail,
  });

  final VoidCallback onLockNow;
  final VoidCallback onLogout;
  final VoidCallback onHome;
  final VoidCallback onSecurity;
  final String? userName;
  final String? userEmail;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;

    return Drawer(
      child: Container(
        decoration: BoxDecoration(color: scheme.surface),
        child: SafeArea(
          child: Column(
            children: <Widget>[
              Container(
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: gradients.primary,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppTheme.indigo.withValues(alpha: 0.32),
                      blurRadius: 22,
                      offset: const Offset(0, 12),
                    ),
                  ],
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: const Icon(
                        Icons.account_balance_wallet_rounded,
                        color: Colors.white,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            userName ?? 'سجلّي',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w900,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            userEmail ?? 'للمبيعات والمحاسبة والديون',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.85),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
                  children: <Widget>[
                    _DrawerItem(
                      icon: Icons.home_rounded,
                      title: 'الرئيسية',
                      onTap: () {
                        Navigator.pop(context);
                        onHome();
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.shield_outlined,
                      title: 'الحماية والأمان',
                      onTap: () {
                        Navigator.pop(context);
                        onSecurity();
                      },
                    ),
                    _DrawerItem(
                      icon: Icons.lock_outline_rounded,
                      title: 'قفل التطبيق الآن',
                      onTap: () {
                        Navigator.pop(context);
                        onLockNow();
                      },
                    ),
                    const SizedBox(height: 10),
                    Divider(color: scheme.outlineVariant),
                    const SizedBox(height: 10),
                    _DrawerItem(
                      icon: Icons.logout_rounded,
                      title: 'تسجيل الخروج',
                      isDestructive: true,
                      onTap: () {
                        Navigator.pop(context);
                        onLogout();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrawerItem extends StatelessWidget {
  const _DrawerItem({
    required this.icon,
    required this.title,
    required this.onTap,
    this.isDestructive = false,
  });

  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final bool isDestructive;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    final Color iconColor = isDestructive ? scheme.error : scheme.primary;
    final Gradient bg = isDestructive
        ? LinearGradient(
            colors: <Color>[
              scheme.error.withValues(alpha: 0.16),
              scheme.error.withValues(alpha: 0.06),
            ],
          )
        : LinearGradient(
            colors: <Color>[
              gradients.primary.colors.first.withValues(alpha: 0.18),
              gradients.primary.colors.last.withValues(alpha: 0.06),
            ],
          );

    return AnimatedScaleTap(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      scaleTo: 0.97,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: scheme.outlineVariant),
        ),
        child: Row(
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                gradient: bg,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                title,
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: isDestructive ? scheme.error : scheme.onSurface,
                  fontSize: 14,
                ),
              ),
            ),
            Icon(
              Icons.chevron_left_rounded,
              color: isDestructive ? scheme.error : scheme.onSurfaceVariant,
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.icon,
    required this.gradient,
    required this.onTap,
  });

  final IconData icon;
  final Gradient gradient;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final Color seed = (gradient is LinearGradient)
        ? (gradient as LinearGradient).colors.first
        : AppTheme.indigo;
    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.92,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(14),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: seed.withValues(alpha: 0.32),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Icon(icon, color: Colors.white, size: 22),
      ),
    );
  }
}
