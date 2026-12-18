import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'game_screen.dart';
import 'login_screen.dart';
import 'net.dart';
import 'profile_sheet.dart';
import 'room_screen.dart';
import 'theme.dart';
import 'ui_widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool _busy = false;
  bool _roomOpen = false;
  String? _status;
  int _onlineSize = 4;
  int _offlineSize = 2;
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    Net.i.addListener(_netChanged);
    _boot();
  }

  @override
  void dispose() {
    Net.i.removeListener(_netChanged);
    _code.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    setState(() => _status = 'Server se connect ho raha hai... (pehli baar 30-60 sec lag sakte hain)');
    final ok = await Net.i.ensureConnected();
    if (!mounted) return;
    if (Net.i.authFailed) {
      await _logout();
      return;
    }
    setState(() => _status = ok ? null : 'Server se connect nahi hua');
  }

  // auto-open the room if a game is already running (reconnect) or a room was joined
  void _netChanged() {
    if (!mounted) return;
    if (Net.i.view != null && !_roomOpen) {
      _roomOpen = true;
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RoomScreen())).then((_) {
        _roomOpen = false;
      });
    }
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(Future<String?> Function() f) async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await f();
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) _snack(err);
  }

  Future<void> _logout() async {
    Net.i.reset();
    await AuthService.signOut();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  Future<void> _confirmLogout() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Logout karna hai?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Nahi')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Logout')),
        ],
      ),
    );
    if (ok == true) await _logout();
  }

  Widget _sizePicker(int value, void Function(int) onChanged) {
    return SegmentedButton<int>(
      segments: const [
        ButtonSegment<int>(value: 2, label: Text('2 Player')),
        ButtonSegment<int>(value: 3, label: Text('3 Player')),
        ButtonSegment<int>(value: 4, label: Text('4 Player')),
      ],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }

  Widget _card({required String title, required IconData icon, required List<Widget> children}) {
    return Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: Colors.white12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Icon(icon, size: 20, color: Colors.white70),
            const SizedBox(width: 8),
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, letterSpacing: 1)),
          ]),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final u = AuthService.user;
    return Scaffold(
      body: Container(
        decoration: kBgDecoration,
        child: SafeArea(
          child: Stack(
            children: [
              SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        GestureDetector(
                          onTap: () async {
                            await showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              backgroundColor: const Color(0xFF231747),
                              builder: (_) => const ProfileSheet(),
                            );
                            if (mounted) setState(() {});
                          },
                          child: Row(
                            children: [
                              Avatar(url: u?.avatar, name: u?.name ?? '', size: 48),
                              const SizedBox(width: 12),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(u?.name ?? '', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                                  const Text('Profile badlo', style: TextStyle(fontSize: 12, color: Colors.white54)),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(onPressed: _confirmLogout, icon: const Icon(Icons.logout_rounded)),
                      ],
                    ),
                    const SizedBox(height: 18),
                    const Center(child: LudoLogo(size: 52)),
                    if (_status != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 14),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_status!.contains('ho raha'))
                              const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
                              ),
                            Flexible(
                              child: Text(_status!,
                                  textAlign: TextAlign.center, style: const TextStyle(color: Colors.white60, fontSize: 12)),
                            ),
                            if (!_status!.contains('ho raha'))
                              TextButton(onPressed: _boot, child: const Text('Retry')),
                          ],
                        ),
                      ),
                    _card(
                      title: 'ONLINE',
                      icon: Icons.public_rounded,
                      children: [
                        _sizePicker(_onlineSize, (v) => setState(() => _onlineSize = v)),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: _busy ? null : () => _run(() => Net.i.quickMatch(_onlineSize)),
                          icon: const Icon(Icons.bolt_rounded),
                          label: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Quick Match')),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _run(() => Net.i.createRoom(_onlineSize)),
                          icon: const Icon(Icons.group_add_rounded),
                          label: const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('Room banao (dosto ke liye)')),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                controller: _code,
                                textCapitalization: TextCapitalization.characters,
                                maxLength: 5,
                                decoration: InputDecoration(
                                  counterText: '',
                                  hintText: 'Room code',
                                  filled: true,
                                  fillColor: Colors.white10,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            FilledButton(
                              onPressed: _busy
                                  ? null
                                  : () {
                                      final c = _code.text.trim();
                                      if (c.length != 5) {
                                        _snack('5 akshar ka room code daalo');
                                        return;
                                      }
                                      _run(() => Net.i.joinRoom(c));
                                    },
                              child: const Text('Join'),
                            ),
                          ],
                        ),
                      ],
                    ),
                    _card(
                      title: 'OFFLINE',
                      icon: Icons.smart_toy_rounded,
                      children: [
                        _sizePicker(_offlineSize, (v) => setState(() => _offlineSize = v)),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(builder: (_) => OfflineGameScreen(players: _offlineSize)),
                          ),
                          icon: const Icon(Icons.play_arrow_rounded),
                          label: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Computer ke saath khelo')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_busy)
                Positioned.fill(
                  child: Container(
                    color: Colors.black45,
                    child: const Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 14),
                          Text('Ruko...'),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
