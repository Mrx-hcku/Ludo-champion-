import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'board_geometry.dart';
import 'game_models.dart';
import 'theme.dart';

// ---------------------------------------------------------------- static board

class StaticBoardPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size size) {
    final s = size.width / 15;
    c.save();
    c.scale(s);

    final boardRect = RRect.fromRectAndRadius(const Rect.fromLTWH(0, 0, 15, 15), const Radius.circular(0.6));
    c.drawRRect(
      boardRect.shift(const Offset(0, 0.18)),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.4)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.35),
    );
    c.drawRRect(boardRect, Paint()..color = const Color(0xFFFFF8E7));
    c.clipRRect(boardRect);

    // corners
    const origins = [Offset(0, 0), Offset(9, 0), Offset(9, 9), Offset(0, 9)];
    for (var k = 0; k < 4; k++) {
      final col = kLudoColors[k];
      final rect = origins[k] & const Size(6, 6);
      c.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [shade(col, 0.08), shade(col, -0.12)],
          ).createShader(rect),
      );
      final inner = RRect.fromRectAndRadius(rect.deflate(1), const Radius.circular(0.55));
      c.drawRRect(inner, Paint()..color = const Color(0xFFFFF8E7));
      c.drawRRect(
        inner,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.08
          ..color = shade(col, -0.2).withValues(alpha: 0.5),
      );
      for (var t = 0; t < 4; t++) {
        final p = Geo.baseSlot(k, t);
        c.drawCircle(p, 0.62, Paint()..color = col.withValues(alpha: 0.28));
        c.drawCircle(
          p,
          0.62,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.07
            ..color = col.withValues(alpha: 0.8),
        );
      }
    }

    // track cells
    final cellFill = Paint()..color = Colors.white;
    final cellLine = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.04
      ..color = const Color(0xFFB8AEA0);
    for (var a = 0; a < 52; a++) {
      final r = Geo.track[a][0], cc = Geo.track[a][1];
      final rr = RRect.fromRectAndRadius(Rect.fromLTWH(cc + 0.03, r + 0.03, 0.94, 0.94), const Radius.circular(0.1));
      final startIdx = Geo.startCell.indexOf(a);
      c.drawRRect(rr, startIdx >= 0 ? (Paint()..color = kLudoColors[startIdx]) : cellFill);
      c.drawRRect(rr, cellLine);
    }
    // home columns
    for (var k = 0; k < 4; k++) {
      for (final h in Geo.homeCol[k]) {
        final rr = RRect.fromRectAndRadius(
            Rect.fromLTWH(h[1] + 0.03, h[0] + 0.03, 0.94, 0.94), const Radius.circular(0.1));
        c.drawRRect(rr, Paint()..color = kLudoColors[k]);
        c.drawRRect(rr, cellLine);
      }
    }
    // stars on safe cells
    for (final a in Geo.starCells) {
      final p = Geo.cell(Geo.track[a][0], Geo.track[a][1]);
      c.drawPath(_star(p, 0.34, 0.15), Paint()..color = const Color(0xFF9A8F80));
    }

    // center
    const tl = Offset(6, 6), tr = Offset(9, 6), br = Offset(9, 9), bl = Offset(6, 9), mid = Offset(7.5, 7.5);
    void tri(Offset a, Offset b, Color col) {
      final path = Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(mid.dx, mid.dy)
        ..close();
      c.drawPath(path, Paint()..color = col);
      c.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.05
          ..color = Colors.white,
      );
    }

    tri(tl, bl, kLudoColors[0]); // red (left)
    tri(tl, tr, kLudoColors[1]); // green (top)
    tri(tr, br, kLudoColors[2]); // yellow (right)
    tri(bl, br, kLudoColors[3]); // blue (bottom)

    c.restore();
  }

  Path _star(Offset c, double outer, double inner) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final r = i.isEven ? outer : inner;
      final ang = -pi / 2 + i * pi / 5;
      final p = Offset(c.dx + cos(ang) * r, c.dy + sin(ang) * r);
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    return path..close();
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// ---------------------------------------------------------------- animation model

class _Pose {
  final Offset pos;
  final double lift;
  final double scale;
  const _Pose(this.pos, [this.lift = 0, this.scale = 1]);
}

class _Motion {
  final List<Offset> pts;
  final double start; // ms
  final double stepMs;
  final double arc; // lift height
  final bool shrink;
  _Motion(this.pts, this.start, this.stepMs, this.arc, {this.shrink = false});

  double get end => start + stepMs * (pts.length - 1);

  _Pose at(double now) {
    final f = ((now - start) / stepMs).clamp(0.0, pts.length - 1.0);
    final i = f.floor();
    if (i >= pts.length - 1) return _Pose(pts.last);
    final u = f - i;
    final e = Curves.easeInOut.transform(u);
    final pos = Offset.lerp(pts[i], pts[i + 1], e)!;
    final s = sin(pi * u);
    final scale = shrink ? 1 - 0.25 * s : 1 + 0.22 * s;
    return _Pose(pos, s * arc, scale);
  }
}

