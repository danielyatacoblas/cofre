import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../format/money.dart';
import 'illustrations.dart';
import 'tokens.dart';

// ------------------------------------------------------------------- money

/// "S/ 1,234" big with ".56" smaller and dimmer, as on banking cards.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.cents, {
    super.key,
    this.style,
    this.currency = 'PEN',
    this.signed = false,
    this.color,
    this.semanticsPrefix,
  });

  final int cents;
  final TextStyle? style;
  final String currency;
  final bool signed;
  final Color? color;

  /// Read before the amount, e.g. "Saldo del mes".
  final String? semanticsPrefix;

  @override
  Widget build(BuildContext context) {
    final base = (style ?? Theme.of(context).textTheme.displaySmall!).copyWith(
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final full = formatMoney(cents, currency: currency, signed: signed);
    final dot = full.lastIndexOf('.');
    final whole = full.substring(0, dot);
    final decimals = full.substring(dot);
    final spoken = spokenMoney(cents, currency: currency, signed: signed);
    return Semantics(
      label: semanticsPrefix == null ? spoken : '$semanticsPrefix, $spoken',
      excludeSemantics: true,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: whole, style: base),
            TextSpan(
              text: decimals,
              style: base.copyWith(
                fontSize: (base.fontSize ?? 34) * 0.55,
                color: (color ?? base.color)?.withValues(alpha: 0.6),
              ),
            ),
          ],
        ),
        maxLines: 1,
        overflow: TextOverflow.fade,
        softWrap: false,
      ),
    );
  }
}

/// Counts up from the previous value to [cents] when it changes.
class AnimatedMoney extends StatelessWidget {
  const AnimatedMoney(
    this.cents, {
    super.key,
    this.style,
    this.color,
    this.duration = CofreMotion.slow,
    this.semanticsPrefix,
  });

  final int cents;
  final TextStyle? style;
  final Color? color;
  final Duration duration;
  final String? semanticsPrefix;

  @override
  Widget build(BuildContext context) {
    final spoken = spokenMoney(cents);
    // Screen readers get the final value once, not every animation frame.
    return Semantics(
      label: semanticsPrefix == null ? spoken : '$semanticsPrefix, $spoken',
      excludeSemantics: true,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: cents.toDouble()),
        duration: duration,
        curve: CofreMotion.curve,
        builder: (_, v, _) => MoneyText(v.round(), style: style, color: color),
      ),
    );
  }
}

// ------------------------------------------------------------------- cards

/// The hero card: indigo → lavender gradient with a subtle line texture.
class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.label,
    required this.cents,
    this.footer,
    this.heroTag = 'balance-card',
    this.animate = true,
  });

  final String label;
  final int cents;
  final Widget? footer;
  final String heroTag;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final amountStyle = text.displaySmall!.copyWith(
      color: CofreColors.onGradient,
      fontSize: 38,
    );
    return Hero(
      tag: heroTag,
      child: Material(
        color: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            gradient: CofreColors.cardGradient,
            borderRadius: BorderRadius.circular(CofreRadius.xl),
            boxShadow: [
              BoxShadow(
                color: CofreColors.indigo.withValues(alpha: 0.35),
                blurRadius: 32,
                offset: const Offset(0, 16),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(CofreRadius.xl),
            child: CustomPaint(
              painter: _CardTexturePainter(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 22, 24, 22),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The amount below reads the label with it.
                    ExcludeSemantics(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              label,
                              overflow: TextOverflow.ellipsis,
                              style: text.labelLarge?.copyWith(
                                color: CofreColors.onGradient,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.shield_moon_outlined,
                            color: CofreColors.onGradient,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: CofreSpace.sm),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: animate
                          ? AnimatedMoney(
                              cents,
                              style: amountStyle,
                              semanticsPrefix: label,
                            )
                          : MoneyText(
                              cents,
                              style: amountStyle,
                              semanticsPrefix: label,
                            ),
                    ),
                    if (footer != null) ...[
                      const SizedBox(height: CofreSpace.md),
                      footer!,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardTexturePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = Colors.white.withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    // Concentric arcs from the top-right corner.
    final c = Offset(size.width * 1.05, -size.height * 0.15);
    for (var r = 40.0; r < size.width * 1.4; r += 22) {
      canvas.drawCircle(c, r, line);
    }
    // Soft glow bottom-left.
    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: [Colors.white.withValues(alpha: 0.14), Colors.transparent],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.1, size.height),
              radius: size.width * 0.6,
            ),
          );
    canvas.drawRect(Offset.zero & size, glow);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Rounded surface used for sections; [color] defaults to the palette
/// surface.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(CofreSpace.md),
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) => Material(
    color: color ?? context.palette.surface,
    borderRadius: CofreRadius.card,
    child: InkWell(
      borderRadius: CofreRadius.card,
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// Pastel rounded card with an icon in a dark circle. Used for
/// transactions, templates and budgets.
class PastelTile extends StatelessWidget {
  const PastelTile({
    super.key,
    required this.color,
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.badge,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final IconData? badge;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const ink = CofreColors.onPastel;
    return Material(
      color: color,
      borderRadius: CofreRadius.card,
      child: InkWell(
        borderRadius: CofreRadius.card,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
          child: LayoutBuilder(
            builder: (context, box) => Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: ink,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: CofreSpace.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: text.titleSmall?.copyWith(color: ink),
                      ),
                      if (subtitle != null)
                        Text(
                          subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.bodySmall?.copyWith(
                            color: ink.withValues(alpha: 0.65),
                          ),
                        ),
                    ],
                  ),
                ),
                if (badge != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      badge,
                      size: 16,
                      color: ink.withValues(alpha: 0.6),
                    ),
                  ),
                if (trailing != null)
                  // Large text: shrink the amount instead of overflowing.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * 0.45),
                    child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- headings

class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action});
  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: CofreSpace.lg, bottom: CofreSpace.sm),
    child: LayoutBuilder(
      builder: (context, box) => Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          // Large text: the action wraps instead of pushing the title out.
          if (action != null)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
              child: action,
            ),
        ],
      ),
    ),
  );
}

