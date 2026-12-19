import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_service.dart';
import 'board_widget.dart';
import 'dice3d.dart';
import 'game_models.dart';
import 'offline.dart';
import 'theme.dart';
import 'ui_widgets.dart';

class GameScreen extends StatefulWidget {
  final GameController c;
  final Future<void> Function() onLeave;
  const GameScreen({super.key, required this.c, required this.onLeave});

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> {
  final ValueNotifier<int> tick = ValueNotifier(0);
  Timer? _timer;
  Timer? _bubbleTimer;
  int _seenChat = 0;
  int _seenToast = 0;
  int unread = 0;
  ChatMsg? bubble;
  bool _chatOpen = false;
  bool? _tableOverride; // face-to-face mode for pass-and-play

  @override
  void initState() {
    super.initState();
    _seenChat = widget.c.chatSeq;
    _seenToast = widget.c.toastSeq;
    widget.c.addListener(_onCtl);
    _timer = Timer.periodic(const Duration(milliseconds: 150), (_) => tick.value++);
  }

  @override
  void dispose() {
    widget.c.removeListener(_onCtl);
    _timer?.cancel();
    _bubbleTimer?.cancel();
    tick.dispose();
    super.dispose();
  }

  void _onCtl() {
    if (!mounted) return;
    final c = widget.c;
    if (c.toastSeq != _seenToast) {
      _seenToast = c.toastSeq;
      if (c.toast != null) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(c.toast!), duration: const Duration(seconds: 2)));
      }
    }
    if (c.chatSeq != _seenChat) {
      _seenChat = c.chatSeq;
      if (!_chatOpen && c.chat.isNotEmpty) {
        setState(() {
          unread++;
          bubble = c.chat.last;
        });
        _bubbleTimer?.cancel();
        _bubbleTimer = Timer(const Duration(seconds: 3), () {
          if (mounted) setState(() => bubble = null);
        });
      }
    }
  }

  Future<void> _confirmLeave() async {
    final v = widget.c.view;
    if (v == null || v.status == 'finished') {
      await widget.onLeave();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Game chhodna hai?'),
        content: Text(widget.c.isOnline ? 'Aapki jagah bot khelega.' : 'Ye game yahin khatam ho jayega.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nahi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Haan, chhodo')),
        ],
      ),
    );
    if (ok == true) await widget.onLeave();
  }

  void _openChat() {
    setState(() {
      _chatOpen = true;
      unread = 0;
      bubble = null;
    });
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF231747),
      builder: (_) => _ChatSheet(c: widget.c),
    ).whenComplete(() {
      if (mounted) setState(() => _chatOpen = false);
    });
  }

  String _hint(GameView v) {
    if (v.status != 'playing') return '';
    final name = v.players[v.turn].name;
    if (v.turn == v.you) {
      if (v.phase == 'roll') return widget.c.isOnline ? 'Aapki baari! Dice dabao' : '$name ki baari! Dice dabao';
      if (v.phase == 'move') return v.validMoves.length > 1 ? 'Chamakte token pe tap karo' : '';
      return '';
    }
    return '$name khel raha hai...';
  }

  // Face-to-face mode: players sitting on the top side see their card upright.
  bool _table(GameView v) {
    if (widget.c.isOnline || v.players.isEmpty) return false;
    final humans = v.players.where((p) => !p.bot).length;
    return _tableOverride ?? humans >= 2;
  }

  bool _hintOnTop(GameView v) =>
      _table(v) && v.status == 'playing' && v.players[v.turn].colorIdx <= 1;

  Widget _hintBox(GameView v, bool top) {
    final onTop = _hintOnTop(v);
    final text = Text(top == onTop ? _hint(v) : '', style: const TextStyle(color: Colors.white70, fontSize: 13));
    return SizedBox(
      height: 22,
      child: Center(child: top ? Transform.rotate(angle: pi, child: text) : text),
    );
  }

  Widget _card(GameView v, int colorIdx, bool right) {
    final i = v.players.indexWhere((p) => p.colorIdx == colorIdx);
    if (i < 0) return const SizedBox(width: 1, height: 84);
    final active = v.status == 'playing' && i == v.turn;
    Widget? dice;
    if (active) {
      dice = DiceWidget(
        value: v.phase == 'roll' ? null : v.dice,
        rollId: widget.c.diceSeq,
        color: kLudoColors[colorIdx],
        canTap: i == v.you && v.phase == 'roll',
        onTap: widget.c.roll,
      );
    }
    final flip = _table(v) && colorIdx <= 1;
    final card = PlayerCard(
      p: v.players[i],
      active: active,
      isMe: widget.c.isOnline && i == v.you,
      rightSide: flip ? !right : right,
      view: v,
      tick: tick,
      dice: dice,
    );
    return flip ? Transform.rotate(angle: pi, child: card) : card;
  }

  Widget _content(GameView v) {
    final c = widget.c;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 2, 4, 0),
          child: Row(
            children: [
              IconButton(onPressed: _confirmLeave, icon: const Icon(Icons.arrow_back_rounded)),
              if (c.isOnline)
                GestureDetector(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: v.code));
                    ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Room code copy ho gaya'), duration: Duration(seconds: 1)));
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(20)),
                    child: Text('Room ${v.code}', style: const TextStyle(fontWeight: FontWeight.w600, letterSpacing: 1)),
                  ),
                ),
              const Spacer(),
              if (!c.isOnline && v.players.where((p) => !p.bot).length >= 2)
                IconButton(
                  tooltip: 'Aamne-saamne mode',
                  onPressed: () => setState(() => _tableOverride = !_table(v)),
                  icon: Icon(_table(v) ? Icons.screen_rotation_alt_rounded : Icons.stay_current_portrait_rounded),
                ),
              if (c.isOnline)
                Badge(
                  isLabelVisible: unread > 0,
                  label: Text('$unread'),
                  child: IconButton(onPressed: _openChat, icon: const Icon(Icons.chat_bubble_rounded)),
                ),
            ],
          ),
        ),
        if (c.isOnline && !c.connected)
          Container(
            width: double.infinity,
            color: Colors.orange.shade800,
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: const Text('Connection toot gaya, wapas jud rahe hain...',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [_card(v, 0, false), _card(v, 1, true)],
          ),
        ),
        if (_table(v)) _hintBox(v, true),
        Expanded(
          child: Center(
            child: AspectRatio(
              aspectRatio: 1,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: BoardView(view: v, onTapToken: c.move),
              ),
            ),
          ),
        ),
        _hintBox(v, false),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [_card(v, 3, false), _card(v, 2, true)],
          ),
        ),
      ],
    );
  }

  Widget _winOverlay(GameView v) {
    final w = v.winner!;
    final me = widget.c.isOnline && w == v.you;
    final name = v.players[w].name;
    return Positioned.fill(
      child: Container(
        color: Colors.black.withValues(alpha: 0.72),
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.4, end: 1.0),
            duration: const Duration(milliseconds: 700),
            curve: Curves.elasticOut,
            builder: (_, s, child) => Transform.scale(scale: s, child: child),
            child: Container(
              width: 280,
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: const Color(0xFF2B1B5E),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: kLudoColors[v.players[w].colorIdx], width: 3),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🏆', style: TextStyle(fontSize: 64)),
                  const SizedBox(height: 8),
                  Text(me ? 'Aap jeet gaye!' : '$name jeet gaya!',
                      textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 18),
                  FilledButton(onPressed: widget.onLeave, child: const Text('Home')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        body: Container(
          decoration: kBgDecoration,
          child: SafeArea(
            child: AnimatedBuilder(
              animation: widget.c,
              builder: (context, _) {
                final v = widget.c.view;
                if (v == null) return const SizedBox();
                return Stack(
                  children: [
                    _content(v),
                    if (bubble != null)
                      Positioned(
                        top: 50,
                        left: 24,
                        right: 24,
                        child: IgnorePointer(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(18),
                                boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8)],
                              ),
                              child: Text('${bubble!.name}: ${bubble!.text}',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: Colors.black87, fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ),
                      ),
                    if (v.winner != null && v.players.isNotEmpty) _winOverlay(v),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ chat

class _ChatSheet extends StatefulWidget {
  final GameController c;
  const _ChatSheet({required this.c});

  @override
  State<_ChatSheet> createState() => _ChatSheetState();
}

class _ChatSheetState extends State<_ChatSheet> {
  final _ctl = TextEditingController();
  static const _quick = ['😂', '😎', '👍', '😡', '🙏', 'GG', 'Wah!', 'Jaldi karo', 'Bach gaye 😅'];

  void _send(String t) {
    final s = t.trim();
    if (s.isEmpty) return;
    widget.c.sendChat(s);
    _ctl.clear();
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.55,
        child: Column(
          children: [
            const SizedBox(height: 10),
            Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
            Expanded(
              child: AnimatedBuilder(
                animation: widget.c,
                builder: (context, _) {
                  final msgs = widget.c.chat.reversed.toList();
                  final you = widget.c.view?.you ?? -1;
                  if (msgs.isEmpty) {
                    return const Center(child: Text('Abhi koi message nahi', style: TextStyle(color: Colors.white54)));
                  }
                  return ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.all(12),
                    itemCount: msgs.length,
                    itemBuilder: (_, i) {
                      final m = msgs[i];
                      final mine = m.from == you;
                      return Align(
                        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.symmetric(vertical: 3),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          constraints: const BoxConstraints(maxWidth: 260),
                          decoration: BoxDecoration(
                            color: mine ? const Color(0xFF7C4DFF) : Colors.white12,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!mine)
                                Text(m.name, style: const TextStyle(fontSize: 11, color: Colors.white60, fontWeight: FontWeight.w600)),
                              Text(m.text),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
            SizedBox(
              height: 40,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                children: [
                  for (final q in _quick)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: ActionChip(label: Text(q), onPressed: () => _send(q)),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctl,
                      maxLength: 80,
                      textInputAction: TextInputAction.send,
                      onSubmitted: _send,
                      decoration: InputDecoration(
                        counterText: '',
                        hintText: 'Message likho...',
                        filled: true,
                        fillColor: Colors.white10,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(onPressed: () => _send(_ctl.text), icon: const Icon(Icons.send_rounded)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------------ offline wrapper

class OfflineGameScreen extends StatefulWidget {
  final List<OfflineSeat> seats;
  const OfflineGameScreen({super.key, required this.seats});

  @override
  State<OfflineGameScreen> createState() => _OfflineGameScreenState();
}

class _OfflineGameScreenState extends State<OfflineGameScreen> {
  late final Offline off = Offline(widget.seats);

  @override
  void dispose() {
    off.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GameScreen(
      c: off,
      onLeave: () async {
        await off.leave();
        if (context.mounted) Navigator.of(context).pop();
      },
    );
  }
}
