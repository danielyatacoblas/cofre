import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

TextTheme _textTheme() {
  TextStyle s(double size, FontWeight w, {double? height, double? ls}) =>
      TextStyle(
        fontFamily: CofreFonts.family,
        fontFamilyFallback: CofreFonts.fallback,
        fontSize: size,
        fontWeight: w,
        height: height,
        letterSpacing: ls,
        color: CofreColors.textPrimary,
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
    ).copyWith(color: CofreColors.textSecondary),
    labelLarge: s(14, FontWeight.w600, ls: 0.2),
    labelMedium: s(
      12,
      FontWeight.w500,
      ls: 0.3,
    ).copyWith(color: CofreColors.textSecondary),
    labelSmall: s(
      11,
      FontWeight.w500,
      ls: 0.4,
    ).copyWith(color: CofreColors.textSecondary),
  );
}

/// The single Cofre theme. The product is dark-only by design; [brightness]
/// is kept so existing callers and golden tests can still pass it.
ThemeData buildCofreTheme([Brightness brightness = Brightness.dark]) {
  const scheme = ColorScheme(
    brightness: Brightness.dark,
    primary: CofreColors.lime,
    onPrimary: CofreColors.onLime,
    primaryContainer: CofreColors.indigo,
    onPrimaryContainer: CofreColors.textPrimary,
    secondary: CofreColors.lavender,
    onSecondary: CofreColors.onPastel,
    tertiary: CofreColors.mint,
    onTertiary: CofreColors.onPastel,
    error: CofreColors.negative,
    onError: CofreColors.onPastel,
    surface: CofreColors.background,
    onSurface: CofreColors.textPrimary,
    onSurfaceVariant: CofreColors.textSecondary,
    surfaceContainerLowest: CofreColors.background,
    surfaceContainerLow: CofreColors.surface,
    surfaceContainer: CofreColors.surface,
    surfaceContainerHigh: CofreColors.surfaceHigh,
    surfaceContainerHighest: CofreColors.surfaceHigh,
    outline: CofreColors.textMuted,
    outlineVariant: CofreColors.outline,
  );
  final text = _textTheme();
  final pill = RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(CofreRadius.pill),
  );
  const pillPadding = EdgeInsets.symmetric(horizontal: 24, vertical: 16);
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: CofreColors.background,
    textTheme: text,
    fontFamily: CofreFonts.family,
    fontFamilyFallback: CofreFonts.fallback,
    splashFactory: InkSparkle.splashFactory,
    appBarTheme: AppBarTheme(
      backgroundColor: CofreColors.background,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      centerTitle: false,
      titleTextStyle: text.titleLarge,
      systemOverlayStyle: SystemUiOverlayStyle.light,
    ),
    cardTheme: CardThemeData(
      color: CofreColors.surface,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: CofreRadius.card),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: CofreColors.lime,
        foregroundColor: CofreColors.onLime,
        disabledBackgroundColor: CofreColors.surfaceHigh,
        shape: pill,
        padding: pillPadding,
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: CofreColors.textPrimary,
        side: const BorderSide(color: CofreColors.outline),
        shape: pill,
        padding: pillPadding,
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: CofreColors.lime,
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
      fillColor: CofreColors.surface,
      labelStyle: text.bodyMedium?.copyWith(color: CofreColors.textSecondary),
      floatingLabelStyle: text.bodySmall?.copyWith(color: CofreColors.lime),
      helperStyle: text.bodySmall,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: const BorderSide(color: CofreColors.outline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: const BorderSide(color: CofreColors.lime, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: CofreRadius.tile,
        borderSide: const BorderSide(color: CofreColors.negative),
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: CofreColors.surface,
      surfaceTintColor: Colors.transparent,
      indicatorColor: CofreColors.lime,
      height: 72,
      labelTextStyle: WidgetStatePropertyAll(text.labelSmall),
      iconTheme: WidgetStateProperty.resolveWith(
        (s) => IconThemeData(
          color: s.contains(WidgetState.selected)
              ? CofreColors.onLime
              : CofreColors.textSecondary,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        selectedBackgroundColor: CofreColors.lime,
        selectedForegroundColor: CofreColors.onLime,
        foregroundColor: CofreColors.textSecondary,
        side: const BorderSide(color: CofreColors.outline),
      ),
    ),
    chipTheme: ChipThemeData(
      backgroundColor: CofreColors.surface,
      side: const BorderSide(color: CofreColors.outline),
      shape: const StadiumBorder(),
      labelStyle: text.labelMedium?.copyWith(color: CofreColors.textPrimary),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: CofreColors.textSecondary,
      titleTextStyle: text.titleSmall,
      subtitleTextStyle: text.bodySmall,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: CofreColors.surfaceHigh,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: CofreRadius.card),
      titleTextStyle: text.titleLarge,
      contentTextStyle: text.bodyMedium,
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: CofreColors.surfaceHigh,
      contentTextStyle: text.bodyMedium,
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: CofreRadius.tile),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CofreColors.onLime
            : CofreColors.textSecondary,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CofreColors.lime
            : CofreColors.surfaceHigh,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected)
            ? CofreColors.lime
            : Colors.transparent,
      ),
      checkColor: const WidgetStatePropertyAll(CofreColors.onLime),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: CofreColors.lime,
      linearTrackColor: CofreColors.surfaceHigh,
    ),
    dividerTheme: const DividerThemeData(
      color: CofreColors.outline,
      thickness: 1,
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: CofreColors.surfaceHigh,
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
