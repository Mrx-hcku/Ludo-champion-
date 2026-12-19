import 'dart:math';

import 'package:flutter/services.dart';

import 'game_models.dart';
import 'ludo_logic.dart';

class OfflineSeat {
  final String name;
  final bool bot;
  final String? avatar;
  const OfflineSeat(this.name, {this.bot = false, this.avatar});
}

/// Offline game on one phone: any mix of humans (pass the phone) and computer players.
class Offline extends GameController {
  final List<OfflineSeat> seats;
  late final LocalGame g;
  bool _dead = false;
  int _lastHuman = 0;
  final _rnd = Random();

  int get n => seats.length;
  bool _bot(int i) => seats[i].bot;

  Offline(this.seats) {
    g = LocalGame(seats.length);
    final fh = seats.indexWhere((s) => !s.bot);
    _lastHuman = fh < 0 ? 0 : fh;
    _publish();
    if (_bot(0)) _after(1000, _doRoll);
  }

  void _publish() {
    if (!_bot(g.turn)) _lastHuman = g.turn;
    final players = <PlayerView>[
      for (var i = 0; i < n; i++)
        PlayerView(
          name: seats[i].name,
          colorIdx: g.colors[i],
          tokens: List<int>.from(g.tokens[i]),
          bot: seats[i].bot,
          avatar: seats[i].avatar,
        ),
    ];
    view = GameView(
      code: 'OFFLINE',
      status: g.winner != null ? 'finished' : 'playing',
      maxPlayers: n,
      isPublic: false,
      you: _lastHuman, // the human whose turn it is (so the board accepts their taps)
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
    if (!_bot(g.turn) && g.phase == 'roll' && g.winner == null) _doRoll();
  }

  @override
  void move(int token) {
    if (!_bot(g.turn) && g.phase == 'move' && g.valid.contains(token)) _doMove(token);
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
    final turn = g.turn;
    if (_bot(turn)) {
      _after(1000, () => _doMove(g.botPick(d, g.valid)));
    } else {
      final tk = g.tokens[turn];
      if (g.valid.map((t) => tk[t]).toSet().length == 1) {
        final t = g.valid.first;
        _after(500, () {
          if (g.turn == turn && g.phase == 'move') _doMove(t);
        });
      }
    }
  }

  void _doMove(int t) {
    final res = g.apply(t, g.dice!);
    g.valid = [];
    final steps = res.from == -1 ? 1 : (res.to - res.from).clamp(1, 6).toInt();
    final anim = 260 + 215 * steps + (res.captured.isNotEmpty ? 650 : 0);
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
      if (_bot(g.turn)) _after(anim + 1000, _doRoll);
    } else {
      _advance(anim);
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
      if (_bot(g.turn)) _after(1000, _doRoll);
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
