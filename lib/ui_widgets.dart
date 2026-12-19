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
