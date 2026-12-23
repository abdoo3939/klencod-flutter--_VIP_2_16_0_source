import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/app_theme.dart';

/// نص كامل لا يُقصّ بنقاط أبدًا (v2.13.0، نفس أسلوب الرئيسية v2.11.0):
/// يصغّر نفسه ليناسب عرضه على الشاشات الضيقة (360) ومع خط أكبر،
/// فيبقى الاسم/الرقم/المبلغ ظاهرًا كاملًا بدل «…».
class FitText extends StatelessWidget {
  const FitText(
    this.text, {
    super.key,
    required this.style,
    this.alignment = AlignmentDirectional.centerStart,
    this.textAlign,
  });

  final String text;
  final TextStyle style;
  final AlignmentGeometry alignment;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: Text(
        text,
        maxLines: 1,
        softWrap: false,
        textAlign: textAlign,
        style: style,
      ),
    );
  }
}

/// Tappable wrapper that gives every interactive surface a tactile micro-press
/// animation while keeping default semantics + ripple support.
class AnimatedScaleTap extends StatefulWidget {
  const AnimatedScaleTap({
    super.key,
    required this.child,
    required this.onTap,
    this.scaleTo = 0.97,
    this.duration = const Duration(milliseconds: 120),
    this.haptics = true,
    this.behavior = HitTestBehavior.opaque,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scaleTo;
  final Duration duration;
  final bool haptics;
  final HitTestBehavior behavior;

  @override
  State<AnimatedScaleTap> createState() => _AnimatedScaleTapState();
}

class _AnimatedScaleTapState extends State<AnimatedScaleTap> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled = widget.onTap != null;
    return Listener(
      behavior: widget.behavior,
      onPointerDown: enabled ? (_) => _setPressed(true) : null,
      onPointerUp: enabled ? (_) => _setPressed(false) : null,
      onPointerCancel: enabled ? (_) => _setPressed(false) : null,
      child: GestureDetector(
        behavior: widget.behavior,
        onTap: enabled
            ? () {
                if (widget.haptics) HapticFeedback.lightImpact();
                widget.onTap!();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? widget.scaleTo : 1.0,
          duration: widget.duration,
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}

/// Glass + tonal surface used as the base for cards, panels and stats.
class LuxeCard extends StatelessWidget {
  const LuxeCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderRadius,
    this.gradient,
    this.surfaceColor,
    this.border = true,
    this.shadow = true,
    this.onTap,
    this.glass = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double? borderRadius;
  final Gradient? gradient;
  final Color? surfaceColor;
  final bool border;
  final bool shadow;
  final VoidCallback? onTap;

  /// بطاقة زجاجية شفافة فاخرة (Blur خفيف) — للرئيسية.
  final bool glass;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppRadii radii = context.appRadii;
    final AppShadows shadows = context.appShadows;
    final double r = borderRadius ?? radii.xl;
    final bool dark = scheme.brightness == Brightness.dark;
    final BoxDecoration decoration = BoxDecoration(
      color: gradient == null
          ? (surfaceColor ??
                (glass
                    ? scheme.surface.withValues(alpha: dark ? 0.55 : 0.62)
                    : scheme.surface))
          : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(r),
      border: border
          ? Border.all(color: AppTheme.gold.withValues(alpha: 0.28), width: 1)
          : null,
      boxShadow: shadow ? shadows.card : null,
    );

    Widget body = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: decoration,
      padding: padding,
      child: child,
    );
    if (glass) {
      body = ClipRRect(
        borderRadius: BorderRadius.circular(r),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 14, sigmaY: 14),
          child: body,
        ),
      );
    }

    if (onTap == null) return body;
    return AnimatedScaleTap(onTap: onTap, child: body);
  }
}

/// A bold, colorful KPI card used on dashboards.
class KpiCard extends StatelessWidget {
  const KpiCard({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
    this.gradient,
    this.foreground,
    this.trend,
    this.onTap,
  });

