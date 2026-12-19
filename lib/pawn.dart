import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'theme.dart';

/// 3D-looking pawn (gotiya). Anchor (0,0) = bottom center, y goes up (negative).
/// Units are board cells. Recorded once per color and reused every frame.
class Pawn {
  static final Map<int, ui.Picture> _cache = {};

  static ui.Picture picture(int colorIdx) => _cache.putIfAbsent(colorIdx, () => _record(kLudoColors[colorIdx]));

  static ui.Picture _record(Color col) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);

    final dark = shade(col, -0.3);
    final mid = col;
    final light = shade(col, 0.28);

    LinearGradient hGrad(List<Color> colors) =>
        LinearGradient(begin: Alignment.centerLeft, end: Alignment.centerRight, colors: colors);

    // base disc
    final baseRect = Rect.fromCenter(center: const Offset(0, -0.07), width: 0.68, height: 0.26);
    c.drawOval(baseRect, Paint()..shader = hGrad([dark, light, dark]).createShader(baseRect));
    c.drawOval(
      baseRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.035
        ..color = Colors.white.withValues(alpha: 0.85),
    );

    // body (cone with concave sides)
    final body = Path()
      ..moveTo(-0.27, -0.09)
      ..cubicTo(-0.22, -0.30, -0.13, -0.42, -0.085, -0.62)
      ..lineTo(0.085, -0.62)
      ..cubicTo(0.13, -0.42, 0.22, -0.30, 0.27, -0.09)
      ..quadraticBezierTo(0, 0.04, -0.27, -0.09)
      ..close();
    const bodyRect = Rect.fromLTRB(-0.27, -0.62, 0.27, 0.0);
    c.drawPath(body, Paint()..shader = hGrad([light, mid, dark]).createShader(bodyRect));
    c.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.035
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.white.withValues(alpha: 0.85),
    );
    // body shine
    final shine = Path()
      ..moveTo(-0.15, -0.16)
      ..quadraticBezierTo(-0.11, -0.36, -0.05, -0.56);
    c.drawPath(
      shine,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 0.05
        ..color = Colors.white.withValues(alpha: 0.4),
    );

    // collar
    final collar = Rect.fromCenter(center: const Offset(0, -0.62), width: 0.34, height: 0.1);
    c.drawOval(collar, Paint()..shader = hGrad([dark, light, dark]).createShader(collar));
    c.drawOval(
      collar,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.03
        ..color = Colors.white.withValues(alpha: 0.8),
    );

    // head sphere
    const headC = Offset(0, -0.78);
    const headR = 0.21;
    final headRect = Rect.fromCircle(center: headC, radius: headR);
    c.drawCircle(
      headC,
      headR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          radius: 1.0,
          colors: [shade(col, 0.42), mid, shade(col, -0.34)],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(headRect),
    );
    c.drawCircle(
      headC,
      headR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.035
        ..color = Colors.white.withValues(alpha: 0.9),
    );
    c.drawOval(
      Rect.fromCenter(center: const Offset(-0.07, -0.86), width: 0.12, height: 0.07),
      Paint()..color = Colors.white.withValues(alpha: 0.75),
    );

    return rec.endRecording();
  }
}
