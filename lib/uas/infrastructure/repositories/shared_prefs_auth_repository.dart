import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import '../../adapters/dtos/user_profile_dto.dart';
import '../../domain/entities/user_profile_entity.dart';
import '../../domain/repositories/i_auth_repository.dart';

class _StoredAccount {
  final UserProfileEntity profile;
  final String salt;
  final String passwordHash;

  const _StoredAccount({
    required this.profile,
    required this.salt,
    required this.passwordHash,
  });

  Map<String, dynamic> toMap() => {
        'profile': UserProfileDto.toMap(profile),
        'salt': salt,
        'passwordHash': passwordHash,
      };

  static _StoredAccount? fromMap(Map<String, dynamic> map) {
    final profileMap = map['profile'];
    final salt = map['salt']?.toString() ?? '';
    final passwordHash = map['passwordHash']?.toString() ?? '';
    if (profileMap is! Map<String, dynamic> ||
        salt.isEmpty ||
        passwordHash.isEmpty) {
      return null;
    }
    final profile = UserProfileDto.fromMap(profileMap);
    if (profile.email.isEmpty) return null;
    return _StoredAccount(
      profile: profile,
      salt: salt,
      passwordHash: passwordHash,
    );
  }
}

/// SharedPreferences-backed local authentication & profile repository using salted SHA-256.
class SharedPrefsAuthRepository implements IAuthRepository {
  final SharedPreferences _prefs;

  static const String _accountsKey = 'uas_auth_accounts_v1';
  static const String _sessionEmailKey = 'uas_auth_session_email_v1';

  const SharedPrefsAuthRepository({required this._prefs});

  @override
  Future<UserProfileEntity?> loadCurrentSession() async {
    final sessionEmail = _prefs.getString(_sessionEmailKey)?.trim().toLowerCase();
    if (sessionEmail == null || sessionEmail.isEmpty) return null;

    final accounts = _loadAccounts();
    for (final account in accounts) {
      if (account.profile.email.toLowerCase() == sessionEmail) {
        return account.profile;
      }
    }
    return null;
  }

