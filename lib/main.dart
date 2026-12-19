import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'auth_service.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  AuthService.wake(); // wake the server while the app opens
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

/// Opens instantly: saved login -> Home, otherwise Login. No waiting on the server.
class Gate extends StatefulWidget {
  const Gate({super.key});

  @override
  State<Gate> createState() => _GateState();
}

class _GateState extends State<Gate> {
  late final Future<bool> _f = AuthService.restoreLocal();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<bool>(
      future: _f,
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: DecoratedBox(
              decoration: kBgDecoration,
              child: Center(child: LudoLogo(size: 64)),
            ),
          );
        }
        return snap.data == true ? const HomeScreen() : const LoginScreen();
      },
    );
  }
}
