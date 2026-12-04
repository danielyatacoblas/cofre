import 'package:material_ui/material_ui.dart';

/// Cofre design tokens: a dark, premium fintech look.
///
/// Colors, spacing, radii and motion live here so every screen reads from
/// the same source. Widgets never hard-code hex values.
abstract final class CofreColors {
  // Canvas
  static const background = Color(0xFF0B0B0F);
  static const surface = Color(0xFF16161D);
  static const surfaceHigh = Color(0xFF1F1F29);
  static const outline = Color(0xFF2A2A36);

  // Text
  static const textPrimary = Color(0xFFF5F5F7);
  static const textSecondary = Color(0xFF9A9AA8);
  static const textMuted = Color(0xFF6B6B78);

  // Brand
  static const lime = Color(0xFFF2E27A);
  static const onLime = Color(0xFF15150F);
  static const indigo = Color(0xFF4B48C9);
  static const lavender = Color(0xFF9D92FF);
  static const indigoDeep = Color(0xFF2B2A7A);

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

  // Status
  static const positive = Color(0xFF7FE0B0);
  static const negative = Color(0xFFFF8A8A);
  static const warning = Color(0xFFFFC46B);

  static const cardGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [indigo, lavender],
  );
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