  @override
  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String password,
    String domisili = '',
  }) async {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();
    final cleanDomisili = domisili.trim();

    final validationError = _validateRegistration(
      fullName: cleanName,
      email: cleanEmail,
      password: password,
    );
    if (validationError != null) {
      return AuthResult.failure(validationError);
    }

    final accounts = _loadAccounts();
    final exists = accounts.any(
      (a) => a.profile.email.toLowerCase() == cleanEmail,
    );
    if (exists) {
      return const AuthResult.failure(
        'Email sudah terdaftar. Silakan masuk menggunakan akun tersebut.',
      );
    }

    final salt = _generateSalt();
    final hash = _hashPassword(password, salt);
    final profile = UserProfileEntity(
      id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
      fullName: cleanName,
      email: cleanEmail,
      domisili: cleanDomisili,
      bio: 'Pemantau cuaca & kesiapsiagaan bencana',
      createdAt: DateTime.now(),
    );

    accounts.add(
      _StoredAccount(
        profile: profile,
        salt: salt,
        passwordHash: hash,
      ),
    );
    await _saveAccounts(accounts);
    await _prefs.setString(_sessionEmailKey, cleanEmail);

    return AuthResult.success(profile);
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!_isValidEmail(cleanEmail)) {
      return const AuthResult.failure('Format email tidak valid.');
    }
    if (password.isEmpty) {
      return const AuthResult.failure('Kata sandi wajib diisi.');
    }

    final accounts = _loadAccounts();
    for (final account in accounts) {
      if (account.profile.email.toLowerCase() == cleanEmail) {
        final candidateHash = _hashPassword(password, account.salt);
        if (candidateHash == account.passwordHash) {
          await _prefs.setString(_sessionEmailKey, cleanEmail);
          return AuthResult.success(account.profile);
        }
        return const AuthResult.failure('Email atau kata sandi salah.');
      }
    }

    return const AuthResult.failure(
      'Akun tidak ditemukan. Silakan daftar terlebih dahulu.',
    );
  }

  @override
  Future<AuthResult> updateProfile({
    required String fullName,
    required String domisili,
    required String bio,
  }) async {
    final cleanName = fullName.trim();
    if (cleanName.length < 2) {
      return const AuthResult.failure('Nama lengkap minimal 2 karakter.');
    }

    final sessionEmail = _prefs.getString(_sessionEmailKey)?.trim().toLowerCase();
    if (sessionEmail == null || sessionEmail.isEmpty) {
      return const AuthResult.failure('Sesi pengguna tidak aktif.');
    }

    final accounts = _loadAccounts();
    for (int i = 0; i < accounts.length; i++) {
      if (accounts[i].profile.email.toLowerCase() == sessionEmail) {
        final updatedProfile = accounts[i].profile.copyWith(
              fullName: cleanName,
              domisili: domisili.trim(),
              bio: bio.trim(),
            );
        accounts[i] = _StoredAccount(
          profile: updatedProfile,
          salt: accounts[i].salt,
          passwordHash: accounts[i].passwordHash,
        );
        await _saveAccounts(accounts);
        return AuthResult.success(updatedProfile);
      }
    }

    return const AuthResult.failure('Akun pengguna tidak ditemukan.');
  }

  @override
  Future<void> logout() async {
    await _prefs.remove(_sessionEmailKey);
  }

  List<_StoredAccount> _loadAccounts() {
    final raw = _prefs.getString(_accountsKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = json.decode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(_StoredAccount.fromMap)
          .whereType<_StoredAccount>()
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> _saveAccounts(List<_StoredAccount> accounts) async {
    final payload = accounts.map((a) => a.toMap()).toList();
    await _prefs.setString(_accountsKey, json.encode(payload));
  }
}

/// In-memory auth repository used when SharedPreferences is unavailable (e.g. unit/widget tests).
class InMemoryAuthRepository implements IAuthRepository {
  final List<_StoredAccount> _accounts = [];
  String? _sessionEmail;

  @override
  Future<UserProfileEntity?> loadCurrentSession() async {
    final email = _sessionEmail;
    if (email == null) return null;
    for (final account in _accounts) {
      if (account.profile.email.toLowerCase() == email) {
        return account.profile;
      }
    }
    return null;
  }

  @override
  Future<AuthResult> register({
    required String fullName,
    required String email,
    required String password,
    String domisili = '',
  }) async {
    final cleanName = fullName.trim();
    final cleanEmail = email.trim().toLowerCase();

    final validationError = _validateRegistration(
      fullName: cleanName,
      email: cleanEmail,
      password: password,
    );
    if (validationError != null) {
      return AuthResult.failure(validationError);
    }

    if (_accounts.any((a) => a.profile.email.toLowerCase() == cleanEmail)) {
      return const AuthResult.failure(
        'Email sudah terdaftar. Silakan masuk menggunakan akun tersebut.',
      );
    }

    final salt = _generateSalt();
    final profile = UserProfileEntity(
      id: 'usr_${DateTime.now().millisecondsSinceEpoch}',
      fullName: cleanName,
      email: cleanEmail,
      domisili: domisili.trim(),
      bio: 'Pemantau cuaca & kesiapsiagaan bencana',
      createdAt: DateTime.now(),
    );
    _accounts.add(
      _StoredAccount(
        profile: profile,
        salt: salt,
        passwordHash: _hashPassword(password, salt),
      ),
    );
    _sessionEmail = cleanEmail;
    return AuthResult.success(profile);
  }

  @override
  Future<AuthResult> login({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (!_isValidEmail(cleanEmail)) {
      return const AuthResult.failure('Format email tidak valid.');
    }
    if (password.isEmpty) {
      return const AuthResult.failure('Kata sandi wajib diisi.');
    }
    for (final account in _accounts) {
      if (account.profile.email.toLowerCase() == cleanEmail) {
        if (_hashPassword(password, account.salt) == account.passwordHash) {
          _sessionEmail = cleanEmail;
          return AuthResult.success(account.profile);
        }
        return const AuthResult.failure('Email atau kata sandi salah.');
      }
    }
    return const AuthResult.failure(
      'Akun tidak ditemukan. Silakan daftar terlebih dahulu.',
    );
  }

  @override
  Future<AuthResult> updateProfile({
    required String fullName,
    required String domisili,
    required String bio,
  }) async {
    final cleanName = fullName.trim();
    if (cleanName.length < 2) {
      return const AuthResult.failure('Nama lengkap minimal 2 karakter.');
    }
    final email = _sessionEmail;
    if (email == null) {
      return const AuthResult.failure('Sesi pengguna tidak aktif.');
    }
    for (int i = 0; i < _accounts.length; i++) {
      if (_accounts[i].profile.email.toLowerCase() == email) {
        final updated = _accounts[i].profile.copyWith(
              fullName: cleanName,
              domisili: domisili.trim(),
              bio: bio.trim(),
            );
        _accounts[i] = _StoredAccount(
          profile: updated,
          salt: _accounts[i].salt,
          passwordHash: _accounts[i].passwordHash,
        );
        return AuthResult.success(updated);
      }
    }
    return const AuthResult.failure('Akun pengguna tidak ditemukan.');
  }

  @override
  Future<void> logout() async {
    _sessionEmail = null;
  }
}

bool _isValidEmail(String email) {
  final parts = email.split('@');
  return parts.length == 2 &&
      parts.first.isNotEmpty &&
      parts.last.contains('.') &&
      !email.contains(' ');
}

String? _validateRegistration({
  required String fullName,
  required String email,
  required String password,
}) {
  if (fullName.length < 2) {
    return 'Nama lengkap minimal 2 karakter.';
  }
  if (!_isValidEmail(email)) {
    return 'Format email tidak valid.';
  }
  if (password.length < 6) {
    return 'Kata sandi minimal 6 karakter.';
  }
  return null;
}

String _generateSalt() {
  Random rng;
  try {
    rng = Random.secure();
  } catch (_) {
    rng = Random();
  }
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
}

String _hashPassword(String password, String salt) {
  return _sha256Hex('$salt:$password:terracast_uas');
}

/// Pure-Dart FIPS 180-4 SHA-256 implementation (avoids extra native/pub dependencies).
String _sha256Hex(String input) {
  const List<int> k = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  int rotr(int x, int n) => ((x >>> n) | ((x << (32 - n)) & 0xffffffff));

  final msgBytes = utf8.encode(input);
  final bitLen = msgBytes.length * 8;
  final paddedLen = ((msgBytes.length + 9 + 63) ~/ 64) * 64;
  final padded = Uint8List(paddedLen);
  padded.setAll(0, msgBytes);
  padded[msgBytes.length] = 0x80;

  final view = ByteData.sublistView(padded);
  view.setUint32(paddedLen - 8, (bitLen ~/ 0x100000000) & 0xffffffff, Endian.big);
  view.setUint32(paddedLen - 4, bitLen & 0xffffffff, Endian.big);

  int h0 = 0x6a09e667;
  int h1 = 0xbb67ae85;
  int h2 = 0x3c6ef372;
  int h3 = 0xa54ff53a;
  int h4 = 0x510e527f;
  int h5 = 0x9b05688c;
  int h6 = 0x1f83d9ab;
  int h7 = 0x5be0cd19;

  final w = Uint32List(64);
  for (int offset = 0; offset < paddedLen; offset += 64) {
    for (int i = 0; i < 16; i++) {
      w[i] = view.getUint32(offset + (i * 4), Endian.big);
    }
    for (int i = 16; i < 64; i++) {
      final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
      final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
      w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
    }

    int a = h0;
    int b = h1;
    int c = h2;
    int d = h3;
    int e = h4;
    int f = h5;
    int g = h6;
    int h = h7;

    for (int i = 0; i < 64; i++) {
      final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
      final ch = (e & f) ^ ((~e & 0xffffffff) & g);
      final temp1 = (h + s1 + ch + k[i] + w[i]) & 0xffffffff;
      final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xffffffff;

      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }

    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }

  return [h0, h1, h2, h3, h4, h5, h6, h7]
      .map((v) => v.toRadixString(16).padLeft(8, '0'))
      .join();
}
