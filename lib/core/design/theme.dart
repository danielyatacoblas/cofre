import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

TextTheme _textTheme(CofrePalette p) {
  TextStyle s(double size, FontWeight w, {double? height, double? ls}) =>
      TextStyle(
        fontFamily: CofreFonts.family,
        fontFamilyFallback: CofreFonts.fallback,
        fontSize: size,
        fontWeight: w,
        height: height,
        letterSpacing: ls,
        color: p.textPrimary,
      );
  return TextTheme(
    displayLarge: s(56, FontWeight.w700, height: 1.05, ls: -1.5),
    displayMedium: s(44, FontWeight.w700, height: 1.05, ls: -1.2),
    displaySmall: s(34, FontWeight.w700, height: 1.1, ls: -0.8),
    headlineLarge: s(30, FontWeight.w700, ls: -0.6),
    headlineMedium: s(26, FontWeight.w700, ls: -0.4),
    headlineSmall: s(22, FontWeight.w600, ls: -0.2),
    titleLarge: s(20, FontWeight.w600),
    titleMedium: s(16, FontWeight.w600),
    titleSmall: s(14, FontWeight.w600),
    bodyLarge: s(16, FontWeight.w400, height: 1.45),
    bodyMedium: s(14, FontWeight.w400, height: 1.45),
    bodySmall: s(
      12,
      FontWeight.w400,
      height: 1.4,
    ).copyWith(color: p.textSecondary),
    labelLarge: s(14, FontWeight.w600, ls: 0.2),
    labelMedium: s(
      12,
      FontWeight.w500,
      ls: 0.3,
    ).copyWith(color: p.textSecondary),
    labelSmall: s(
      11,
      FontWeight.w500,
      ls: 0.4,
    ).copyWith(color: p.textSecondary),
  );
}

/// Cofre theme for [brightness], built from [CofrePalette]. Brand fills
/// (lime buttons, indigo card, pastels) are shared by both themes.
ThemeData buildCofreTheme([Brightness brightness = Brightness.dark]) {
  final p = CofrePalette.of(brightness);
  final dark = brightness == Brightness.dark;
  final scheme = ColorScheme(
    brightness: brightness,
    primary: p.accentInk,
    onPrimary: p.onAccentInk,
    primaryContainer: CofreColors.indigo,
    onPrimaryContainer: CofreColors.onGradient,
    secondary: CofreColors.lavender,
    onSecondary: CofreColors.onPastel,
    tertiary: CofreColors.mint,
    onTertiary: CofreColors.onPastel,
    error: p.negative,
    onError: dark ? CofreColors.onPastel : p.surface,
    surface: p.background,
    onSurface: p.textPrimary,
    onSurfaceVariant: p.textSecondary,
    surfaceContainerLowest: p.background,
    surfaceContainerLow: p.surface,
    surfaceContainer: p.surface,
    surfaceContainerHigh: p.surfaceHigh,
    surfaceContainerHighest: p.surfaceHigh,
    outline: p.textMuted,
    outlineVariant: p.outline,
  );
  final text = _textTheme(p);
  final pill = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CofreRadius.pill),
  );
  const pillPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 16);
  // Light theme floats dialogs and menus on white; snackbars invert.
  final raised = dark ? p.surfaceHigh : p.surface;
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: p.background,
    textTheme: text,
    fontFamily: CofreFonts.family,
    fontFamilyFallback: CofreFonts.fallback,
    splashFactory: InkSparkle.splashFactory,
    extensions: [p],
    appBarTheme: AppBarTheme(
      backgroundColor: p.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      systemOverlayStyle: dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    ),
    cardTheme: CardThemeData(
      color: p.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: CofreRadius.card),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CofreColors.lime,
        foregroundColor: CofreColors.onLime,
        disabledBackgroundColor: p.surfaceHigh,
        shape: pill,
        padding: pillPadding,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: p.textPrimary,
        side: BorderSide(color: p.outline),
        shape: pill,
        padding: pillPadding,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: p.accentInk,
        shape: pill,
        textStyle: text.labelLarge,
      ),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: CofreColors.lime,
      foregroundColor: CofreColors.onLime,
      elevation: 0,
      highlightElevation: 0,
      shape: pill,
      extendedTextStyle: text.labelLarge,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.surface,
      labelStyle: text.bodyMedium?.copyWith(color: p.textSecondary),
      floatingLabelStyle: text.bodySmall?.copyWith(color: p.accentInk),
      helperStyle: text.bodySmall,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: BorderSide(color: p.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: BorderSide(color: p.accentInk, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: BorderSide(color: p.negative),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: p.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: CofreColors.lime,
      height: 72,
      labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? CofreColors.onLime
              : p.textSecondary,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: CofreColors.lime,
        selectedForegroundColor: CofreColors.onLime,
        foregroundColor: p.textSecondary,
        side: BorderSide(color: p.outline),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: p.surface,
      side: BorderSide(color: p.outline),
      shape: const StadiumBorder(),
      labelStyle: text.labelMedium?.copyWith(color: p.textPrimary),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: p.textSecondary,
      titleTextStyle: text.titleSmall,
      subtitleTextStyle: text.bodySmall,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: raised,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: CofreRadius.card),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: dark ? p.surfaceHigh : p.textPrimary,
      contentTextStyle: text.bodyMedium?.copyWith(
        color: dark ? p.textPrimary : p.surface,
      ),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: CofreRadius.tile),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CofreColors.onLime
            : p.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? CofreColors.lime : p.surfaceHigh,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) =>
            s.contains(WidgetState.selected) ? p.accentInk : Colors.transparent,
      ),
      checkColor: WidgetStatePropertyAll(p.onAccentInk),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: p.accentInk,
      linearTrackColor: p.surfaceHigh,
    ),
    dividerTheme: DividerThemeData(color: p.outline, thickness: 1),
    popupMenuTheme: PopupMenuThemeData(
      color: raised,
      shape: RoundedRectangleBorder(borderRadius: CofreRadius.tile),
      textStyle: text.bodyMedium,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
      },
    ),
  );
}
