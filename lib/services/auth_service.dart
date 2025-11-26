import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as supa;

class AuthUser {
  final String email;
  final String? phone;
  final String? role; // 'student' | 'admin'
  const AuthUser(this.email, {this.phone, this.role});

  String get id => email.toLowerCase();
}

class AuthService {
  AuthService._internal();
  static final AuthService instance = AuthService._internal();

  static const String _kUsersKey = 'auth_users_json_v1';
  static const String _kCurrentKey = 'auth_current_email_v1';
  static const String _adminEmail = 'cb230204@student.uthm.edu.my';
  static const String _adminPassword = 'admin';

  // Supabase configuration (provided by user for development)
  static const String _supabaseUrl = 'https://ybvgxtzczghmfeffjciq.supabase.co';
  static const String _supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Inlidmd4dHpjemdobWZlZmZqY2lxIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NjIwMDcwODgsImV4cCI6MjA3NzU4MzA4OH0.5_Hf7RuwPGkhuffAveFZoLab-xTeANTHLh_GIMaDSTg';

  SharedPreferences? _prefs;
  final StreamController<AuthUser?> _authState = StreamController<AuthUser?>.broadcast();

  AuthUser? _currentUser;
  Map<String, dynamic> _users = <String, dynamic>{}; // email -> {salt, hash, phone, createdAt}

  bool _useSupabase = false;
  StreamSubscription<supa.AuthState>? _sbAuthSub;

  Stream<AuthUser?> get onAuthStateChanged => _authState.stream;
  AuthUser? get currentUser => _currentUser;
  String? get currentEmail => _currentUser?.email;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    final usersJson = _prefs!.getString(_kUsersKey);
    if (usersJson != null && usersJson.isNotEmpty) {
      _users = jsonDecode(usersJson) as Map<String, dynamic>;
    } else {
      _users = <String, dynamic>{};
    }

    // Try to initialize Supabase. If it fails, fall back to local storage.
    try {
      await supa.Supabase.initialize(url: _supabaseUrl, anonKey: _supabaseAnonKey);
      _useSupabase = true;

      // Set initial auth state from Supabase
      final sUser = supa.Supabase.instance.client.auth.currentUser;
      if (sUser != null) {
        final email = (sUser.email ?? '').toLowerCase();
        final local = _users[email] as Map<String, dynamic>?;
        _currentUser = AuthUser(email, phone: local?['phone'] as String?, role: local?['role'] as String?);
      }

      // Listen for auth state changes and forward to our stream
      _sbAuthSub = supa.Supabase.instance.client.auth.onAuthStateChange.listen((event) {
        final user = event.session?.user;
        if (user == null) {
          _currentUser = null;
        } else {
          final email = (user.email ?? '').toLowerCase();
          final local = _users[email] as Map<String, dynamic>?;
          _currentUser = AuthUser(email, phone: local?['phone'] as String?, role: local?['role'] as String?);
        }
        _authState.add(_currentUser);
      });
    } catch (_) {
      _useSupabase = false;
      // Seed a development admin account if configured and missing.
      await _seedDevAdminIfNeeded();
      final cur = _prefs!.getString(_kCurrentKey);
      if (cur != null && cur.isNotEmpty) {
        final local = _users[cur] as Map<String, dynamic>?;
        _currentUser = AuthUser(cur, phone: local?['phone'] as String?, role: local?['role'] as String?);
      }
    }

