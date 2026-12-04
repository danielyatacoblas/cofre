import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Original vector illustrations drawn in code (no third-party images).
enum CofreArt { vault, receipt, tag }

/// Decorative by default: hidden from screen readers unless
/// [semanticLabel] is given.
class CofreIllustration extends StatelessWidget {
  const CofreIllustration(
    this.art, {
    super.key,
    this.size = 260,
    this.semanticLabel,
  });
  final CofreArt art;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final paint = CustomPaint(
      size: Size.square(size),
      painter: _ArtPainter(art, context.palette),
    );
    if (semanticLabel == null) return ExcludeSemantics(child: paint);
    return Semantics(image: true, label: semanticLabel, child: paint);
  }
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.art, this.palette);
  final CofreArt art;

  /// Ink strokes follow the theme so they stay visible on light canvases.
  final CofrePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = Offset(s / 2, s / 2);
    _backdrop(canvas, s, c);
    switch (art) {
      case CofreArt.vault:
        _lock(canvas, s, c);
      case CofreArt.receipt:
        _receipt(canvas, s, c);
      case CofreArt.tag:
        _tag(canvas, s, c);
    }
  }

  void _backdrop(Canvas canvas, double s, Offset c) {
    // Lavender blob.
    canvas.drawCircle(
      c.translate(-s * 0.12, -s * 0.06),
      s * 0.34,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [CofreColors.lavender, CofreColors.indigo],
        ).createShader(Rect.fromCircle(center: c, radius: s * 0.4)),
    );
    // Mint pill.
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: c.translate(s * 0.22, s * 0.26),
        width: s * 0.42,
        height: s * 0.16,
      ),
      Radius.circular(s * 0.08),
    );
    canvas.save();
    canvas.translate(pill.center.dx, pill.center.dy);
    canvas.rotate(-0.35);
    canvas.translate(-pill.center.dx, -pill.center.dy);
    canvas.drawRRect(pill, Paint()..color = CofreColors.mint);
    canvas.restore();
    // Peach dot and lime spark.
    canvas.drawCircle(
      c.translate(s * 0.3, -s * 0.3),
      s * 0.07,
      Paint()..color = CofreColors.peach,
    );
    _spark(canvas, c.translate(-s * 0.36, s * 0.3), s * 0.06);
    // Orbit line.
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: s * 0.46),
      -2.6,
      2.2,
      false,
      Paint()
        ..color = palette.textSecondary.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );
  }

  void _spark(Canvas canvas, Offset p, double r) {
    final path = Path();
    for (var i = 0; i < 8; i++) {
      final a = i * math.pi / 4;
      final rr = i.isEven ? r : r * 0.35;
      final pt = p + Offset(math.cos(a) * rr, math.sin(a) * rr);
      i == 0 ? path.moveTo(pt.dx, pt.dy) : path.lineTo(pt.dx, pt.dy);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = palette.accentInk);
  }

  void _lock(Canvas canvas, double s, Offset c) {
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: c.translate(0, s * 0.07),
        width: s * 0.38,
        height: s * 0.3,
      ),
      Radius.circular(s * 0.06),
    );
    final shackle = Paint()
      ..color = palette.textPrimary
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.045
      ..strokeCap = StrokeCap.round;
    final top = body.top;
    final path = Path()
      ..moveTo(c.dx - s * 0.11, top)
      ..lineTo(c.dx - s * 0.11, top - s * 0.08)
      ..arcToPoint(
        Offset(c.dx + s * 0.11, top - s * 0.08),
        radius: Radius.circular(s * 0.11),
      )
      ..lineTo(c.dx + s * 0.11, top);
    canvas.drawPath(path, shackle);
    canvas.drawRRect(body, Paint()..color = CofreColors.lime);
    // Keyhole.
    final k = body.center;
    canvas.drawCircle(
      k.translate(0, -s * 0.02),
      s * 0.03,
      Paint()..color = CofreColors.onLime,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: k.translate(0, s * 0.03),
          width: s * 0.025,
          height: s * 0.07,
        ),
        Radius.circular(s * 0.01),
      ),
      Paint()..color = CofreColors.onLime,
    );
  }

  void _receipt(Canvas canvas, double s, Offset c) {
    final w = s * 0.34;
    final h = s * 0.46;
    final left = c.dx - w / 2;
    final top = c.dy - h / 2;
    final path = Path()
      ..moveTo(left, top)
      ..lineTo(left + w, top)
      ..lineTo(left + w, top + h);
    const teeth = 6;
    for (var i = teeth; i > 0; i--) {
      final x = left + w * (i - 0.5) / teeth;
      path
        ..lineTo(x, top + h - s * 0.025)
        ..lineTo(left + w * (i - 1) / teeth, top + h);
    }
    path.close();
    canvas.drawPath(path, Paint()..color = CofreColors.paper);
    // Edge so the paper reads on a light canvas too.
    canvas.drawPath(
      path,
      Paint()
        ..color = palette.textPrimary.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = s * 0.006,
    );
    final ink = Paint()..color = CofreColors.onPastel.withValues(alpha: 0.75);
    for (var i = 0; i < 4; i++) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            left + s * 0.04,
            top + s * (0.06 + i * 0.07),
            w * (i.isEven ? 0.7 : 0.5),
            s * 0.025,
          ),
          Radius.circular(s * 0.01),
        ),
        ink,
      );
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(left + s * 0.04, top + h * 0.72, w * 0.8, s * 0.05),
        Radius.circular(s * 0.02),
      ),
      Paint()..color = CofreColors.lime,
    );
    // Scan frame corners.
    final frame = Paint()
      ..color = palette.accentInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.018
      ..strokeCap = StrokeCap.round;
    final r = Rect.fromCenter(center: c, width: w * 1.45, height: h * 1.3);
    final l = s * 0.07;
    for (final (p, dx, dy) in [
      (r.topLeft, 1.0, 1.0),
      (r.topRight, -1.0, 1.0),
      (r.bottomLeft, 1.0, -1.0),
      (r.bottomRight, -1.0, -1.0),
    ]) {
      canvas.drawLine(p, p.translate(l * dx, 0), frame);
      canvas.drawLine(p, p.translate(0, l * dy), frame);
    }
  }

  void _tag(Canvas canvas, double s, Offset c) {
    final tag = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: s * 0.3, height: s * 0.3),
      Radius.circular(s * 0.15),
    );
    canvas.drawRRect(tag, Paint()..color = palette.textPrimary);
    canvas.drawCircle(c, s * 0.05, Paint()..color = CofreColors.lime);
    final wave = Paint()
      ..color = palette.accentInk
      ..style = PaintingStyle.stroke
      ..strokeWidth = s * 0.022
      ..strokeCap = StrokeCap.round;
    for (var i = 1; i <= 3; i++) {
      final r = s * (0.17 + i * 0.07);
      final rect = Rect.fromCircle(center: c, radius: r);
      canvas.drawArc(rect, -0.6, 1.2, false, wave);
      canvas.drawArc(rect, math.pi - 0.6, 1.2, false, wave);
    }
  }

  @override
  bool shouldRepaint(covariant _ArtPainter old) =>
      old.art != art || old.palette != palette;
}