class _Particle {
  final Offset origin;
  final double start;
  final Color color;
  final double seed;
  _Particle(this.origin, this.start, this.color, this.seed);
}

class _Draw {
  final int p, t;
  Offset pos;
  final double lift;
  double scale;
  final bool moving;
  final Color color;
  final bool highlight;
  _Draw(this.p, this.t, this.pos, this.lift, this.scale, this.moving, this.color, this.highlight);
}

// ---------------------------------------------------------------- board widget

class BoardView extends StatefulWidget {
  final GameView view;
  final void Function(int token) onTapToken;
  const BoardView({super.key, required this.view, required this.onTapToken});

  @override
  State<BoardView> createState() => _BoardViewState();
}

class _BoardViewState extends State<BoardView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final ValueNotifier<double> clock = ValueNotifier(0);
  final Map<int, List<_Motion>> _motions = {};
  final List<_Particle> _particles = [];

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((d) {
      final now = d.inMicroseconds / 1000.0;
      _motions.removeWhere((k, q) {
        q.removeWhere((m) => m.end < now - 50);
        return q.isEmpty;
      });
      _particles.removeWhere((p) => now - p.start > 800);
      clock.value = now;
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    clock.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(BoardView old) {
    super.didUpdateWidget(old);
    _diff(old.view, widget.view);
  }

  double _queueEnd(int key, double now) {
    final q = _motions[key];
    if (q == null || q.isEmpty) return now;
    return max(now, q.last.end);
  }

  void _diff(GameView a, GameView b) {
    if (a.players.length != b.players.length || b.players.isEmpty) return;
    final now = clock.value;
    var moverEnd = now;
    final captured = <List<int>>[]; // [p, t, oldRel]

    for (var p = 0; p < b.players.length; p++) {
      for (var t = 0; t < 4; t++) {
        final o = a.players[p].tokens[t];
        final n = b.players[p].tokens[t];
        if (o == n) continue;
        final ci = b.players[p].colorIdx;
        if (n == -1) {
          captured.add([p, t, o]);
          continue;
        }
        final pts = <Offset>[Geo.tokenPos(ci, o, t)];
        if (o == -1) {
          pts.add(Geo.tokenPos(ci, 0, t));
        } else {
          for (var r = o + 1; r <= n; r++) {
            pts.add(Geo.tokenPos(ci, r, t));
          }
        }
        final key = p * 4 + t;
        final start = _queueEnd(key, now);
        final m = _Motion(pts, start, 190, 0.5);
        _motions.putIfAbsent(key, () => []).add(m);
        moverEnd = max(moverEnd, m.end);
        // per-hop haptic
        for (var i = 1; i < pts.length; i++) {
          final delay = (start + 190.0 * i - now).round();
          Future.delayed(Duration(milliseconds: delay < 0 ? 0 : delay), HapticFeedback.selectionClick);
        }
      }
    }

    for (final c in captured) {
      final p = c[0], t = c[1], o = c[2];
      final ci = b.players[p].colorIdx;
      final key = p * 4 + t;
      final from = Geo.tokenPos(ci, o, t);
      final start = max(moverEnd, _queueEnd(key, now));
      _motions.putIfAbsent(key, () => []).add(_Motion([from, Geo.baseSlot(ci, t)], start, 520, 1.4, shrink: true));
      _particles.add(_Particle(from, start, kLudoColors[ci], Random().nextDouble() * 6.28));
      Future.delayed(Duration(milliseconds: max(0, (start - now).round())), HapticFeedback.heavyImpact);
    }
  }

  _Pose poseOf(int p, int t, double now) {
    final q = _motions[p * 4 + t];
    if (q != null && q.isNotEmpty) {
      for (final m in q) {
        if (now < m.start) return _Pose(m.pts.first);
        if (now < m.end) return m.at(now);
      }
      return _Pose(q.last.pts.last);
    }
    final pl = widget.view.players[p];
    return _Pose(Geo.tokenPos(pl.colorIdx, pl.tokens[t], t));
  }

  void _tap(Offset local, double w) {
    final v = widget.view;
    if (v.turn != v.you || v.phase != 'move' || v.status != 'playing') return;
    final u = w / 15;
    final pt = Offset(local.dx / u, local.dy / u);
    final now = clock.value;
    int? best;
    var bd = 0.8;
    for (final t in v.validMoves) {
      final d = (poseOf(v.you, t, now).pos - pt).distance;
      if (d < bd) {
        bd = d;
        best = t;
      }
    }
    if (best != null) widget.onTapToken(best);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, cons) {
      final w = cons.maxWidth;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (d) => _tap(d.localPosition, w),
        child: Stack(
          children: [
            RepaintBoundary(child: CustomPaint(size: Size.square(w), painter: StaticBoardPainter())),
            RepaintBoundary(child: CustomPaint(size: Size.square(w), painter: _DynPainter(this))),
          ],
        ),
      );
    });
  }
}