    _authState.add(_currentUser);
  }

  bool isUthmEmail(String email) {
    final e = email.trim().toLowerCase();
    // Accept student and staff domains: @student.uthm.edu.my or @uthm.edu.my
    final pattern = RegExp(r'^[a-z0-9._%+-]+@(student\.)?uthm\.edu\.my$');
    return pattern.hasMatch(e);
  }

  Future<void> register({required String email, required String password, String? phone}) async {
    _ensureReady();
    final e = email.trim().toLowerCase();
    if (!isUthmEmail(e)) {
      throw AuthException('Please use a valid UTHM email (…@student.uthm.edu.my or …@uthm.edu.my).');
    }

    if (_useSupabase) {
      try {
        final res = await supa.Supabase.instance.client.auth.signUp(
          email: e,
          password: password,
        );
        // Mirror locally so user can sign back in even if email not verified yet
        await _mirrorLocal(e, password, phone: phone);
        final sbUser = res.user;
        _currentUser = AuthUser(sbUser?.email?.toLowerCase() ?? e, phone: phone, role: _users[e]?['role'] as String?);
        _authState.add(_currentUser);
        return;
      } on supa.AuthException catch (se) {
        // Still save locally so user can continue (dev convenience)
        await _mirrorLocal(e, password, phone: phone);
        await _setCurrent(e);
        return;
      } catch (err) {
        // Fallback to local
        await _mirrorLocal(e, password, phone: phone);
        await _setCurrent(e);
        return;
      }
    }

    // Local fallback
    if (_users.containsKey(e)) {
      throw AuthException('This email is already registered.');
    }
    if (password.trim().length < 5) {
      throw AuthException('Password must be at least 5 characters.');
    }
    await _mirrorLocal(e, password, phone: phone);
    await _setCurrent(e);
  }

  Future<void> login({required String email, required String password}) async {
    _ensureReady();
    final e = email.trim().toLowerCase();

    if (e == _adminEmail && password == _adminPassword) {
      await _ensureAdminAccount(force: true);
      await _setCurrent(e);
      return;
    }

    if (_useSupabase) {
      try {
        final res = await supa.Supabase.instance.client.auth.signInWithPassword(
          email: e,
          password: password,
        );
        final sbUser = res.user;
        if (sbUser == null) {
          // Fallback to local vault
          if (await _loginLocal(e, password)) return;
          throw AuthException('Login failed.');
        }
        await _mirrorLocal(e, password); // keep local creds fresh
        final local = _users[e] as Map<String, dynamic>?;
        _currentUser = AuthUser(sbUser.email?.toLowerCase() ?? e, phone: local?['phone'] as String?, role: local?['role'] as String?);
        _authState.add(_currentUser);
        return;
      } on supa.AuthException catch (_) {
        // Fallback to local vault if Supabase rejects (e.g., unverified email)
        if (await _loginLocal(e, password)) return;
        rethrow;
      } catch (err) {
        if (await _loginLocal(e, password)) return;
        throw AuthException('Failed to login: $err');
      }
    }

    // Pure local path
    final ok = await _loginLocal(e, password);
    if (!ok) {
      throw AuthException('Incorrect email or password.');
    }
  }

  Future<void> loginAdminQuick() async {
    _ensureReady();
    await _ensureAdminAccount(force: true);
    await _setCurrent(_adminEmail.trim().toLowerCase());
  }

  List<AuthUser> listLocalUsers() {
    final List<AuthUser> out = [];
    _users.forEach((email, data) {
      final map = data as Map<String, dynamic>;
      out.add(AuthUser(
        email,
        phone: map['phone'] as String?,
        role: map['role'] as String?,
      ));
    });
    return out;
  }

  Future<void> logout() async {
    _ensureReady();
    if (_useSupabase) {
      try {
        await supa.Supabase.instance.client.auth.signOut();
      } catch (_) {
        // ignore errors; proceed to clear local state anyway
      }
      _currentUser = null;
      _authState.add(null);
      return;
    }
    await _prefs!.remove(_kCurrentKey);
    _currentUser = null;
    _authState.add(null);
  }

  // ========== internal ==========
  Future<void> _seedDevAdminIfNeeded() async {
    await _ensureAdminAccount(force: false);
  }

  Future<void> _ensureAdminAccount({required bool force}) async {
    final e = _adminEmail.trim().toLowerCase();
    if (!force && _users.containsKey(e)) return;
    final existing = _users[e] as Map<String, dynamic>?;
    final existingSalt = existing?['salt'] as String?;
    final salt = force || existingSalt == null || existingSalt.isEmpty ? _randomSalt(16) : existingSalt;
    final hash = _hashPassword(_adminPassword, salt);
    _users[e] = {
      'salt': salt,
      'hash': hash,
      'phone': existing?['phone'] as String? ?? '+60194906087',
      'createdAt': existing?['createdAt'] as String? ?? DateTime.now().toIso8601String(),
      'role': 'admin',
    };
    await _saveUsers();
  }

  void _ensureReady() {
    if (_prefs == null) {
      throw StateError('AuthService not initialized. Call init() first.');
    }
  }

  Future<void> _saveUsers() async {
    await _prefs!.setString(_kUsersKey, jsonEncode(_users));
  }

  Future<void> _mirrorLocal(String emailLower, String password, {String? phone}) async {
    final e = emailLower.toLowerCase();
    final existing = _users[e] as Map<String, dynamic>?;
    final salt = existing != null && (existing['salt'] as String?) != null ? existing['salt'] as String : _randomSalt(16);
    final hash = _hashPassword(password, salt);
    _users[e] = {
      'salt': salt,
      'hash': hash,
      'phone': phone ?? (existing?['phone'] as String?),
      'role': existing?['role'] ?? 'student',
      'createdAt': existing?['createdAt'] ?? DateTime.now().toIso8601String(),
    };
    await _saveUsers();
  }

  Future<bool> _loginLocal(String emailLower, String password) async {
    final e = emailLower.toLowerCase();
    final user = _users[e];
    if (user == null) return false;
    final salt = (user as Map<String, dynamic>)['salt'] as String;
    final expected = user['hash'] as String;
    final given = _hashPassword(password, salt);
    if (given != expected) return false;
    await _setCurrent(e);
    return true;
  }

  Future<void> _setCurrent(String emailLower) async {
    await _prefs!.setString(_kCurrentKey, emailLower);
    final local = _users[emailLower] as Map<String, dynamic>?;
    _currentUser = AuthUser(emailLower, phone: local?['phone'] as String?, role: local?['role'] as String?);
    _authState.add(_currentUser);
  }

  String _randomSalt(int length) {
    const chars = 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random.secure();
    return List.generate(length, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  String _hashPassword(String password, String salt) {
    final bytes = utf8.encode('$salt::$password');
    final digest = sha256.convert(bytes);
    return digest.toString();
  }
}

class AuthException implements Exception {
  final String message;
  AuthException(this.message);
  @override
  String toString() => message;
}
