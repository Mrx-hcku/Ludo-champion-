import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'home_screen.dart';
import 'offline_setup.dart';
import 'theme.dart';

class LudoLogo extends StatelessWidget {
  final double size;
  const LudoLogo({super.key, this.size = 56});

  @override
  Widget build(BuildContext context) {
    const letters = ['L', 'U', 'D', 'O'];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 4; i++)
          Text(
            letters[i],
            style: TextStyle(
              fontSize: size,
              fontWeight: FontWeight.w900,
              color: kLudoColors[i],
              shadows: const [Shadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 3))],
            ),
          ),
      ],
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;

  Future<void> _login() async {
    setState(() => _busy = true);
    try {
      final u = await AuthService.signIn();
      if (!mounted) return;
      if (u != null) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const HomeScreen()));
        return;
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Login nahi hua: ${friendlyError(e)}')));
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: kBgDecoration,
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Center(child: LudoLogo(size: 72)),
                const SizedBox(height: 8),
                const Text('Dosto ke saath online khelo',
                    textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 15)),
                const SizedBox(height: 56),
                FilledButton.icon(
                  onPressed: _busy ? null : _login,
                  icon: _busy
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.login_rounded),
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(_busy ? 'Ruko...' : 'Google se login karo', style: const TextStyle(fontSize: 16)),
                  ),
                ),
                const SizedBox(height: 10),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OfflineSetupScreen())),
                  child: const Text('Bina login ke offline khelo'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
