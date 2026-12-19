import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:socket_io_client/socket_io_client.dart' as sio;

import 'auth_service.dart';
import 'config.dart';
import 'game_models.dart';
import 'ludo_logic.dart';

String errText(String? code) {
  switch (code) {
    case 'ROOM_NOT_FOUND':
      return 'Room nahi mila, code check karo';
    case 'ROOM_FULL':
      return 'Room full hai';
    case 'GAME_STARTED':
      return 'Game shuru ho chuka hai';
    case 'ALREADY_IN_GAME':
      return 'Aap pehle se ek game mein ho';
    case 'HOST_ONLY':
      return 'Sirf host start kar sakta hai';
    case 'NOT_ENOUGH_PLAYERS':
      return 'Kam se kam 2 players chahiye';
    case 'TIMEOUT':
      return 'Dobara try karo';
    default:
      return 'Kuch gadbad hui (${code ?? 'unknown'})';
  }
}

/// Online game controller (singleton, one socket for the whole app).
class Net extends GameController {
  static final Net i = Net._();
  Net._();

  sio.Socket? _s;
  bool _connected = false;
  bool authFailed = false;
  Completer<bool>? _ready;
  String? _lastAutoSig;

  @override
  bool get isOnline => true;
  @override
  bool get connected => _connected;

  Future<bool> ensureConnected() {
    if (_connected && _s != null) return Future.value(true);
    if (_ready != null && !_ready!.isCompleted) return _ready!.future;
    _ready = Completer<bool>();
    authFailed = false;
    _s?.dispose();
    _create();
    _s!.connect();
    Future.delayed(const Duration(seconds: 90), () {
      if (_ready != null && !_ready!.isCompleted) _ready!.complete(false);
    });
    return _ready!.future;
  }

  void _create() {
    final s = sio.io(
      kServerUrl,
      sio.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': AuthService.token})
          .disableAutoConnect()
          .build(),
    );
    _s = s;

    s.on('connect', (_) {
      _connected = true;
      notifyListeners();
    });
    s.on('disconnect', (_) {
      _connected = false;
      notifyListeners();
    });
    s.on('connect_error', (e) {
      if ('$e'.contains('UNAUTHORIZED')) {
        authFailed = true;
        s.dispose();
        _s = null;
      }
      _connected = false;
      if (_ready != null && !_ready!.isCompleted) _ready!.complete(false);
      notifyListeners();
    });
    s.on('welcome', (_) {
      _connected = true;
      if (_ready != null && !_ready!.isCompleted) _ready!.complete(true);
      notifyListeners();
    });

    s.on('state_update', (d) {
      try {
        view = _parse(Map<String, dynamic>.from(d as Map));
        _maybeAuto();
        notifyListeners();
      } catch (e) {
        debugPrint('state parse error: $e');
      }
    });
    s.on('dice_rolled', (_) {
      diceSeq++;
      HapticFeedback.selectionClick();
      notifyListeners();
    });
    s.on('turn_skipped', (d) {
      if (d is Map && d['reason'] == 'three_sixes') showToast('Teen 6! Turn gaya');
    });
    s.on('bot_takeover', (d) {
      try {
        final idx = ((d as Map)['player'] as num).toInt();
        final name = view?.players[idx].name ?? 'Player';
        showToast('$name ki jagah ab bot khelega');
      } catch (_) {}
    });
    s.on('game_over', (_) => HapticFeedback.heavyImpact());
    s.on('chat', (d) {
      final m = Map<String, dynamic>.from(d as Map);
      chat.add(ChatMsg((m['from'] as num).toInt(), m['name'] as String, m['text'] as String));
      if (chat.length > 100) chat.removeAt(0);
      chatSeq++;
      notifyListeners();
    });
    s.on('chat_history', (d) {
      chat.clear();
      for (final x in (d as List)) {
        final m = Map<String, dynamic>.from(x as Map);
        chat.add(ChatMsg((m['from'] as num).toInt(), m['name'] as String, m['text'] as String));
      }
      notifyListeners();
    });
    s.on('room_closed', (_) {
      view = null;
      chat.clear();
      notifyListeners();
    });
  }

