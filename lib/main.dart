import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_service.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  runApp(const LudoApp());
}

class LudoApp extends StatelessWidget {
  const LudoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ludo',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: const Gate(),
    );
  }
}

/// Decides: logged in -> Home, else Login.
class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  late Future<Restore> _f = AuthService.restore();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Restore>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: DecoratedBox(
              decoration: kBgDecoration,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LudoLogo(size: 64),
                    SizedBox(height: 28),
                    CircularProgressIndicator(),
                    SizedBox(height: 16),
                    Text('Server se connect ho raha hai...', style: TextStyle(color: Colors.white70)),
                    SizedBox(height: 4),
                    Text('Pehli baar 30-60 sec lag sakte hain', style: TextStyle(color: Colors.white38, fontSize: 12)),
                  ],
                ),
              ),
            ),
          );
        }
        switch (snap.data) {
          case Restore.ok:
            return const HomeScreen();
          case Restore.retry:
            return Scaffold(
              body: DecoratedBox(
                decoration: kBgDecoration,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Server se connect nahi ho paya'),
                      const SizedBox(height: 12),
                      FilledButton(
                        onPressed: () => setState(() => _f = AuthService.restore()),
                        child: const Text('Dobara try karo'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          default:
            return const LoginScreen();
        }
      },
    );
  }
}
