import 'dart:math';

import 'package:flutter/material.dart';

// ---- tiny 3D math (no extra packages) ----
class _V {
  final double x, y, z;
  const _V(this.x, this.y, this.z);
}

class _R {
  final List<double> m; // 3x3 row-major
  _R(this.m);

  static final _R identity = _R(<double>[1, 0, 0, 0, 1, 0, 0, 0, 1]);
  static _R rx(double a) {
    final c = cos(a), s = sin(a);
    return _R(<double>[1, 0, 0, 0, c, -s, 0, s, c]);
  }

  static _R ry(double a) {
    final c = cos(a), s = sin(a);
    return _R(<double>[c, 0, s, 0, 1, 0, -s, 0, c]);
  }

  static _R rz(double a) {
    final c = cos(a), s = sin(a);
    return _R(<double>[c, -s, 0, s, c, 0, 0, 0, 1]);
  }

  _R mul(_R o) {
    final r = List<double>.filled(9, 0);
    for (var i = 0; i < 3; i++) {
      for (var j = 0; j < 3; j++) {
        var sum = 0.0;
        for (var k = 0; k < 3; k++) {
          sum += m[i * 3 + k] * o.m[k * 3 + j];
        }
        r[i * 3 + j] = sum;
      }
    }
    return _R(r);
  }

  _V apply(_V v) => _V(
        m[0] * v.x + m[1] * v.y + m[2] * v.z,
        m[3] * v.x + m[4] * v.y + m[5] * v.z,
        m[6] * v.x + m[7] * v.y + m[8] * v.z,
      );
}

class _Face {
  final int value;
  final _V n, u, v; // normal and two in-plane axes (u x v = n)
  const _Face(this.value, this.n, this.u, this.v);
}

const _faces = <_Face>[
  _Face(1, _V(0, 0, 1), _V(1, 0, 0), _V(0, 1, 0)),
  _Face(6, _V(0, 0, -1), _V(-1, 0, 0), _V(0, 1, 0)),
  _Face(2, _V(0, 1, 0), _V(1, 0, 0), _V(0, 0, -1)),
  _Face(5, _V(0, -1, 0), _V(1, 0, 0), _V(0, 0, 1)),
  _Face(3, _V(1, 0, 0), _V(0, 0, -1), _V(0, 1, 0)),
  _Face(4, _V(-1, 0, 0), _V(0, 0, 1), _V(0, 1, 0)),
];

// rotation that brings face `value` toward the viewer (+z)
final Map<int, _R> _faceRot = {
  1: _R.identity,
  6: _R.ry(pi),
  2: _R.rx(pi / 2),
  5: _R.rx(-pi / 2),
  3: _R.ry(-pi / 2),
  4: _R.ry(pi / 2),
};

const _pips = <int, List<Offset>>{
  1: [Offset(0, 0)],
  2: [Offset(-.5, .5), Offset(.5, -.5)],
  3: [Offset(-.5, .5), Offset(0, 0), Offset(.5, -.5)],
  4: [Offset(-.5, .5), Offset(.5, .5), Offset(-.5, -.5), Offset(.5, -.5)],
  5: [Offset(-.5, .5), Offset(.5, .5), Offset(0, 0), Offset(-.5, -.5), Offset(.5, -.5)],
  6: [Offset(-.5, .55), Offset(.5, .55), Offset(-.5, 0), Offset(.5, 0), Offset(-.5, -.55), Offset(.5, -.55)],
};

const double _cam = 5.0;

class _DicePainter extends CustomPainter {
  final _R rot;
  final double hop; // 0..1
  final Color accent;
  final bool glow;
  final double glowT;
  _DicePainter(this.rot, this.hop, this.accent, this.glow, this.glowT);

  @override
  void paint(Canvas c, Size size) {
    final w = size.width;
    final scale = w / 3.5;
    final cx = w / 2;
    final cy = size.height * 0.46 - hop * w * 0.34;
    final gy = size.height * 0.46 + w * 0.40;

    // ground shadow
    final sh = 1 - hop * 0.45;
    c.drawOval(
      Rect.fromCenter(center: Offset(cx, gy), width: w * 0.72 * sh, height: w * 0.17 * sh),
      Paint()..color = Colors.black.withValues(alpha: 0.3 * (1 - hop * 0.7)),
    );

    if (glow) {
      c.drawCircle(
        Offset(cx, cy),
        w * (0.5 + 0.05 * glowT),
        Paint()
          ..color = accent.withValues(alpha: 0.3 + 0.25 * glowT)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.13),
      );
    }

    Offset proj(_V p) {
      final s = _cam / (_cam - p.z);
      return Offset(cx + p.x * s * scale, cy - p.y * s * scale);
    }