  GameView _parse(Map<String, dynamic> j) {
    final off = (j['serverTime'] as num).toDouble() - DateTime.now().millisecondsSinceEpoch;
    final ms = <MemberView>[
      for (final m in (j['members'] as List))
        MemberView(
          name: m['name'] as String,
          avatar: m['avatar'] as String?,
          connected: m['connected'] == true,
          bot: m['bot'] == true,
          left: m['left'] == true,
        ),
    ];
    final g = j['game'];
    final players = <PlayerView>[];
    var turn = 0;
    var phase = 'wait';
    int? dice;
    var valid = <int>[];
    double? dl;
    int? winner;
    if (g != null) {
      final pl = g['players'] as List;
      for (var i = 0; i < pl.length; i++) {
        final p = pl[i];
        players.add(PlayerView(
          name: p['name'] as String,
          colorIdx: Ludo.colorNames.indexOf(p['color'] as String),
          tokens: [for (final x in (p['tokens'] as List)) (x as num).toInt()],
          bot: p['bot'] == true,
          avatar: i < ms.length ? ms[i].avatar : null,
          connected: i < ms.length ? ms[i].connected : true,
        ));
      }
      turn = (g['turn'] as num).toInt();
      phase = g['phase'] as String;
      dice = (g['dice'] as num?)?.toInt();
      valid = [for (final x in (g['validMoves'] as List)) (x as num).toInt()];
      final d = g['deadline'];
      if (d != null) dl = (d as num).toDouble() - off;
      winner = (g['winner'] as num?)?.toInt();
    }
    return GameView(
      code: j['code'] as String,
      status: j['status'] as String,
      maxPlayers: (j['maxPlayers'] as num).toInt(),
      isPublic: j['isPublic'] == true,
      you: (j['you'] as num).toInt(),
      members: ms,
      players: players,
      turn: turn,
      phase: phase,
      dice: dice,
      validMoves: valid,
      deadlineMs: dl,
      turnMs: (j['turnMs'] as num).toInt(),
      winner: winner,
    );
  }

  // If every movable token is equivalent (e.g. only one), move automatically.
  void _maybeAuto() {
    final v = view;
    if (v == null || v.status != 'playing' || v.turn != v.you || v.phase != 'move') return;
    if (v.validMoves.isEmpty) return;
    final tk = v.players[v.turn].tokens;
    final positions = v.validMoves.map((t) => tk[t]).toSet();
    if (positions.length != 1) return;
    final sig = '${v.turn}-${v.dice}-${tk.join(",")}';
    if (sig == _lastAutoSig) return;
    _lastAutoSig = sig;
    final t = v.validMoves.first;
    Future.delayed(const Duration(milliseconds: 600), () {
      final c = view;
      if (c != null && c.turn == c.you && c.phase == 'move' && c.validMoves.contains(t)) {
        _emit('move_token', {'token': t});
      }
    });
  }

  void _emit(String ev, [Map<String, dynamic>? data]) {
    _s?.emitWithAck(ev, data ?? <String, dynamic>{}, ack: (_) {});
  }

  Future<Map<String, dynamic>> _call(String ev, [Map<String, dynamic>? data]) {
    final c = Completer<Map<String, dynamic>>();
    final s = _s;
    if (s == null) return Future.value(<String, dynamic>{'ok': false, 'error': 'TIMEOUT'});
    s.emitWithAck(ev, data ?? <String, dynamic>{}, ack: (res) {
      if (c.isCompleted) return;
      c.complete(res is Map ? Map<String, dynamic>.from(res) : <String, dynamic>{'ok': false, 'error': 'BAD_REPLY'});
    });
    return c.future.timeout(const Duration(seconds: 20),
        onTimeout: () => <String, dynamic>{'ok': false, 'error': 'TIMEOUT'});
  }

  /// returns error text or null on success
  Future<String?> _enter(String ev, Map<String, dynamic> d) async {
    var ok = await ensureConnected();
    for (var i = 0; i < 3 && !ok && !authFailed; i++) {
      await Future.delayed(const Duration(seconds: 2));
      ok = await ensureConnected();
    }
    if (!ok) return authFailed ? 'Login expire ho gaya, dobara login karo' : 'Internet check karo aur dobara try karo';
    final r = await _call(ev, d);
    if (r['ok'] == true) return null;
    return errText(r['error'] as String?);
  }

  Future<String?> quickMatch(int size) => _enter('quick_match', {'maxPlayers': size});
  Future<String?> createRoom(int size) => _enter('create_room', {'maxPlayers': size});
  Future<String?> joinRoom(String code) => _enter('join_room', {'code': code.trim().toUpperCase()});

  Future<String?> startGame({required bool fillBots}) async {
    final r = await _call('start_game', {'fillBots': fillBots});
    return r['ok'] == true ? null : errText(r['error'] as String?);
  }

  @override
  void roll() => _emit('roll_dice');

  @override
  void move(int token) => _emit('move_token', {'token': token});

  @override
  void sendChat(String text) => _emit('chat', {'text': text});

  @override
  Future<void> leave() async {
    if (_connected && _s != null) {
      try {
        await _call('leave_room');
      } catch (_) {}
    }
    view = null;
    chat.clear();
    chatSeq = 0;
    _lastAutoSig = null;
    notifyListeners();
  }

  void reset() {
    _s?.dispose();
    _s = null;
    _connected = false;
    view = null;
    chat.clear();
    notifyListeners();
  }
}