  final IconData icon;
  final String label;
  final String value;
  final Gradient? gradient;
  final Color? foreground;
  final String? trend;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final AppGradients g = context.appGradients;
    final Gradient bg = gradient ?? g.primary;
    final Color fg = foreground ?? Colors.white;

    return AnimatedScaleTap(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: bg,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppTheme.goldBright.withValues(alpha: 0.55),
            width: 1.2,
          ),
          boxShadow: <BoxShadow>[
            BoxShadow(
              color: (bg is LinearGradient)
                  ? (bg.colors.first).withValues(alpha: 0.35)
                  : Colors.black.withValues(alpha: 0.18),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Stack(
          children: <Widget>[
            Positioned(
              right: -18,
              top: -22,
              child: _Halo(color: fg.withValues(alpha: 0.18), size: 100),
            ),
            Positioned(
              left: -28,
              bottom: -36,
              child: _Halo(color: fg.withValues(alpha: 0.10), size: 130),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: fg.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: fg, size: 20),
                    ),
                    if (trend != null) ...<Widget>[
                      const Spacer(),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: fg.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          trend!,
                          style: TextStyle(
                            color: fg,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                FitText(
                  label,
                  style: TextStyle(
                    color: fg.withValues(alpha: 0.85),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                FitText(
                  value,
                  style: TextStyle(
                    color: fg,
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    height: 1.1,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Soft circular halo used to add depth to gradient surfaces.
class _Halo extends StatelessWidget {
  const _Halo({required this.color, required this.size});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }
}

/// Header used at the top of a section / list.
class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.gradient,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Gradient? gradient;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final AppGradients gradients = context.appGradients;
    final Gradient bg = gradient ?? gradients.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: <Widget>[
          if (icon != null)
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                gradient: bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.goldBright.withValues(alpha: 0.6),
                ),
                boxShadow: <BoxShadow>[
                  BoxShadow(
                    color: (bg is LinearGradient)
                        ? bg.colors.first.withValues(alpha: 0.35)
                        : Colors.black.withValues(alpha: 0.12),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: Icon(icon, color: Colors.white, size: 18),
            ),
          if (icon != null) const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                FitText(
                  title,
                  style:
                      Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ) ??
                      const TextStyle(fontWeight: FontWeight.w800),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      color: scheme.onSurfaceVariant,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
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

/// Tonal pill used in filter rows.
class LuxeChip extends StatelessWidget {
  const LuxeChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final Color bg = selected
        ? scheme.primary.withValues(alpha: 0.16)
        : scheme.surfaceContainerHigh;
    final Color fg = selected ? scheme.primary : scheme.onSurfaceVariant;

    return AnimatedScaleTap(
      onTap: onTap,
      scaleTo: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected
                ? AppTheme.gold.withValues(alpha: 0.75)
                : scheme.outlineVariant.withValues(alpha: 0.6),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null) ...<Widget>[
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                color: fg,
                fontSize: 12,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w700,
              ),
            ),
            if (count != null) ...<Widget>[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primary.withValues(alpha: 0.22)
                      : scheme.surface,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$count',
                  style: TextStyle(
                    color: fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Compact icon badge with gradient + soft glow.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.gradient,
    this.size = 40,
    this.iconSize,
    this.color,
    this.padding,
  });

  final IconData icon;
  final Gradient? gradient;
  final double size;
  final double? iconSize;
  final Color? color;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    final Gradient bg = gradient ?? gradients.primary;
    final Color seed = (bg is LinearGradient) ? bg.colors.first : Colors.indigo;

    return Container(
      width: size,
      height: size,
      padding: padding,
      decoration: BoxDecoration(
        gradient: bg,
        borderRadius: BorderRadius.circular(size * 0.32),
        border: Border.all(color: AppTheme.goldBright.withValues(alpha: 0.55)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: seed.withValues(alpha: 0.32),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: Icon(icon, color: color ?? Colors.white, size: iconSize ?? 20),
    );
  }
}

/// Money / currency text with strong emphasis.
class MoneyText extends StatelessWidget {
  const MoneyText(this.text, {super.key, this.style, this.color, this.size});

  final String text;
  final TextStyle? style;
  final Color? color;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final TextStyle base = (style ?? Theme.of(context).textTheme.titleLarge!)
        .copyWith(
          color: color,
          fontSize: size ?? 16.5,
          fontWeight: FontWeight.w900,
          fontFeatures: const <ui.FontFeature>[ui.FontFeature.tabularFigures()],
        );
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(text, maxLines: 1, softWrap: false, style: base),
    );
  }
}

class GradientSurface extends StatelessWidget {
  const GradientSurface({
    super.key,
    required this.child,
    required this.gradient,
    this.padding = const EdgeInsets.all(14),
    this.radius = 20,
  });

  final Widget child;
  final Gradient gradient;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final Color seed = (gradient is LinearGradient)
        ? (gradient as LinearGradient).colors.first
        : AppTheme.indigo;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: gradient,
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: seed.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: child,
    );
  }
}

class GradientButton extends StatelessWidget {
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.padding = const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
    this.gradient,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final EdgeInsetsGeometry padding;
  final Gradient? gradient;

  @override
  Widget build(BuildContext context) {
    final AppGradients gradients = context.appGradients;
    final Gradient bg = gradient ?? gradients.primary;
    final bool enabled = onPressed != null && !loading;

    return AnimatedOpacity(
      duration: const Duration(milliseconds: 180),
      opacity: enabled ? 1 : 0.6,
      child: AnimatedScaleTap(
        onTap: enabled ? onPressed : null,
        scaleTo: 0.97,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: bg,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color:
                    ((bg is LinearGradient) ? bg.colors.first : AppTheme.indigo)
                        .withValues(alpha: 0.32),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          padding: padding,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (loading)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.4,
                    color: Colors.white,
                  ),
                )
              else if (icon != null)
                Icon(icon, color: Colors.white, size: 18),
              if (loading || icon != null) const SizedBox(width: 10),
              Flexible(
                child: FitText(
                  label,
                  alignment: Alignment.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 13.5,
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

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    required this.subtitle,
    this.icon = Icons.inbox_rounded,
  });

  final String title;
  final String subtitle;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            TweenAnimationBuilder<double>(
              duration: const Duration(milliseconds: 700),
              tween: Tween<double>(begin: 0.88, end: 1),
              curve: Curves.easeOutBack,
              builder: (_, double value, Widget? child) {
                return Transform.scale(scale: value, child: child);
              },
              child: Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: <Color>[
                      colors.primary.withValues(alpha: 0.16),
                      colors.primary.withValues(alpha: 0.04),
                    ],
                  ),
                ),
                child: Icon(icon, size: 38, color: colors.primary),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(color: colors.onSurfaceVariant, height: 1.5),
            ),
          ],
        ),
      ),
    );
  }
}

