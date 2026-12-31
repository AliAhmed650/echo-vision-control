import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Supabase project settings. The key below is the *publishable* key: it is meant to be
/// public. What protects each user's data is Row Level Security on the `ev_state` table.
const String kSupabaseUrl = 'https://yfsjlzqhtmeembqtcvju.supabase.co';
const String kSupabaseKey = 'sb_publishable_b6u4hdDhhem8S_xYybmy_A_lXUWTvZ1';

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}

enum AuthStatus { loading, signedOut, signedIn }

final AuthService auth = AuthService();

/// Email + password accounts on Supabase Auth, talking to its REST API directly.
/// Each user's whole app state lives in one row of `ev_state`, readable only by that user.
class AuthService extends ChangeNotifier {
  AuthStatus status = AuthStatus.loading;
  String? uid, email;
  String? _access, _refresh;
  DateTime? _exp;
  late SharedPreferences _p;

  /// Wired in main(): load / clear the per-user app state when the session starts / ends.
  Future<void> Function(String uid, String email)? onStart;
  Future<void> Function()? onEnd;

  Map<String, String> _headers({bool user = false}) => {
        'apikey': kSupabaseKey,
        'Content-Type': 'application/json',
        if (user && _access != null) 'Authorization': 'Bearer $_access',
      };

