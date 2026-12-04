import 'dart:math' as math;

import 'package:cofre/core/design/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG 2.x contrast ratio (1..21).
double contrast(Color a, Color b) {
  final la = a.computeLuminance();
  final lb = b.computeLuminance();
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

class _Check {
  _Check(this.group, this.fg, this.bg, this.a, this.b, this.min);
  final String group, fg, bg;
  final Color a, b;
  final double min;
  double get ratio => contrast(a, b);
}

List<_Check> _checks(String theme, CofrePalette p) {
  final canvases = {
    'background': p.background,
    'surface': p.surface,
    'surfaceHigh': p.surfaceHigh,
  };
  final body = {
    'textPrimary': p.textPrimary,
    'textSecondary': p.textSecondary,
    'accentInk': p.accentInk,
    'positive': p.positive,
    'negative': p.negative,
    'warning': p.warning,
  };
  return [
    for (final f in body.entries)
      for (final c in canvases.entries)
        _Check('$theme text', f.key, c.key, f.value, c.value, 4.5),
    // Icons, input borders (colorScheme.outline) and placeholders.
    for (final c in canvases.entries)
      _Check('$theme UI', 'textMuted', c.key, p.textMuted, c.value, 3.0),
  ];
}

final _pastels = {
  'mint': CofreColors.mint,
  'lilac': CofreColors.lilac,
  'peach': CofreColors.peach,
  'sky': CofreColors.sky,
  'rose': CofreColors.rose,
  'sand': CofreColors.sand,
  'butter': CofreColors.butter,
  'slate': CofreColors.slate,
  'lime': CofreColors.lime, // "savings" category
};

void main() {
  final checks = [
    ..._checks('dark', CofrePalette.dark),
    ..._checks('light', CofrePalette.light),
    _Check(
      'brand',
      'onLime',
      'lime',
      CofreColors.onLime,
      CofreColors.lime,
      4.5,
    ),
    for (final e in _pastels.entries)
      _Check('brand', 'onPastel', e.key, CofreColors.onPastel, e.value, 4.5),
    for (final (i, stop) in CofreColors.cardGradient.colors.indexed)
      _Check(
        'brand',
        'onGradient',
        i == 0 ? 'indigo' : 'periwinkle',
        CofreColors.onGradient,
        stop,
        4.5,
      ),
  ];

  test('every color pair meets its WCAG minimum', () {
    final table = StringBuffer('\n${'check'.padRight(44)} ratio   min\n');
    for (final c in checks) {
      final name = '${c.group}: ${c.fg} on ${c.bg}';
      table.writeln(
        '${name.padRight(44)} ${c.ratio.toStringAsFixed(2).padLeft(5)}  '
        '${c.min.toStringAsFixed(1)}${c.ratio < c.min ? '  FAIL' : ''}',
      );
    }
    // Outline is a decorative hairline; reported, not asserted.
    for (final (theme, p) in [
      ('dark', CofrePalette.dark),
      ('light', CofrePalette.light),
    ]) {
      for (final (bg, color) in [
        ('background', p.background),
        ('surface', p.surface),
      ]) {
        final name = '$theme info: outline on $bg';
        table.writeln(
          '${name.padRight(44)} '
          '${contrast(p.outline, color).toStringAsFixed(2).padLeft(5)}     -',
        );
      }
    }
    debugPrint(table.toString());
    final failing = [
      for (final c in checks)
        if (c.ratio < c.min) '${c.group}: ${c.fg} on ${c.bg} = ${c.ratio}',
    ];
    expect(failing, isEmpty);
  });

  test('accent ink keeps the brand: lime in dark, darker ink in light', () {
    expect(CofrePalette.dark.accentInk, CofreColors.lime);
    expect(
      CofrePalette.light.accentInk.computeLuminance(),
      lessThan(CofreColors.lime.computeLuminance()),
    );
    expect(CofrePalette.dark.onAccentInk, CofreColors.onLime);
    expect(
      contrast(CofrePalette.light.onAccentInk, CofrePalette.light.accentInk),
      greaterThanOrEqualTo(4.5),
    );
  });

  test('palette lerp interpolates and copyWith overrides', () {
    final mid = CofrePalette.dark.lerp(CofrePalette.light, 0.5);
    expect(mid.background, isNot(CofrePalette.dark.background));
    expect(
      CofrePalette.dark.lerp(CofrePalette.light, 0).background,
      CofrePalette.dark.background,
    );
    expect(
      CofrePalette.dark.lerp(CofrePalette.light, 1).textPrimary,
      CofrePalette.light.textPrimary,
    );
    final c = CofrePalette.dark.copyWith(warning: CofreColors.lime);
    expect(c.warning, CofreColors.lime);
    expect(c.surface, CofrePalette.dark.surface);
  });
}
