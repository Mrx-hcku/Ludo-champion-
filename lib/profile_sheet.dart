import 'package:flutter/material.dart';

import 'auth_service.dart';
import 'ui_widgets.dart';

class ProfileSheet extends StatefulWidget {
  const ProfileSheet({super.key});

  @override
  State<ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<ProfileSheet> {
  late final TextEditingController _name = TextEditingController(text: AuthService.user?.name ?? '');
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _run(Future<void> Function() f, String okMsg) async {
    setState(() => _busy = true);
    try {
      await f();
      if (mounted) _snack(okMsg);
    } catch (e) {
      if (mounted) _snack(e.toString().replaceFirst('Exception: ', ''));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final u = AuthService.user!;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 20, 24, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: _busy ? null : () => _run(() async => await AuthService.pickAndUploadAvatar(), 'Photo update ho gayi'),
            child: Stack(
              children: [
                Avatar(url: u.avatar, name: u.name, size: 96),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(color: Color(0xFF7C4DFF), shape: BoxShape.circle),
                    child: const Icon(Icons.camera_alt_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _busy ? null : () => _run(() async => await AuthService.removeAvatar(), 'Photo hata di'),
            child: const Text('Custom photo hatao'),
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _name,
            maxLength: 16,
            decoration: InputDecoration(
              labelText: 'Aapka naam',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : () => _run(() async => await AuthService.updateName(_name.text.trim()), 'Naam save ho gaya'),
              child: _busy
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Padding(padding: EdgeInsets.symmetric(vertical: 10), child: Text('Save karo')),
            ),
          ),
        ],
      ),
    );
  }
}