class GradientBorderFrame extends StatelessWidget {
  const GradientBorderFrame({
    super.key,
    required this.child,
    this.borderWidth = 2.5,
    this.borderRadius = 24.0,
    this.gradient,
    this.shadowColor,
    this.shadowBlur = 18.0,
    this.shadowOffset = 6.0,
  });

  final Widget child;
  final double borderWidth;
  final double borderRadius;
  final Gradient? gradient;
  final Color? shadowColor;
  final double shadowBlur;
  final double shadowOffset;

  @override
  Widget build(BuildContext context) {
    final Gradient usedGradient = gradient ?? AppTheme.primaryGradient;
    final Color usedShadowColor = shadowColor ?? usedGradient.colors.first;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: usedShadowColor.withValues(alpha: 0.22),
            blurRadius: shadowBlur,
            offset: Offset(0, shadowOffset),
          ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(borderRadius),
          gradient: usedGradient,
          border: Border.all(
            color: Colors.white.withValues(alpha: 0.18),
            width: 1,
          ),
        ),
        padding: EdgeInsets.all(borderWidth),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(borderRadius - borderWidth),
            color: Theme.of(context).colorScheme.surface,
          ),
          clipBehavior: Clip.antiAlias,
          child: child,
        ),
      ),
    );
  }
}

