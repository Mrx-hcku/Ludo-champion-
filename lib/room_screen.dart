import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game_models.dart';
import 'game_screen.dart';
import 'net.dart';
import 'theme.dart';
import 'ui_widgets.dart';

/// Online room: lobby while waiting, game screen once started.
class RoomScreen extends StatefulWidget {
  const RoomScreen({super.key});

  @override
  State<RoomScreen> createState() => _RoomScreenState();
}

class _RoomScreenState extends State<RoomScreen> {
  bool _leaving = false;
  bool _popped = false;

  @override
  void initState() {
    super.initState();
    Net.i.addListener(_onNet);
  }

  @override
  void dispose() {
    Net.i.removeListener(_onNet);
    super.dispose();
  }

  void _onNet() {
    if (Net.i.view == null && !_leaving && !_popped) {
      _popped = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) Navigator.of(context).pop();
      });
    }
  }

  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    await Net.i.leave();
    if (mounted && !_popped) {
      _popped = true;
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Net.i,
      builder: (context, _) {
        final v = Net.i.view;
        if (v == null) return const Scaffold(body: SizedBox());
        if (v.status == 'waiting') return _Lobby(v: v, onLeave: _leave);
        return GameScreen(c: Net.i, onLeave: _leave);
      },
    );
  }
}

class _Lobby extends StatefulWidget {
  final GameView v;
  final Future<void> Function() onLeave;
  const _Lobby({required this.v, required this.onLeave});

  @override
  State<_Lobby> createState() => _LobbyState();
}

class _LobbyState extends State<_Lobby> {
  bool _busy = false;

  Future<void> _start(bool fill) async {
    setState(() => _busy = true);
    final err = await Net.i.startGame(fillBots: fill);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
  }

  @override
  Widget build(BuildContext context) {
    final v = widget.v;
    final isHost = v.you == 0;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) widget.onLeave();
      },
      child: Scaffold(
        body: Container(
          decoration: kBgDecoration,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      IconButton(onPressed: widget.onLeave, icon: const Icon(Icons.arrow_back_rounded)),
                      const SizedBox(width: 4),
                      Text(v.isPublic ? 'Quick Match' : 'Room Lobby',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (!v.isPublic)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(18)),
                      child: Column(
                        children: [
                          const Text('Dosto ko ye code bhejo', style: TextStyle(color: Colors.white60)),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(v.code, style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800, letterSpacing: 6)),
                              IconButton(
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: v.code));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Code copy ho gaya'), duration: Duration(seconds: 1)));
                                },
                                icon: const Icon(Icons.copy_rounded),
                              ),
                            ],
                          ),
                        ],
                      ),
                    )
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(18)),
                      child: const Column(
                        children: [
                          Text('Players dhundh rahe hain...', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                          SizedBox(height: 4),
                          Text('Room full hote hi ya 20 sec baad game shuru ho jayega',
                              textAlign: TextAlign.center, style: TextStyle(color: Colors.white60, fontSize: 12)),
                          SizedBox(height: 12),
                          LinearProgressIndicator(),
                        ],
                      ),
                    ),
                  const SizedBox(height: 18),
                  Text('Players ${v.members.length}/${v.maxPlayers}', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Expanded(
                    child: ListView.builder(
                      itemCount: v.maxPlayers,
                      itemBuilder: (_, i) {
                        if (i >= v.members.length) {
                          return Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: Colors.white24),
                            ),
                            child: const Text('Khaali jagah...', style: TextStyle(color: Colors.white38)),
                          );
                        }
                        final m = v.members[i];
                        return Container(
                          margin: const EdgeInsets.symmetric(vertical: 4),
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(16)),
                          child: Row(
                            children: [
                              Avatar(url: m.avatar, name: m.name, size: 40),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(i == v.you ? '${m.name} (You)' : m.name,
                                    overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w600)),
                              ),
                              if (i == 0)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(color: Colors.amber.shade700, borderRadius: BorderRadius.circular(8)),
                                  child: const Text('HOST', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.black)),
                                ),
                              const SizedBox(width: 8),
                              Icon(Icons.circle, size: 10, color: m.connected ? Colors.greenAccent : Colors.grey),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                  if (isHost) ...[
                    FilledButton(
                      onPressed: _busy || v.members.length < 2 ? null : () => _start(false),
                      child: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Game shuru karo')),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _start(true),
                      child: const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('Computer players ke saath shuru karo')),
                    ),
                  ] else
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Host ke game shuru karne ka wait hai...',
                          textAlign: TextAlign.center, style: TextStyle(color: Colors.white60)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
