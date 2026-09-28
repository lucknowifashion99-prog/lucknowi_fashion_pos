import 'dart:convert';
import 'package:http/http.dart' as http;
import 'windows_firebase_auth_service.dart';

class WindowsFirestoreRestService {
  WindowsFirestoreRestService._();

  static final WindowsFirestoreRestService instance =
  WindowsFirestoreRestService._();

  static const String _projectId =
      'lucknowi-fashion-pos';

  static const String _databaseId =
      '(default)';

  static const String _baseUrl =
      'https://firestore.googleapis.com/v1';

  WindowsFirebaseAuthService get _auth =>
      WindowsFirebaseAuthService.instance;

  // ------------------------------------------
  // CURRENT FIREBASE SESSION
  // ------------------------------------------

  String? get currentUid => _auth.currentUid;

  String? get currentIdToken => _auth.idToken;

  // ------------------------------------------
  // FIRESTORE DOCUMENT URL
  // ------------------------------------------

  String _documentUrl(String path) {
    return '$_baseUrl/projects/$_projectId'
        '/databases/$_databaseId'
        '/documents/$path';
  }

  // ------------------------------------------
  // GET DOCUMENT
  // ------------------------------------------

  Future<Map<String, dynamic>> getDocument({
    required String path,
  }) async {
    final token = _auth.idToken;

    if (token == null || token.isEmpty) {
      throw Exception(
        'Firebase session expired. Please login again.',
      );
    }

    final response = await http.get(
      Uri.parse(_documentUrl(path)),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body)
      as Map<String, dynamic>;
    }

    throw Exception(
      _extractError(response.body),
    );
  }

  // ------------------------------------------
  // GET CURRENT USER
  // ------------------------------------------

  Future<Map<String, dynamic>> getCurrentUserDocument() async {
    final uid = _auth.currentUid;

    if (uid == null || uid.isEmpty) {
      throw Exception(
        'Firebase UID not available. Please login again.',
      );
    }

    return getDocument(
      path: 'users/$uid',
    );
  }

  // ------------------------------------------
  // CREATE / UPDATE DOCUMENT
  // ------------------------------------------

  Future<Map<String, dynamic>> setDocument({
    required String path,
    required Map<String, dynamic> fields,
  }) async {
    final token = _auth.idToken;

    if (token == null || token.isEmpty) {
      throw Exception(
        'Firebase session expired. Please login again.',
      );
    }

    final response = await http.patch(
      Uri.parse(_documentUrl(path)),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'fields': fields,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body)
      as Map<String, dynamic>;
    }

    throw Exception(
      _extractError(response.body),
    );
  }

  // ------------------------------------------
  // DELETE DOCUMENT
  // ------------------------------------------

  Future<void> deleteDocument({
    required String path,
  }) async {
    final token = _auth.idToken;

    if (token == null || token.isEmpty) {
      throw Exception(
        'Firebase session expired. Please login again.',
      );
    }

    final response = await http.delete(
      Uri.parse(_documentUrl(path)),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode != 200) {
      throw Exception(
        _extractError(response.body),
      );
    }
  }

  // ------------------------------------------
// LIST DOCUMENTS
// ------------------------------------------

  Future<List<Map<String, dynamic>>> listDocuments({
    required String path,
  }) async {
    final token = _auth.idToken;

    if (token == null || token.isEmpty) {
      throw Exception(
        'Firebase session expired. Please login again.',
      );
    }

    final response = await http.get(
      Uri.parse(_documentUrl(path)),
      headers: {
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final body =
      jsonDecode(response.body) as Map<String, dynamic>;

      final documents =
          body['documents'] as List<dynamic>? ?? [];

      return documents
          .map(
            (document) =>
        document as Map<String, dynamic>,
      )
          .toList();
    }

    throw Exception(
      _extractError(response.body),
    );
  }

  // ------------------------------------------
  // FIRESTORE ERROR
  // ------------------------------------------

  String _extractError(String body) {
    try {
      final data =
      jsonDecode(body) as Map<String, dynamic>;

      final error =
      data['error'] as Map<String, dynamic>?;

      return error?['message']?.toString() ??
          'Firestore request failed.';
    } catch (_) {
      return 'Firestore request failed.';
    }
  }
}