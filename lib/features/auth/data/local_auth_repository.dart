import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/error/app_failure.dart';
import '../../../core/storage/secure_key_value_store.dart';
import '../domain/auth_event.dart';
import '../domain/auth_repository.dart';
import '../domain/auth_user.dart';

/// Akun yang tersimpan di perangkat.
@immutable
class LocalAccount {
  const LocalAccount({
    required this.id,
    required this.email,
    required this.salt,
    required this.hash,
    required this.iterations,
    this.displayName,
  });

  final String id;
  final String email;
  final String? displayName;

  /// Salt acak (base64) dan hash PBKDF2-HMAC-SHA256 (base64) dari password.
  final String salt;
  final String hash;
  final int iterations;

  AuthUser toUser() => AuthUser(id: id, email: email, displayName: displayName);

  LocalAccount copyWith({String? displayName, String? salt, String? hash, int? iterations}) =>
      LocalAccount(
        id: id,
        email: email,
        displayName: displayName ?? this.displayName,
        salt: salt ?? this.salt,
        hash: hash ?? this.hash,
        iterations: iterations ?? this.iterations,
      );

  Map<String, dynamic> toJson() => <String, dynamic>{
        'id': id,
        'email': email,
        'display_name': displayName,
        'salt': salt,
        'hash': hash,
        'iterations': iterations,
      };

  static LocalAccount fromJson(Map<String, dynamic> json) => LocalAccount(
        id: json['id'] as String,
        email: json['email'] as String,
        displayName: json['display_name'] as String?,
        salt: json['salt'] as String,
        hash: json['hash'] as String,
        iterations: (json['iterations'] as num).toInt(),
      );
}