// ---------------------------------------------------------------- dynamic layer

class _DynPainter extends CustomPainter {
  final _BoardViewState s;
  _DynPainter(this.s) : super(repaint: s.clock);

  @override
  void paint(Canvas c, Size size) {
    final u = size.width / 15;
    final now = s.clock.value;
    c.save();
    c.scale(u);
    _turnGlow(c, now);
    _tokens(c, now);
    _particles(c, now);
    c.restore();
  }

  void _turnGlow(Canvas c, double now) {
    final v = s.widget.view;
    if (v.status != 'playing' || v.players.isEmpty) return;
    final k = v.players[v.turn].colorIdx;
    const origins = [Offset(0, 0), Offset(9, 0), Offset(9, 9), Offset(0, 9)];
    final a = 0.45 + 0.4 * sin(now / 260);
    final rect = RRect.fromRectAndRadius((origins[k] & const Size(6, 6)).deflate(0.1), const Radius.circular(0.4));
    c.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.28
        ..color = Colors.white.withValues(alpha: a.clamp(0.0, 1.0))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.18),
    );
    c.drawRRect(
      rect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.12
        ..color = kLudoColors[k].withValues(alpha: 0.9),
    );
  }

  void _tokens(Canvas c, double now) {
    final v = s.widget.view;
    if (v.players.isEmpty) return;
    final myTurn = v.turn == v.you && v.phase == 'move' && v.status == 'playing';
    final draws = <_Draw>[];
    for (var p = 0; p < v.players.length; p++) {
      final col = kLudoColors[v.players[p].colorIdx];
      for (var t = 0; t < 4; t++) {
        final pose = s.poseOf(p, t, now);
        final q = s._motions[p * 4 + t];
        final moving = q != null && q.isNotEmpty && now < q.last.end;
        final hl = myTurn && p == v.you && v.validMoves.contains(t) && !moving;
        draws.add(_Draw(p, t, pose.pos, pose.lift, pose.scale, moving, col, hl));
      }
    }
    // spread tokens that share a cell
    final groups = <String, List<_Draw>>{};
    for (final d in draws) {
      if (d.moving) continue;
      groups.putIfAbsent('${d.pos.dx.toStringAsFixed(2)},${d.pos.dy.toStringAsFixed(2)}', () => []).add(d);
    }
    for (final g in groups.values) {
      if (g.length < 2) continue;
      for (var i = 0; i < g.length; i++) {
        final ang = 2 * pi * i / g.length - pi / 4;
        g[i].pos = g[i].pos + Offset(cos(ang), sin(ang)) * 0.2;
        g[i].scale = 0.78;
      }
    }
    draws.sort((a, b) {
      if (a.moving != b.moving) return a.moving ? 1 : -1;
      return a.pos.dy.compareTo(b.pos.dy);
    });
    for (final d in draws) {
      _token(c, d, now);
    }
  }

  void _token(Canvas c, _Draw d, double now) {
    final r = 0.36 * d.scale;
    final ground = d.pos + const Offset(0, 0.2);
    c.drawOval(
      Rect.fromCenter(
        center: ground,
        width: r * 2 * (1 - (d.lift * 0.25).clamp(0.0, 0.5)),
        height: r * 0.8,
      ),
      Paint()
        ..color = Colors.black.withValues(alpha: 0.3 / (1 + d.lift))
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.08),
    );
    final center = d.pos + Offset(0, -d.lift - 0.1);
    final rect = Rect.fromCircle(center: center, radius: r);

    if (d.highlight) {
      final pr = r + 0.14 + 0.07 * sin(now / 170);
      c.drawCircle(
        center,
        pr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.1
          ..color = Colors.white.withValues(alpha: 0.95)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.05),
      );
    }
    c.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.4, -0.5),
          radius: 1.0,
          colors: [shade(d.color, 0.3), d.color, shade(d.color, -0.25)],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(rect),
    );
    c.drawCircle(
      center,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.07
        ..color = Colors.white,
    );
    c.drawCircle(
      center,
      r * 0.48,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.05
        ..color = Colors.white.withValues(alpha: 0.7),
    );
    c.drawOval(
      Rect.fromCenter(center: center + Offset(-r * 0.3, -r * 0.42), width: r * 0.6, height: r * 0.34),
      Paint()..color = Colors.white.withValues(alpha: 0.6),
    );
  }

  void _particles(Canvas c, double now) {
    for (final p in s._particles) {
      final age = now - p.start;
      if (age < 0 || age > 700) continue;
      final f = age / 700;
      for (var i = 0; i < 12; i++) {
        final ang = p.seed + i * 2 * pi / 12;
        final dist = Curves.easeOut.transform(f) * 1.7;
        final pos = p.origin + Offset(cos(ang), sin(ang)) * dist;
        c.drawCircle(
          pos,
          0.14 * (1 - f) + 0.02,
          Paint()..color = (i.isEven ? p.color : Colors.white).withValues(alpha: 1 - f),
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
