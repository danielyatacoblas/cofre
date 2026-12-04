import 'package:material_ui/material_ui.dart';

/// Cofre design tokens: a premium fintech look in light and dark.
///
/// Colors, spacing, radii and motion live here so every screen reads from
/// the same source. Widgets never hard-code hex values.
///
/// [CofreColors] holds brand constants that look the same in both themes.
/// Anything that depends on the theme lives in [CofrePalette] and is read
/// with `context.palette`.
abstract final class CofreColors {
  // Brand
  static const lime = Color(0xFFF2E27A);
  static const onLime = Color(0xFF15150F);
  static const indigo = Color(0xFF4B48C9);
  static const lavender = Color(0xFF9D92FF);
  static const indigoDeep = Color(0xFF2B2A7A);

  /// End of the balance card gradient: darker than [lavender] so
  /// [onGradient] text keeps 4.5:1.
  static const periwinkle = Color(0xFF665ADE);

  /// Text and icons on [cardGradient], in both themes.
  static const onGradient = Color(0xFFF5F5F7);

  /// Receipt paper in illustrations.
  static const paper = Color(0xFFF5F5F7);

  // Category pastels
  static const mint = Color(0xFFA8E6CF);
  static const lilac = Color(0xFFC9B6FF);
  static const peach = Color(0xFFFFC9A8);
  static const sky = Color(0xFFA7D8FF);
  static const rose = Color(0xFFFFB3C7);
  static const sand = Color(0xFFE8D5B5);
  static const butter = Color(0xFFF6E7A1);
  static const slate = Color(0xFFC4C7D4);

  /// Dark ink used on pastel cards.
  static const onPastel = Color(0xFF14141A);

  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [indigo, periwinkle],
  );
}

/// Theme-dependent colors. Registered as a [ThemeExtension] so a theme
/// change animates them together with the rest of [ThemeData].
@immutable
class CofrePalette extends ThemeExtension<CofrePalette> {
  const CofrePalette({
    required this.background,
    required this.surface,
    required this.surfaceHigh,
    required this.outline,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accentInk,
    required this.positive,
    required this.negative,
    required this.warning,
  });

  // Canvas
  final Color background;
  final Color surface;
  final Color surfaceHigh;

  /// Hairlines and dividers (decorative, not a component boundary).
  final Color outline;

  // Text
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  /// Brand accent used as text, icon or stroke: lime on dark, olive on
  /// light (lime has no contrast on a white canvas).
  final Color accentInk;

  // Status
  final Color positive;
  final Color negative;
  final Color warning;

  static const dark = CofrePalette(
    background: Color(0xFF0B0B0F),
    surface: Color(0xFF16161D),
    surfaceHigh: Color(0xFF1F1F29),
    outline: Color(0xFF2A2A36),
    textPrimary: Color(0xFFF5F5F7),
    textSecondary: Color(0xFF9A9AA8),
    textMuted: Color(0xFF6B6B78),
    accentInk: CofreColors.lime,
    positive: Color(0xFF7FE0B0),
    negative: Color(0xFFFF8A8A),
    warning: Color(0xFFFFC46B),
  );

  static const light = CofrePalette(
    background: Color(0xFFF6F6F8),
    surface: Color(0xFFFFFFFF),
    surfaceHigh: Color(0xFFEEEEF3),
    outline: Color(0xFFDCDCE4),
    textPrimary: Color(0xFF121218),
    textSecondary: Color(0xFF565664),
    textMuted: Color(0xFF767684),
    accentInk: Color(0xFF5C5300),
    positive: Color(0xFF13774A),
    negative: Color(0xFFC2283A),
    warning: Color(0xFF985400),
  );

  static CofrePalette of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;

  /// Ink on an [accentInk] fill (checkbox, selected states).
  Color get onAccentInk => accentInk.computeLuminance() > 0.4
      ? CofreColors.onLime
      : const Color(0xFFFFFFFF);

  @override
  CofrePalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceHigh,
    Color? outline,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? accentInk,
    Color? positive,
    Color? negative,
    Color? warning,
  }) => CofrePalette(
    background: background ?? this.background,
    surface: surface ?? this.surface,
    surfaceHigh: surfaceHigh ?? this.surfaceHigh,
    outline: outline ?? this.outline,
    textPrimary: textPrimary ?? this.textPrimary,
    textSecondary: textSecondary ?? this.textSecondary,
    textMuted: textMuted ?? this.textMuted,
    accentInk: accentInk ?? this.accentInk,
    positive: positive ?? this.positive,
    negative: negative ?? this.negative,
    warning: warning ?? this.warning,
  );

  @override
  CofrePalette lerp(covariant CofrePalette? other, double t) {
    if (other == null) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return CofrePalette(
      background: l(background, other.background),
      surface: l(surface, other.surface),
      surfaceHigh: l(surfaceHigh, other.surfaceHigh),
      outline: l(outline, other.outline),
      textPrimary: l(textPrimary, other.textPrimary),
      textSecondary: l(textSecondary, other.textSecondary),
      textMuted: l(textMuted, other.textMuted),
      accentInk: l(accentInk, other.accentInk),
      positive: l(positive, other.positive),
      negative: l(negative, other.negative),
      warning: l(warning, other.warning),
    );
  }
}

extension CofrePaletteContext on BuildContext {
  /// The active [CofrePalette]; dark if the theme has none registered.
  CofrePalette get palette =>
      Theme.of(this).extension<CofrePalette>() ?? CofrePalette.dark;
}

/// 4-pt spacing scale.
abstract final class CofreSpace {
  static const xxs = 4.0;
  static const xs = 8.0;
  static const sm = 12.0;
  static const md = 16.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const xxl = 48.0;

  /// Horizontal page padding.
  static const page = EdgeInsets.symmetric(horizontal: 20);
}

abstract final class CofreRadius {
  static const sm = 12.0;
  static const md = 18.0;
  static const lg = 24.0;
  static const xl = 32.0;
  static const pill = 999.0;

  static final card = BorderRadius.circular(lg);
  static final tile = BorderRadius.circular(md);
}

abstract final class CofreMotion {
  static const fast = Duration(milliseconds: 180);
  static const medium = Duration(milliseconds: 320);
  static const slow = Duration(milliseconds: 700);
  static const curve = Curves.easeOutCubic;
}

/// Font family. Sora is used when bundled under `assets/fonts/` (declared
/// in pubspec); otherwise Flutter falls back to the platform font. Cofre
/// never fetches fonts at runtime: the app has no network permission.
abstract final class CofreFonts {
  static const family = 'Sora';
  static const fallback = ['Roboto', 'SF Pro Display', 'sans-serif'];
}