/// Autentikasi sepenuhnya di perangkat (tanpa server).
///
/// - Daftar akun disimpan di penyimpanan aman (Android Keystore / iOS
///   Keychain). Password TIDAK disimpan; yang disimpan hanya hash
///   PBKDF2-HMAC-SHA256 dengan salt acak per akun.
/// - Sesi aktif = ID akun yang sedang masuk, juga di penyimpanan aman,
///   sehingga aplikasi langsung terbuka saat dijalankan ulang.
/// - Lupa password: tidak ada email. Pemulihan dibuka setelah pemilik
///   perangkat lolos verifikasi biometrik/kunci layar (lihat
///   `AuthActionController.sendPasswordReset`).
class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository._(this._store, this._accounts, this._currentId);

  static const String _accountsKey = 'planify.local.accounts';
  static const String _sessionKey = 'planify.local.session';
  static const int _iterations = 60000;

  /// Membaca akun & sesi tersimpan. Dipanggil sekali di `bootstrap()`.
  static Future<LocalAuthRepository> open(SecureKeyValueStore store) async {
    final Map<String, LocalAccount> accounts = <String, LocalAccount>{};
    String? currentId;
    try {
      final String? raw = await store.read(_accountsKey);
      if (raw != null && raw.isNotEmpty) {
        for (final Object? item in jsonDecode(raw) as List<Object?>) {
          final LocalAccount a =
              LocalAccount.fromJson(Map<String, dynamic>.from(item! as Map));
          accounts[a.id] = a;
        }
      }
      currentId = await store.read(_sessionKey);
      if (currentId != null && !accounts.containsKey(currentId)) {
        currentId = null;
      }
    } catch (error) {
      debugPrint('Data akun lokal tidak terbaca: $error');
    }
    return LocalAuthRepository._(store, accounts, currentId);
  }

  final SecureKeyValueStore _store;
  final Map<String, LocalAccount> _accounts;
  String? _currentId;

  /// Akun yang sedang memulihkan password (setelah verifikasi perangkat).
  String? _recoveryId;

  final StreamController<AuthEvent> _events =
      StreamController<AuthEvent>.broadcast();

  @override
  bool get isConfigured => true;

  @override
  AuthUser? get currentUser => _accounts[_currentId]?.toUser();

  @override
  Stream<AuthEvent> get events => _events.stream;

  // ---- Helper -------------------------------------------------------------

  static String _normalize(String email) => email.trim().toLowerCase();

  LocalAccount? _byEmail(String email) {
    final String e = _normalize(email);
    for (final LocalAccount a in _accounts.values) {
      if (a.email == e) {
        return a;
      }
    }
    return null;
  }

  Future<void> _saveAccounts() => _store.write(
        _accountsKey,
        jsonEncode(<Map<String, dynamic>>[
          for (final LocalAccount a in _accounts.values) a.toJson(),
        ]),
      );

  Future<void> _setSession(String? id) async {
    _currentId = id;
    if (id == null) {
      await _store.delete(_sessionKey);
    } else {
      await _store.write(_sessionKey, id);
    }
  }

  static String _randomSalt() {
    final Random rng = Random.secure();
    return base64Encode(List<int>.generate(16, (_) => rng.nextInt(256)));
  }

  /// PBKDF2-HMAC-SHA256, satu blok 32 byte. Dijalankan di isolate terpisah
  /// agar UI tidak tersendat.
  static Future<String> _hash(String password, String salt, int iterations) =>
      compute(_pbkdf2, (password, salt, iterations));

  static String _pbkdf2((String, String, int) args) {
    final (String password, String salt, int iterations) = args;
    final Hmac hmac = Hmac(sha256, utf8.encode(password));
    final Uint8List block = Uint8List.fromList(
      <int>[...base64Decode(salt), 0, 0, 0, 1],
    );
    List<int> u = hmac.convert(block).bytes;
    final List<int> out = List<int>.of(u);
    for (int i = 1; i < iterations; i++) {
      u = hmac.convert(u).bytes;
      for (int j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return base64Encode(out);
  }

  /// Perbandingan waktu-konstan.
  static bool _equals(String a, String b) {
    if (a.length != b.length) {
      return false;
    }
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }

  static const AppFailure _wrongCredentials = AppFailure(
    AppFailureKind.unauthorized,
    customTitle: 'Gagal masuk',
    message: 'Email atau password salah.',
  );

  // ---- AuthRepository -----------------------------------------------------

  @override
  Future<AuthUser> signInWithPassword({
    required String email,
    required String password,
  }) async {
    final LocalAccount? account = _byEmail(email);
    if (account == null) {
      throw _wrongCredentials;
    }
    final String hash = await _hash(password, account.salt, account.iterations);
    if (!_equals(hash, account.hash)) {
      throw _wrongCredentials;
    }
    _recoveryId = null;
    await _setSession(account.id);
    final AuthUser user = account.toUser();
    _events.add(AuthEvent(AuthEventType.signedIn, user: user));
    return user;
  }

  @override
  Future<SignUpOutcome> signUp({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final String e = _normalize(email);
    if (_byEmail(e) != null) {
      throw const AppFailure(
        AppFailureKind.validation,
        customTitle: 'Email sudah terdaftar',
        message: 'Email ini sudah dipakai akun lain di perangkat ini. '
            'Silakan masuk atau pakai email lain.',
      );
    }
    final String salt = _randomSalt();
    final LocalAccount account = LocalAccount(
      id: const Uuid().v4(),
      email: e,
      displayName: fullName.trim().isEmpty ? null : fullName.trim(),
      salt: salt,
      hash: await _hash(password, salt, _iterations),
      iterations: _iterations,
    );
    _accounts[account.id] = account;
    await _saveAccounts();
    await _setSession(account.id);
    _events.add(AuthEvent(AuthEventType.signedIn, user: account.toUser()));
    return SignUpOutcome.signedIn;
  }

  /// Membuka mode pemulihan password untuk [email]. Pemanggil WAJIB sudah
  /// memverifikasi pemilik perangkat terlebih dahulu.
  @override
  Future<void> startPasswordRecovery(String email) async {
    final LocalAccount? account = _byEmail(email);
    if (account == null) {
      throw const AppFailure(
        AppFailureKind.notFound,
        customTitle: 'Akun tidak ditemukan',
        message: 'Belum ada akun dengan email ini di perangkat ini.',
      );
    }
    _recoveryId = account.id;
    _events.add(
      AuthEvent(AuthEventType.passwordRecovery, user: account.toUser()),
    );
  }

  @override
  Future<void> updatePassword(String newPassword) async {
    final String? id = _recoveryId ?? _currentId;
    final LocalAccount? account = _accounts[id];
    if (account == null) {
      throw const AppFailure(AppFailureKind.unauthorized);
    }
    final String salt = _randomSalt();
    _accounts[account.id] = account.copyWith(
      salt: salt,
      hash: await _hash(newPassword, salt, _iterations),
      iterations: _iterations,
    );
    await _saveAccounts();
    if (_recoveryId != null) {
      _recoveryId = null;
      await _setSession(account.id);
    }
  }

  @override
  Future<AuthUser> updateDisplayName(String name) async {
    final LocalAccount? account = _accounts[_currentId];
    if (account == null) {
      throw const AppFailure(AppFailureKind.unauthorized);
    }
    final LocalAccount updated = account.copyWith(displayName: name.trim());
    _accounts[account.id] = updated;
    await _saveAccounts();
    final AuthUser user = updated.toUser();
    _events.add(AuthEvent(AuthEventType.userUpdated, user: user));
    return user;
  }

  @override
  Future<void> signOut() async {
    _recoveryId = null;
    await _setSession(null);
    _events.add(const AuthEvent(AuthEventType.signedOut));
  }

  /// Tidak ada token server di mode lokal.
  @override
  String? get currentRefreshToken => null;

  @override
  Future<AuthUser> signInWithRefreshToken(String refreshToken) =>
      Future<AuthUser>.error(const AppFailure(AppFailureKind.unauthorized));
}
