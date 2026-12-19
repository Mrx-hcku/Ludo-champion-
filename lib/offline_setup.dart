import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'game_screen.dart';
import 'ludo_logic.dart';
import 'offline.dart';
import 'theme.dart';

/// Choose how many players and who is human / computer. Works without internet.
class OfflineSetupScreen extends StatefulWidget {
  const OfflineSetupScreen({super.key});

  @override
  State<OfflineSetupScreen> createState() => _OfflineSetupScreenState();
}

class _OfflineSetupScreenState extends State<OfflineSetupScreen> {
  int _n = 2;
  final List<bool> _human = [true, false, false, false];
  late final List<TextEditingController> _names = List.generate(
    4,
    (i) => TextEditingController(text: i == 0 ? (AuthService.user?.name ?? 'Player 1') : 'Player ${i + 1}'),
  );

  @override
  void dispose() {
    for (final c in _names) {
      c.dispose();
    }
    super.dispose();
  }

  void _start() {
    if (!_human.take(_n).any((h) => h)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Kam se kam ek insaan player chuno')));
      return;
    }
    var bots = 0;
    final seats = <OfflineSeat>[];
    for (var i = 0; i < _n; i++) {
      if (_human[i]) {
        final nm = _names[i].text.trim();
        seats.add(OfflineSeat(nm.isEmpty ? 'Player ${i + 1}' : nm, avatar: i == 0 ? AuthService.user?.avatar : null));
      } else {
        bots++;
        seats.add(OfflineSeat('Computer $bots', bot: true));
      }
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => OfflineGameScreen(seats: seats)));
  }

  @override
  Widget build(BuildContext context) {
    final colors = Ludo.seats[_n]!;
    return Scaffold(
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
                    IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.arrow_back_rounded)),
                    const SizedBox(width: 4),
                    const Text('Offline Game', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  ],
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(8, 4, 8, 14),
                  child: Text('Dost ke saath ek hi phone pe baari-baari khelo, ya computer ke saath. Internet ki zarurat nahi.',
                      style: TextStyle(color: Colors.white60, fontSize: 12.5)),
                ),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment<int>(value: 2, label: Text('2 Player')),
                    ButtonSegment<int>(value: 3, label: Text('3 Player')),
                    ButtonSegment<int>(value: 4, label: Text('4 Player')),
                  ],
                  selected: {_n},
                  showSelectedIcon: false,
                  onSelectionChanged: (s) => setState(() => _n = s.first),
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: ListView.builder(
                    itemCount: _n,
                    itemBuilder: (_, i) {
                      final col = kLudoColors[colors[i]];
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 5),
                        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
                        decoration: BoxDecoration(
                          color: Colors.white10,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: col.withValues(alpha: 0.7), width: 1.5),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(radius: 11, backgroundColor: col),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _human[i]
                                  ? TextField(
                                      controller: _names[i],
                                      maxLength: 12,
                                      decoration: const InputDecoration(
                                        counterText: '',
                                        hintText: 'Naam',
                                        isDense: true,
                                        border: InputBorder.none,
                                      ),
                                    )
                                  : const Text('Computer 🤖', style: TextStyle(color: Colors.white70)),
                            ),
                            const SizedBox(width: 8),
                            SegmentedButton<bool>(
                              segments: const [
                                ButtonSegment<bool>(value: true, icon: Icon(Icons.person_rounded)),
                                ButtonSegment<bool>(value: false, icon: Icon(Icons.smart_toy_rounded)),
                              ],
                              selected: {_human[i]},
                              showSelectedIcon: false,
                              onSelectionChanged: (s) => setState(() => _human[i] = s.first),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                FilledButton.icon(
                  onPressed: _start,
                  icon: const Icon(Icons.play_arrow_rounded),
                  label: const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Game shuru karo')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
