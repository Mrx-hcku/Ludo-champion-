import 'dart:math';

import 'package:flutter/material.dart';

import 'game_models.dart';
import 'theme.dart';

class Avatar extends StatelessWidget {
  final String? url;
  final String name;
  final double size;
  const Avatar({super.key, required this.url, required this.name, this.size = 44});

  Widget _initial() {
    final letter = name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
    final hue = (name.codeUnits.fold<int>(0, (a, b) => a + b) * 37) % 360;
    return Container(
      alignment: Alignment.center,
      color: HSLColor.fromAHSL(1, hue.toDouble(), 0.55, 0.45).toColor(),
      child: Text(letter,
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: size * 0.45)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: url == null
            ? _initial()
            : Image.network(url!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => _initial()),
      ),
    );
  }
}

class RingPainter extends CustomPainter {
  final double frac; // 0..1 remaining
  final Color color;
  final bool active;
  RingPainter(this.frac, this.color, this.active);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(3);
    canvas.drawArc(
      rect,
      0,
      2 * pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = color.withValues(alpha: active ? 0.25 : 0.5),
    );
    if (active) {
      final urgent = frac < 0.25;
      canvas.drawArc(
        rect,
        -pi / 2,
        2 * pi * frac,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = urgent ? Colors.redAccent : color,
      );
    }
  }

  @override
  bool shouldRepaint(RingPainter o) => o.frac != frac || o.color != color || o.active != active;
}

class PlayerCard extends StatelessWidget {
  final PlayerView p;
  final bool active;
  final bool isMe;
  final bool rightSide;
  final GameView view;
  final ValueNotifier<int> tick;
  final Widget? dice;

  const PlayerCard({
    super.key,
    required this.p,
    required this.active,
    required this.isMe,
    required this.rightSide,
    required this.view,
    required this.tick,
    this.dice,
  });

  @override
  Widget build(BuildContext context) {
    final color = kLudoColors[p.colorIdx];
    final avatar = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ValueListenableBuilder<int>(
          valueListenable: tick,
          builder: (_, __, ___) {
            double frac = 1;
            if (active && view.deadlineMs != null) {
              frac = ((view.deadlineMs! - DateTime.now().millisecondsSinceEpoch) / view.turnMs).clamp(0.0, 1.0);
            }
            return Container(
              width: 58,
              height: 58,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: active ? [BoxShadow(color: color.withValues(alpha: 0.7), blurRadius: 14, spreadRadius: 1)] : null,
              ),
              child: CustomPaint(
                painter: RingPainter(frac, color, active),
                child: Padding(
                  padding: const EdgeInsets.all(7),
                  child: Opacity(
                    opacity: p.connected ? 1 : 0.4,
                    child: Avatar(url: p.avatar, name: p.name, size: 44),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 3),
        SizedBox(
          width: 84,
          child: Text(
            isMe ? 'You' : (p.bot ? '${p.name} 🤖' : p.name),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: active ? FontWeight.bold : FontWeight.w500,
              color: active ? Colors.white : Colors.white70,
            ),
          ),
        ),
      ],
    );

    final children = <Widget>[
      avatar,
      if (dice != null) const SizedBox(width: 8),
      if (dice != null) dice!,
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: rightSide ? children.reversed.toList() : children,
    );
  }
}

class _PipPainter extends CustomPainter {
  final int? value;
  _PipPainter(this.value);

  static const _pos = <int, List<Offset>>{
    1: [Offset(.5, .5)],
    2: [Offset(.28, .28), Offset(.72, .72)],
    3: [Offset(.27, .27), Offset(.5, .5), Offset(.73, .73)],
    4: [Offset(.28, .28), Offset(.72, .28), Offset(.28, .72), Offset(.72, .72)],
    5: [Offset(.27, .27), Offset(.73, .27), Offset(.5, .5), Offset(.27, .73), Offset(.73, .73)],
    6: [Offset(.3, .25), Offset(.7, .25), Offset(.3, .5), Offset(.7, .5), Offset(.3, .75), Offset(.7, .75)],
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (value == null) return;
    final paint = Paint()..color = const Color(0xFF222222);
    for (final o in _pos[value]!) {
      canvas.drawCircle(Offset(o.dx * size.width, o.dy * size.height), size.width * (value == 1 ? 0.12 : 0.085), paint);
    }
  }

  @override
  bool shouldRepaint(_PipPainter o) => o.value != value;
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
      AnimationController(vsync: this, duration: const Duration(milliseconds: 800));
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 700))..repeat(reverse: true);
  final _rnd = Random();
  int _face = 1;
  int _lastShown = -1;

  @override
  void didUpdateWidget(DiceWidget old) {
    super.didUpdateWidget(old);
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
      onTap: widget.canTap ? widget.onTap : null,
      child: AnimatedBuilder(
        animation: Listenable.merge([_roll, _pulse]),
        builder: (context, _) {
          final r = _roll.value;
          final rolling = _roll.isAnimating && r < 0.85;
          int? shown;
          if (rolling) {
            final step = (r * 22).floor();
            if (step != _lastShown) {
              _lastShown = step;
              _face = 1 + _rnd.nextInt(6);
            }
            shown = _face;
          } else {
            shown = widget.value;
          }
          final rot = rolling ? r * 4 * pi : 0.0;
          final bounce = _roll.isAnimating ? 1 + 0.22 * sin(pi * r) : 1.0;
          final pulse = widget.canTap ? 1 + 0.07 * _pulse.value : 1.0;
          return Transform.scale(
            scale: bounce * pulse,
            child: Transform.rotate(
              angle: rot,
              child: Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.white, Color(0xFFD9D9E8)],
                  ),
                  border: Border.all(color: widget.canTap ? widget.color : Colors.white24, width: widget.canTap ? 3 : 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: (widget.canTap ? widget.color : Colors.black).withValues(alpha: widget.canTap ? 0.6 : 0.4),
                      blurRadius: widget.canTap ? 14 : 8,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: CustomPaint(painter: _PipPainter(shown)),
              ),
            ),
          );
        },
      ),
    );
  }
}
