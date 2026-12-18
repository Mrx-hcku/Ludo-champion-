import 'package:flutter/foundation.dart';

class MemberView {
  final String name;
  final String? avatar;
  final bool connected, bot, left;
  const MemberView({required this.name, this.avatar, this.connected = true, this.bot = false, this.left = false});
}

class PlayerView {
  final String name;
  final int colorIdx;
  final List<int> tokens;
  final bool bot;
  final String? avatar;
  final bool connected;
  const PlayerView({
    required this.name,
    required this.colorIdx,
    required this.tokens,
    this.bot = false,
    this.avatar,
    this.connected = true,
  });
}

class ChatMsg {
  final int from;
  final String name, text;
  const ChatMsg(this.from, this.name, this.text);
}

class GameView {
  final String code;
  final String status; // waiting | playing | finished
  final int maxPlayers;
  final bool isPublic;
  final int you;
  final List<MemberView> members;
  final List<PlayerView> players;
  final int turn;
  final String phase; // roll | move | wait
  final int? dice;
  final List<int> validMoves;
  final double? deadlineMs; // epoch ms on this device
  final int turnMs;
  final int? winner;

  const GameView({
    required this.code,
    required this.status,
    required this.maxPlayers,
    required this.isPublic,
    required this.you,
    required this.members,
    required this.players,
    required this.turn,
    required this.phase,
    required this.dice,
    required this.validMoves,
    required this.deadlineMs,
    required this.turnMs,
    required this.winner,
  });
}

abstract class GameController extends ChangeNotifier {
  GameView? view;
  int diceSeq = 0;
  final List<ChatMsg> chat = [];
  int chatSeq = 0;
  String? toast;
  int toastSeq = 0;

  bool get isOnline => false;
  bool get connected => true;

  void roll();
  void move(int token);
  void sendChat(String text) {}
  Future<void> leave();

  void showToast(String m) {
    toast = m;
    toastSeq++;
    notifyListeners();
  }
}
