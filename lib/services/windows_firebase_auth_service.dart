import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class WindowsFirebaseAuthService {
  WindowsFirebaseAuthService._();

  static final WindowsFirebaseAuthService instance =
  WindowsFirebaseAuthService._();

  static const String _apiKey =
      'AIzaSyBeifA3-WwWyuhgxTKkGB5Xzz4VzDHiN-k';

  static const String _baseUrl =
      'https://identitytoolkit.googleapis.com/v1';

  static const String _secureTokenUrl =
      'https://securetoken.googleapis.com/v1';

  // =========================================================
  // LOCAL SESSION KEYS
  // =========================================================

  static const String _uidKey =
      'windows_firebase_uid';

  static const String _emailKey =
      'windows_firebase_email';

  static const String _idTokenKey =
      'windows_firebase_id_token';

  static const String _refreshTokenKey =
      'windows_firebase_refresh_token';

  static const String _expiresInKey =
      'windows_firebase_expires_in';

  WindowsFirebaseLoginResult? _currentSession;

  // =========================================================
  // GETTERS
  // =========================================================

  WindowsFirebaseLoginResult? get currentSession =>
      _currentSession;

  String? get currentUid =>
      _currentSession?.uid;

  String? get idToken =>
      _currentSession?.idToken;

  String? get refreshToken =>
      _currentSession?.refreshToken;

  // =========================================================
  // FIREBASE EMAIL
  // =========================================================

  String _firebaseEmail(String username) {
    return '${username.trim()}@lucknowifashion.app'
        .toLowerCase();
  }

  // =========================================================
  // CREATE FIREBASE ACCOUNT
  // =========================================================
  //
  // IMPORTANT:
  // This creates the new Staff Firebase account.
  //
  // It DOES NOT:
  // - replace current Owner session
  // - save Staff session
  // - call _saveSession()
  // - change _currentSession
  //
  // Therefore the Owner remains logged in after creating
  // a Staff account.
  // =========================================================

  Future<WindowsFirebaseLoginResult?> createAccount({
    required String username,
    required String password,
  }) async {
    final cleanUsername = username.trim();
    final cleanPassword = password.trim();

    if (cleanUsername.isEmpty) {
      throw Exception(
        'Staff ID cannot be empty.',
      );
    }

    if (cleanPassword.length < 6) {
      throw Exception(
        'Password must be at least 6 characters.',
      );
    }

    final email =
    _firebaseEmail(cleanUsername);

    final uri = Uri.parse(
      '$_baseUrl/accounts:signUp'
          '?key=$_apiKey',
    );

    final response = await http.post(
      uri,
      headers: const {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'password': cleanPassword,
        'returnSecureToken': true,
      }),
    );

    final data =
    _decodeResponse(response);

    if (response.statusCode != 200) {
      throw Exception(
        _firebaseErrorMessage(data),
      );
    }

    final uid =
    data['localId']?.toString();

    final idToken =
    data['idToken']?.toString();

    final refreshToken =
    data['refreshToken']?.toString();

    if (uid == null ||
        uid.isEmpty ||
        idToken == null ||
        idToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      throw Exception(
        'Firebase account was created but authentication data was incomplete.',
      );
    }

    return WindowsFirebaseLoginResult(
      uid: uid,
      email:
      data['email']?.toString() ??
          email,
      idToken: idToken,
      refreshToken: refreshToken,
      expiresIn:
      data['expiresIn']?.toString() ??
          '3600',
    );
  }

  // =========================================================
  // LOGIN
  // =========================================================

  Future<WindowsFirebaseLoginResult?> login({
    required String username,
    required String password,
  }) async {
    final email =
    _firebaseEmail(username);

    final uri = Uri.parse(
      '$_baseUrl/accounts:signInWithPassword'
          '?key=$_apiKey',
    );

    final response = await http.post(
      uri,
      headers: const {
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'email': email,
        'password': password,
        'returnSecureToken': true,
      }),
    );

    final data =
    _decodeResponse(response);

    if (response.statusCode != 200) {
      throw Exception(
        _firebaseErrorMessage(data),
      );
    }

    final uid =
    data['localId']?.toString();

    final idToken =
    data['idToken']?.toString();

    final refreshToken =
    data['refreshToken']?.toString();

    if (uid == null ||
        uid.isEmpty ||
        idToken == null ||
        idToken.isEmpty ||
        refreshToken == null ||
        refreshToken.isEmpty) {
      throw Exception(
        'Firebase login succeeded but authentication session was incomplete.',
      );
    }

    final result =
    WindowsFirebaseLoginResult(
      uid: uid,
      email:
      data['email']?.toString() ??
          email,
      idToken: idToken,
      refreshToken: refreshToken,
      expiresIn:
      data['expiresIn']?.toString() ??
          '3600',
    );

    _currentSession = result;

    await _saveSession(result);

    return result;
  }

  // =========================================================
  // RESTORE SESSION
  // =========================================================

  Future<WindowsFirebaseLoginResult?>
  restoreSession() async {
    try {
      final prefs =
      await SharedPreferences
          .getInstance();

      final savedRefreshToken =
      prefs.getString(
        _refreshTokenKey,
      );

      if (savedRefreshToken == null ||
          savedRefreshToken.trim().isEmpty) {
        return null;
      }

      return await _refreshSession(
        savedRefreshToken.trim(),
      );
    } catch (e) {
      await clearSavedSession();

      return null;
    }
  }

  // =========================================================
  // REFRESH FIREBASE SESSION
  // =========================================================

  Future<WindowsFirebaseLoginResult?>
  _refreshSession(
      String refreshToken,
      ) async {
    final uri = Uri.parse(
      '$_secureTokenUrl/token'
          '?key=$_apiKey',
    );

    final response = await http.post(
      uri,
      headers: const {
        'Content-Type':
        'application/x-www-form-urlencoded',
      },
      body: {
        'grant_type':
        'refresh_token',
        'refresh_token':
        refreshToken,
      },
    );

    final data =
    _decodeResponse(response);

    if (response.statusCode != 200) {
      throw Exception(
        _firebaseErrorMessage(data),
      );
    }

    final uid =
    data['user_id']?.toString();

    final newIdToken =
    data['id_token']?.toString();

    final newRefreshToken =
    data['refresh_token']
        ?.toString();

    final expiresIn =
    data['expires_in']?.toString();

    if (uid == null ||
        uid.isEmpty ||
        newIdToken == null ||
        newIdToken.isEmpty ||
        newRefreshToken == null ||
        newRefreshToken.isEmpty) {
      throw Exception(
        'Firebase session refresh returned incomplete data.',
      );
    }

    final prefs =
    await SharedPreferences
        .getInstance();

    final savedEmail =
        prefs.getString(
          _emailKey,
        ) ??
            '';

    final result =
    WindowsFirebaseLoginResult(
      uid: uid,
      email: savedEmail,
      idToken: newIdToken,
      refreshToken:
      newRefreshToken,
      expiresIn:
      expiresIn ?? '3600',
    );

    _currentSession = result;

    await _saveSession(result);

    return result;
  }

  // =========================================================
  // SAVE SESSION
  // =========================================================

  Future<void> _saveSession(
      WindowsFirebaseLoginResult session,
      ) async {
    final prefs =
    await SharedPreferences
        .getInstance();

    await prefs.setString(
      _uidKey,
      session.uid,
    );

    await prefs.setString(
      _emailKey,
      session.email,
    );

    await prefs.setString(
      _idTokenKey,
      session.idToken,
    );

    await prefs.setString(
      _refreshTokenKey,
      session.refreshToken,
    );

    await prefs.setString(
      _expiresInKey,
      session.expiresIn,
    );
  }

  // =========================================================
  // CLEAR SESSION
  // =========================================================

  Future<void> clearSavedSession() async {
    final prefs =
    await SharedPreferences
        .getInstance();

    await prefs.remove(_uidKey);
    await prefs.remove(_emailKey);
    await prefs.remove(_idTokenKey);
    await prefs.remove(_refreshTokenKey);
    await prefs.remove(_expiresInKey);

    _currentSession = null;
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  Future<void> logout() async {
    await clearSavedSession();
  }

  // =========================================================
  // MANUALLY SET SESSION
  // =========================================================

  Future<void> setSession(
      WindowsFirebaseLoginResult session,
      ) async {
    _currentSession = session;

    await _saveSession(session);
  }

  // =========================================================
  // RESPONSE DECODER
  // =========================================================

  Map<String, dynamic> _decodeResponse(
      http.Response response,
      ) {
    try {
      final decoded =
      jsonDecode(response.body);

      if (decoded
      is Map<String, dynamic>) {
        return decoded;
      }

      throw Exception(
        'Firebase returned an invalid response.',
      );
    } catch (_) {
      throw Exception(
        'Firebase returned an invalid response.',
      );
    }
  }

  // =========================================================
  // FIREBASE ERROR
  // =========================================================

  String _firebaseErrorMessage(
      Map<String, dynamic> data,
      ) {
    final error =
    data['error']
    as Map<String, dynamic>?;

    final message =
    error?['message']
        ?.toString();

    if (message == 'EMAIL_EXISTS') {
      return 'This Staff ID already exists.';
    }

    if (message == 'INVALID_PASSWORD' ||
        message == 'INVALID_LOGIN_CREDENTIALS') {
      return 'Invalid Staff ID or password.';
    }

    if (message ==
        'WEAK_PASSWORD : Password should be at least 6 characters') {
      return 'Password must be at least 6 characters.';
    }

    if (message ==
        'OPERATION_NOT_ALLOWED') {
      return 'Email/password authentication is disabled in Firebase.';
    }

    return message ??
        'Firebase authentication failed.';
  }
}

// =============================================================
// WINDOWS FIREBASE LOGIN RESULT
// =============================================================

class WindowsFirebaseLoginResult {
  final String uid;
  final String email;
  final String idToken;
  final String refreshToken;
  final String expiresIn;

  const WindowsFirebaseLoginResult({
    required this.uid,
    required this.email,
    required this.idToken,
    required this.refreshToken,
    required this.expiresIn,
  });
}