class AnimatedGradientBorder extends StatefulWidget {
  const AnimatedGradientBorder({
    super.key,
    required this.child,
    this.borderWidth = 2.5,
    this.borderRadius = 24.0,
    this.animationDuration = const Duration(seconds: 4),
  });

  final Widget child;
  final double borderWidth;
  final double borderRadius;
  final Duration animationDuration;

  @override
  State<AnimatedGradientBorder> createState() => _AnimatedGradientBorderState();
}

class _AnimatedGradientBorderState extends State<AnimatedGradientBorder>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.animationDuration,
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, Widget? child) {
        return Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: SweepGradient(
              startAngle: 0,
              endAngle: 6.28,
              transform: GradientRotation(_controller.value * 6.28),
              colors: const <Color>[
                AppTheme.indigo,
                AppTheme.royalBlue,
                AppTheme.skyBlue,
                AppTheme.gold,
                AppTheme.indigoSoft,
                AppTheme.indigo,
              ],
            ),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: AppTheme.indigo.withValues(alpha: 0.32),
                blurRadius: 22,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          padding: EdgeInsets.all(widget.borderWidth),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(
                widget.borderRadius - widget.borderWidth,
              ),
              color: Theme.of(context).colorScheme.surface,
            ),
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}

class SkeletonBox extends StatefulWidget {
  const SkeletonBox({super.key, this.height = 18, this.width, this.radius = 8});

  final double height;
  final double? width;
  final double radius;

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color base = Theme.of(context).colorScheme.surfaceContainerHigh;
    final Color highlight = Theme.of(
      context,
    ).colorScheme.surfaceContainerHighest;
    return AnimatedBuilder(
      animation: _controller,
      builder: (BuildContext context, _) {
        return Container(
          height: widget.height,
          width: widget.width,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.radius),
            color: Color.lerp(base, highlight, _controller.value),
          ),
        );
      },
    );
  }
}

/// دخول ناعم للبطاقات: تلاشي + انزلاق خفيف بتأخير متدرج حسب [index].
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({super.key, required this.child, this.index = 0});

  final Widget child;
  final int index;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  // دخول سريع لا يبطئ الصفحة: أول 9 بطاقات فقط، وبقية القائمة فورًا.
  late final int _delayMs = (widget.index.clamp(0, 8)) * 38;
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 320 + _delayMs),
  )..forward();
  late final Animation<double> _fade = CurvedAnimation(
    parent: _controller,
    curve: Interval(_delayMs / (320 + _delayMs), 1, curve: Curves.easeOut),
  );
  late final Animation<Offset> _slide =
      Tween<Offset>(begin: const Offset(0, 0.045), end: Offset.zero).animate(
        CurvedAnimation(
          parent: _controller,
          curve: Interval(
            _delayMs / (320 + _delayMs),
            1,
            curve: Curves.easeOutCubic,
          ),
        ),
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.index > 8 || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

/// أيقونة تنبض عند الضغط (تصغر وتميل قليلًا ثم ترجع بمرونة).
/// Listener فقط فلا تحجب ضغطة البطاقة حولها.
class PressBounce extends StatefulWidget {
  const PressBounce({super.key, required this.child});

  final Widget child;

  @override
  State<PressBounce> createState() => _PressBounceState();
}

class _PressBounceState extends State<PressBounce> {
  bool _pressed = false;

  void _set(bool v) {
    if (_pressed != v && mounted) setState(() => _pressed = v);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) => _set(true),
      onPointerUp: (_) => _set(false),
      onPointerCancel: (_) => _set(false),
      child: AnimatedScale(
        scale: _pressed ? 0.78 : 1.0,
        duration: Duration(milliseconds: _pressed ? 90 : 320),
        curve: _pressed ? Curves.easeOut : Curves.elasticOut,
        child: AnimatedRotation(
          turns: _pressed ? -0.03 : 0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      ),
    );
  }
}
