import 'dart:math';

import 'package:flutter/services.dart';

import 'game_models.dart';
import 'ludo_logic.dart';

/// Offline game: you (red) vs computer players.
class Offline extends GameController {
  final int n;
  final String myName;
  final String? myAvatar;
  late final LocalGame g;
  bool _dead = false;
  final _rnd = Random();

  Offline(this.n, {required this.myName, this.myAvatar}) {
    g = LocalGame(n);
    _publish();
  }

  void _publish() {
    final players = <PlayerView>[
      for (var i = 0; i < n; i++)
        PlayerView(
          name: i == 0 ? myName : 'Computer $i',
          colorIdx: g.colors[i],
          tokens: List<int>.from(g.tokens[i]),
          bot: i != 0,
          avatar: i == 0 ? myAvatar : null,
        ),
    ];
    view = GameView(
      code: 'OFFLINE',
      status: g.winner != null ? 'finished' : 'playing',
      maxPlayers: n,
      isPublic: false,
      you: 0,
      members: [for (final p in players) MemberView(name: p.name, avatar: p.avatar, bot: p.bot)],
      players: players,
      turn: g.turn,
      phase: g.phase,
      dice: g.dice,
      validMoves: List<int>.from(g.valid),
      deadlineMs: null,
      turnMs: 20000,
      winner: g.winner,
    );
    notifyListeners();
  }

  void _after(int ms, void Function() fn) {
    Future.delayed(Duration(milliseconds: ms), () {
      if (!_dead) fn();
    });
  }

  @override
  void roll() {
    if (g.turn == 0 && g.phase == 'roll' && g.winner == null) _doRoll();
  }

  @override
  void move(int token) {
    if (g.turn == 0 && g.phase == 'move' && g.valid.contains(token)) _doMove(token);
  }

  void _doRoll() {
    final d = 1 + _rnd.nextInt(6);
    g.dice = d;
    g.sixes = d == 6 ? g.sixes + 1 : 0;
    diceSeq++;
    HapticFeedback.selectionClick();
    if (g.sixes == 3) {
      showToast('Teen 6! Turn gaya');
      _advance(1300);
      return;
    }
    g.valid = g.validMoves(d);
    if (g.valid.isEmpty) {
      _advance(1300);
      return;
    }
    g.phase = 'move';
    _publish();
    if (g.turn != 0) {
      _after(900, () => _doMove(g.botPick(d, g.valid)));
    } else {
      final tk = g.tokens[0];
      if (g.valid.map((t) => tk[t]).toSet().length == 1) {
        final t = g.valid.first;
        _after(500, () {
          if (g.turn == 0 && g.phase == 'move') _doMove(t);
        });
      }
    }
  }

  void _doMove(int t) {
    final res = g.apply(t, g.dice!);
    g.valid = [];
    if (res.won) {
      g.winner = g.turn;
      g.phase = 'wait';
      HapticFeedback.heavyImpact();
      _publish();
      return;
    }
    if (res.extra) {
      g.phase = 'roll';
      _publish();
      if (g.turn != 0) _after(900, _doRoll);
    } else {
      _advance(700);
    }
  }

  void _advance(int ms) {
    g.phase = 'wait';
    g.valid = [];
    _publish();
    _after(ms, () {
      g.turn = (g.turn + 1) % n;
      g.phase = 'roll';
      g.dice = null;
      g.sixes = 0;
      _publish();
      if (g.turn != 0) _after(900, _doRoll);
    });
  }

  @override
  Future<void> leave() async {
    _dead = true;
  }

  @override
  void dispose() {
    _dead = true;
    super.dispose();
  }
}