    final vis = <List<Object>>[]; // [face, rotated normal]
    for (final f in _faces) {
      final rn = rot.apply(f.n);
      if (rn.z * _cam - 1 <= 0) continue;
      vis.add([f, rn]);
    }
    vis.sort((a, b) => (a[1] as _V).z.compareTo((b[1] as _V).z));

    for (final item in vis) {
      final f = item[0] as _Face;
      final rn = item[1] as _V;

      _V at(double a, double b) => rot.apply(_V(
            f.n.x + f.u.x * a + f.v.x * b,
            f.n.y + f.u.y * a + f.v.y * b,
            f.n.z + f.u.z * a + f.v.z * b,
          ));

      final path = Path();
      final corners = [at(-1, -1), at(1, -1), at(1, 1), at(-1, 1)].map(proj).toList();
      path.moveTo(corners[0].dx, corners[0].dy);
      for (var i = 1; i < 4; i++) {
        path.lineTo(corners[i].dx, corners[i].dy);
      }
      path.close();

      final light = (-0.35 * rn.x + 0.7 * rn.y + 0.62 * rn.z).clamp(0.0, 1.0);
      final t = (0.45 + 0.55 * light).clamp(0.0, 1.0);
      final base = Color.lerp(const Color(0xFF8A87A0), const Color(0xFFFFFCF2), t)!;
      final edge = Color.lerp(base, Colors.black, 0.4)!;

      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w * 0.11
          ..color = edge,
      );
      c.drawPath(path, Paint()..color = base);
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = w * 0.07
          ..color = base,
      );

      // pips
      final pipPaint = Paint()..color = const Color(0xFF26242F);
      for (final pc in _pips[f.value]!) {
        final pts = <Offset>[];
        for (var k = 0; k < 14; k++) {
          final ang = 2 * pi * k / 14;
          pts.add(proj(at(pc.dx + 0.19 * cos(ang), pc.dy + 0.19 * sin(ang))));
        }
        final pp = Path()..moveTo(pts[0].dx, pts[0].dy);
        for (var k = 1; k < pts.length; k++) {
          pp.lineTo(pts[k].dx, pts[k].dy);
        }
        pp.close();
        c.drawPath(pp, pipPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class DiceWidget extends StatefulWidget {
  final int? value;
  final int rollId;
  final Color color;
  final bool canTap;
  final VoidCallback onTap;
  const DiceWidget({
    super.key,
    required this.value,
    required this.rollId,
    required this.color,
    required this.canTap,
    required this.onTap,
  });

  @override
  State<DiceWidget> createState() => _DiceWidgetState();
}

class _DiceWidgetState extends State<DiceWidget> with TickerProviderStateMixin {
  late final AnimationController _roll =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..repeat(reverse: true);
  int _last = 6;

  @override
  void initState() {
    super.initState();
    if (widget.value != null) _last = widget.value!;
  }

  @override
  void didUpdateWidget(DiceWidget old) {
    super.didUpdateWidget(old);
    if (widget.value != null) _last = widget.value!;
    if (old.rollId != widget.rollId) _roll.forward(from: 0);
  }

  @override
  void dispose() {
    _roll.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.canTap ? widget.onTap : null,
      child: SizedBox(
        width: 68,
        height: 78,
        child: AnimatedBuilder(
          animation: Listenable.merge([_roll, _pulse]),
          builder: (context, _) {
            final rolling = _roll.isAnimating;
            final t = _roll.value;
            final value = widget.value ?? _last;
            final rk = _faceRot[value]!;
            final wob = sin(_pulse.value * pi);
            final wobble = widget.canTap && !rolling ? wob : 0.0;

            _R rot;
            double hop;
            if (rolling) {
              final e = Curves.easeOutCubic.transform(t);
              final k = 1 - e;
              final spin = _R.rz(k * 2.2 * pi).mul(_R.ry(k * 5.0 * pi)).mul(_R.rx(k * 6.0 * pi));
              final tilt = _R.rx(0.45).mul(_R.ry(-0.5));
              rot = tilt.mul(spin).mul(rk);
              hop = (pow(sin(t * pi * 3).abs(), 0.8) * pow(1 - t, 1.1)).toDouble();
            } else {
              final tilt = _R.rx(0.45 + 0.04 * wobble).mul(_R.ry(-0.5 + 0.07 * wobble));
              rot = tilt.mul(rk);
              hop = widget.canTap ? 0.09 * wob : 0.0;
            }
            return CustomPaint(
              painter: _DicePainter(rot, hop, widget.color, widget.canTap && !rolling, wob),
            );
          },
        ),
      ),
    );
  }
}