  Future<void> init() async {
    _p = await SharedPreferences.getInstance();
    final raw = _p.getString('sb_session');
    if (raw == null) {
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    try {
      final m = jsonDecode(raw) as Map<String, dynamic>;
      uid = m['uid'];
      email = m['email'];
      _access = m['access'];
      _refresh = m['refresh'];
      _exp = DateTime.fromMillisecondsSinceEpoch(m['exp'] ?? 0);
      if (uid == null || _refresh == null) throw const FormatException();
    } catch (_) {
      await _clear();
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    }
    try {
      await _ensureFresh();
    } on AuthException {
      // Refresh token rejected: the user must sign in again.
      await _clear();
      status = AuthStatus.signedOut;
      notifyListeners();
      return;
    } catch (_) {
      // Offline: keep the cached session, the app will work from the local copy.
    }
    await onStart?.call(uid!, email ?? '');
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  /// Creates an already-confirmed account (no email needed) through the `ev-signup` function, then signs in.
  /// Returns true: the user is signed in.
  Future<bool> signUp(String mail, String password) async {
    await _post('/functions/v1/ev-signup', {'email': mail.trim(), 'password': password});
    await signIn(mail, password);
    return true;
  }

  Future<void> signIn(String mail, String password) async {
    final r = await _post('/auth/v1/token?grant_type=password', {'email': mail.trim(), 'password': password});
    await _startSession(r);
  }

  Future<void> signOut() async {
    try {
      await onEnd?.call();
    } catch (_) {}
    try {
      if (_access != null) {
        await http.post(Uri.parse('$kSupabaseUrl/auth/v1/logout'), headers: _headers(user: true)).timeout(const Duration(seconds: 6));
      }
    } catch (_) {}
    await _clear();
    status = AuthStatus.signedOut;
    notifyListeners();
  }

  Future<void> _startSession(Map<String, dynamic> r) async {
    _applyTokens(r);
    await _save();
    await onStart?.call(uid!, email ?? '');
    status = AuthStatus.signedIn;
    notifyListeners();
  }

  void _applyTokens(Map<String, dynamic> r) {
    _access = r['access_token'];
    _refresh = r['refresh_token'] ?? _refresh;
    final user = r['user'] as Map<String, dynamic>?;
    uid = user?['id'] ?? uid;
    email = user?['email'] ?? email;
    final at = r['expires_at'];
    final ei = r['expires_in'];
    _exp = at is num
        ? DateTime.fromMillisecondsSinceEpoch(at.toInt() * 1000)
        : DateTime.now().add(Duration(seconds: ei is num ? ei.toInt() : 3000));
  }

  Future<void> _save() => _p.setString(
      'sb_session', jsonEncode({'uid': uid, 'email': email, 'access': _access, 'refresh': _refresh, 'exp': _exp?.millisecondsSinceEpoch ?? 0}));

  Future<void> _clear() async {
    uid = email = _access = _refresh = null;
    _exp = null;
    await _p.remove('sb_session');
  }

  Future<void> _ensureFresh() async {
    if (_exp != null && _exp!.isAfter(DateTime.now().add(const Duration(seconds: 60)))) return;
    final r = await _post('/auth/v1/token?grant_type=refresh_token', {'refresh_token': _refresh});
    _applyTokens(r);
    await _save();
  }

  Future<Map<String, dynamic>> _post(String path, Map<String, dynamic> body) async {
    final http.Response res;
    try {
      res = await http
          .post(Uri.parse('$kSupabaseUrl$path'), headers: _headers(), body: jsonEncode(body))
          .timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw AuthException('انتهت المهلة. تأكد من الإنترنت وحاول مرة أخرى.');
    } catch (_) {
      throw AuthException('لا يوجد اتصال بالإنترنت.');
    }
    Map<String, dynamic> j = {};
    try {
      j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    } catch (_) {}
    if (res.statusCode >= 200 && res.statusCode < 300) return j;
    throw AuthException(_arabicError(j, res.statusCode));
  }

  static String _arabicError(Map<String, dynamic> j, int code) {
    final c = '${j['error_code'] ?? j['code'] ?? ''}';
    final msg = '${j['msg'] ?? j['message'] ?? j['error_description'] ?? ''}'.toLowerCase();
    if (c == 'invalid_credentials' || msg.contains('invalid login')) return 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';
    if (c == 'user_already_exists' || c == 'email_exists' || msg.contains('already registered')) return 'هذا البريد مسجّل من قبل. جرّب تسجيل الدخول.';
    if (c == 'email_not_confirmed') return 'يجب تأكيد البريد الإلكتروني أولاً من الرسالة التي وصلتك.';
    if (c == 'weak_password') return 'كلمة المرور ضعيفة. استخدم 6 أحرف على الأقل.';
    if (c == 'validation_failed' || c == 'email_address_invalid' || msg.contains('invalid format') || msg.contains('unable to validate email')) {
      return 'البريد الإلكتروني غير صالح.';
    }
    if (c.contains('rate_limit') || code == 429) return 'محاولات كثيرة. انتظر قليلاً ثم حاول مرة أخرى.';
    if (c == 'signup_disabled') return 'لا يمكن إنشاء حساب بهذا البريد.';
    if (c == 'refresh_token_not_found' || c == 'refresh_token_already_used' || c == 'session_not_found') return 'انتهت الجلسة. سجّل الدخول مرة أخرى.';
    return 'حدث خطأ. حاول مرة أخرى.';
  }

  /// The signed-in user's saved state, or null if they have none yet. Throws if offline.
  Future<Map<String, dynamic>?> pull() async {
    if (uid == null) return null;
    await _ensureFresh();
    final res = await http
        .get(Uri.parse('$kSupabaseUrl/rest/v1/ev_state?select=data&user_id=eq.$uid'), headers: _headers(user: true))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode != 200) throw Exception('pull ${res.statusCode}');
    final list = jsonDecode(utf8.decode(res.bodyBytes)) as List;
    if (list.isEmpty) return null;
    return Map<String, dynamic>.from((list.first as Map)['data'] as Map);
  }

  /// Saves the signed-in user's state (upsert on their own row).
  Future<void> push(Map<String, dynamic> data) async {
    if (uid == null) return;
    await _ensureFresh();
    final res = await http
        .post(Uri.parse('$kSupabaseUrl/rest/v1/ev_state'),
            headers: {..._headers(user: true), 'Prefer': 'resolution=merge-duplicates,return=minimal'},
            body: jsonEncode({'user_id': uid, 'data': data, 'updated_at': DateTime.now().toUtc().toIso8601String()}))
        .timeout(const Duration(seconds: 15));
    if (res.statusCode >= 300) throw Exception('push ${res.statusCode}');
  }
}
