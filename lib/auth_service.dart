import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config.dart';

const _t = Duration(seconds: 70); // free server may need time to wake up

enum Restore { ok, needLogin, retry }

class AppUser {
  final String id;
  final String name;
  final String? avatar; // absolute url (cloudinary thumbnail or google photo)

  AppUser({required this.id, required this.name, this.avatar});

  factory AppUser.fromJson(Map<String, dynamic> j) =>
      AppUser(id: j['id'] as String, name: j['name'] as String, avatar: j['avatar'] as String?);
}

class AuthService {
  static final GoogleSignIn _google =
      GoogleSignIn(serverClientId: kWebClientId, scopes: ['email']);

  static String? token;
  static AppUser? user;

  static Map<String, String> get _headers => {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      };

  static Future<Restore> restore() async {
    final prefs = await SharedPreferences.getInstance();
    token = prefs.getString('token');
    if (token == null) return Restore.needLogin;
    try {
      final r = await http.get(Uri.parse('$kServerUrl/me'), headers: _headers).timeout(_t);
      if (r.statusCode == 200) {
        user = AppUser.fromJson(jsonDecode(r.body)['user'] as Map<String, dynamic>);
        return Restore.ok;
      }
      if (r.statusCode == 401) {
        await _clear();
        return Restore.needLogin;
      }
    } catch (_) {}
    return Restore.retry;
  }

  /// null = user cancelled
  static Future<AppUser?> signIn() async {
    final account = await _google.signIn();
    if (account == null) return null;
    final idToken = (await account.authentication).idToken;
    if (idToken == null) throw Exception('Google se idToken nahi mila');

    final r = await http
        .post(
          Uri.parse('$kServerUrl/auth/google'),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({'idToken': idToken}),
        )
        .timeout(_t);
    if (r.statusCode != 200) throw Exception('Login fail (${r.statusCode})');

    final data = jsonDecode(r.body) as Map<String, dynamic>;
    token = data['token'] as String;
    user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token!);
    return user;
  }

  static Future<void> signOut() async {
    try {
      await _google.signOut();
    } catch (_) {}
    await _clear();
  }

  static Future<void> _clear() async {
    token = null;
    user = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
  }

  static Future<AppUser> updateName(String name) async {
    final r = await http
        .put(Uri.parse('$kServerUrl/me'), headers: _headers, body: jsonEncode({'name': name}))
        .timeout(_t);
    final body = jsonDecode(r.body) as Map<String, dynamic>;
    if (r.statusCode != 200) {
      throw Exception(body['error'] == 'NAME_TOO_SHORT' ? 'Naam kam se kam 2 akshar ka rakho' : 'Naam save nahi hua');
    }
    return user = AppUser.fromJson(body['user'] as Map<String, dynamic>);
  }

  /// null = user cancelled
  static Future<AppUser?> pickAndUploadAvatar() async {
    final picked = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (picked == null) return null;

    final s = await http.post(Uri.parse('$kServerUrl/avatar/sign'), headers: _headers).timeout(_t);
    if (s.statusCode != 200) throw Exception('Upload shuru nahi hua (${s.statusCode})');
    final p = jsonDecode(s.body) as Map<String, dynamic>;

    final req = http.MultipartRequest('POST', Uri.parse(p['uploadUrl'] as String))
      ..fields['api_key'] = '${p['apiKey']}'
      ..fields['timestamp'] = '${p['timestamp']}'
      ..fields['signature'] = '${p['signature']}'
      ..fields['public_id'] = '${p['public_id']}'
      ..fields['overwrite'] = '${p['overwrite']}'
      ..fields['invalidate'] = '${p['invalidate']}'
      ..files.add(await http.MultipartFile.fromPath('file', picked.path));
    final up = await http.Response.fromStream(await req.send().timeout(_t));
    if (up.statusCode != 200) throw Exception('Photo upload fail (${up.statusCode})');
    final secureUrl = (jsonDecode(up.body) as Map<String, dynamic>)['secure_url'];

    final r = await http
        .put(Uri.parse('$kServerUrl/me'), headers: _headers, body: jsonEncode({'avatar': secureUrl}))
        .timeout(_t);
    if (r.statusCode != 200) throw Exception('Photo save nahi hui (${r.statusCode})');
    return user = AppUser.fromJson((jsonDecode(r.body) as Map<String, dynamic>)['user'] as Map<String, dynamic>);
  }

  static Future<AppUser> removeAvatar() async {
    final r = await http
        .put(Uri.parse('$kServerUrl/me'), headers: _headers, body: jsonEncode({'avatar': null}))
        .timeout(_t);
    if (r.statusCode != 200) throw Exception('Photo hata nahi payi');
    return user = AppUser.fromJson((jsonDecode(r.body) as Map<String, dynamic>)['user'] as Map<String, dynamic>);
  }
}