/// Round icon button on a surface circle (app bar actions).
class CircleIconButton extends StatelessWidget {
  const CircleIconButton({
    super.key,
    required this.icon,
    required this.onPressed,
    required this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final String tooltip;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      backgroundColor: context.palette.surface,
      foregroundColor: context.palette.textPrimary,
      fixedSize: const Size.square(48),
    ),
    icon: Icon(icon, size: 20),
  );
}

/// Small colored dot for chart legends.
class Dot extends StatelessWidget {
  const Dot(this.color, {super.key, this.size = 10});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

// ------------------------------------------------------------ empty states

/// A button shown by [EmptyState].
class EmptyStateAction {
  const EmptyStateAction(this.label, this.onPressed, {this.key, this.icon});
  final String label;
  final VoidCallback onPressed;
  final Key? key;
  final IconData? icon;
}

/// Illustrated empty or error state: art, title, one line of explanation
/// and up to two actions (the first one is the main one).
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.art,
    required this.title,
    required this.message,
    this.action,
    this.secondaryAction,
    this.artSize = 148,
  });

  final CofreArt art;
  final String title;
  final String message;
  final EmptyStateAction? action;
  final EmptyStateAction? secondaryAction;
  final double artSize;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget button(EmptyStateAction a, {required bool primary}) {
      final label = Text(a.label, textAlign: TextAlign.center);
      if (primary) {
        return a.icon == null
            ? FilledButton(key: a.key, onPressed: a.onPressed, child: label)
            : FilledButton.icon(
                key: a.key,
                onPressed: a.onPressed,
                icon: Icon(a.icon),
                label: label,
              );
      }
      return TextButton(key: a.key, onPressed: a.onPressed, child: label);
    }

    const padding = EdgeInsets.symmetric(
      horizontal: CofreSpace.lg,
      vertical: CofreSpace.md,
    );
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CofreIllustration(art, size: artSize),
        const SizedBox(height: CofreSpace.sm),
        Text(
          title,
          textAlign: TextAlign.center,
          style: text.titleMedium?.copyWith(color: context.palette.textPrimary),
        ),
        const SizedBox(height: CofreSpace.xxs),
        Text(
          message,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(
            color: context.palette.textSecondary,
          ),
        ),
        if (action != null) ...[
          const SizedBox(height: CofreSpace.md),
          button(action!, primary: true),
        ],
        if (secondaryAction != null) ...[
          const SizedBox(height: CofreSpace.xxs),
          button(secondaryAction!, primary: false),
        ],
      ],
    );
    // Inside a list it just takes its height; filling a screen it centres
    // and scrolls when large text does not fit.
    return LayoutBuilder(
      builder: (context, box) => box.hasBoundedHeight
          ? Center(
              child: SingleChildScrollView(padding: padding, child: content),
            )
          : Padding(padding: padding, child: content),
    );
  }
}

// ------------------------------------------------------------------ charts

class RingSegment {
  const RingSegment({required this.value, required this.color});
  final double value;
  final Color color;
}

/// Concentric activity-style rings: one ring per segment, its arc length is
/// its share of [total]. Animates on first build.
class RingsChart extends StatelessWidget {
  const RingsChart({
    super.key,
    required this.segments,
    required this.total,
    this.center,
    this.size = 200,
    this.animate = true,
  });

  final List<RingSegment> segments;
  final double total;
  final Widget? center;
  final double size;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    Widget paint(double t) => CustomPaint(
      size: Size.square(size),
      painter: _RingsPainter(segments, total, t),
      child: SizedBox.square(
        dimension: size,
        child: Center(child: center),
      ),
    );
    if (!animate) return paint(1);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: CofreMotion.slow,
      curve: CofreMotion.curve,
      builder: (_, t, _) => paint(t),
    );
  }
}

class _RingsPainter extends CustomPainter {
  _RingsPainter(this.segments, this.total, this.progress);
  final List<RingSegment> segments;
  final double total;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (segments.isEmpty || total <= 0) return;
    final n = segments.length;
    final maxR = size.width / 2;
    final stroke = math.min(14.0, maxR / (n * 1.9));
    final gap = stroke * 0.55;
    for (var i = 0; i < n; i++) {
      final r = maxR - stroke / 2 - i * (stroke + gap);
      if (r <= stroke) break;
      final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: r);
      final track = Paint()
        ..color = segments[i].color.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke;
      canvas.drawArc(rect, 0, math.pi * 2, false, track);
      final sweep =
          (segments[i].value / total).clamp(0.0, 1.0) * math.pi * 2 * progress;
      final arc = Paint()
        ..color = segments[i].color
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = stroke;
      canvas.drawArc(rect, -math.pi / 2, math.max(sweep, 0.02), false, arc);
    }
  }

  @override
  bool shouldRepaint(covariant _RingsPainter old) =>
      old.progress != progress || old.segments != segments;
}

/// Thin rounded progress bar in a category color.
class SlimProgress extends StatelessWidget {
  const SlimProgress({super.key, required this.value, required this.color});
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(CofreRadius.pill),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1).toDouble(),
      minHeight: 8,
      color: color,
      backgroundColor: color.withValues(alpha: 0.15),
    ),
  );
}
