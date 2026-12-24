import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cloud_user_service.dart';
import 'windows_firebase_auth_service.dart';
import 'windows_firestore_rest_service.dart';

class CloudMasterService {
  CloudMasterService._();

  static final CloudMasterService instance =
  CloudMasterService._();

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final WindowsFirebaseAuthService _windowsAuth =
      WindowsFirebaseAuthService.instance;

  final WindowsFirestoreRestService _windowsFirestore =
      WindowsFirestoreRestService.instance;

  static const String _projectId =
      'lucknowi-fashion-pos';

  static const Set<String> _syncableMasterCollections = {
    'colors',
    'sizes',
    'suppliers',
    'customers',
    'sales',
    'purchases',
    'sales_returns',
    'purchase_returns',
  };

  bool get _isWindows =>
      !kIsWeb && Platform.isWindows;

  // =========================================================
  // SHOP ID
  // =========================================================

  Future<String> _requireShopId() async {
    if (_isWindows) {
      final uid = _windowsAuth.currentUid;

      if (uid == null || uid.isEmpty) {
        throw Exception(
          'Firebase session is missing. Please login again.',
        );
      }

      final userDocument =
      await _windowsFirestore.getCurrentUserDocument();

      final fields =
      Map<String, dynamic>.from(
        userDocument['fields'] as Map? ?? {},
      );

      final shopId =
      _readStringField(
        fields,
        'shopId',
      );

      if (shopId == null ||
          shopId.trim().isEmpty) {
        throw Exception(
          'Shop account is not connected. Please login again.',
        );
      }

      return shopId.trim();
    }

    final shopId =
    await CloudUserService.instance.getCurrentShopId();

    if (shopId == null ||
        shopId.trim().isEmpty) {
      throw Exception(
        'Shop account is not connected. Please login again.',
      );
    }

    return shopId.trim();
  }

  // =========================================================
  // SAVE CATEGORY
  // =========================================================

  Future<void> saveCategory({
    required int localId,
    required Map<String, dynamic> data,
  }) async {
    final shopId =
    await _requireShopId();

    final cloudData = <String, dynamic>{
      'localId': localId,
      'name': data['name']?.toString() ?? '',
      'image': data['image'],
      'createdAt':
      data['createdAt']?.toString() ?? '',
      'updatedAt':
      DateTime.now().toIso8601String(),
      'syncSource': 'local',
      'syncedAt':
      DateTime.now().toIso8601String(),
    };

    if (_isWindows) {
      await _windowsSetDocument(
        path:
        'shops/$shopId/categories/$localId',
        data: cloudData,
      );

      debugPrint(
        'Windows Category Cloud Sync SUCCESS: '
            '$shopId/categories/$localId',
      );

      return;
    }

    await _firestore
        .collection('shops')
        .doc(shopId)
        .collection('categories')
        .doc(localId.toString())
        .set(
      cloudData,
      SetOptions(merge: true),
    );

    debugPrint(
      'Category Cloud Sync SUCCESS: '
          '$localId',
    );
  }

  // =========================================================
  // SAVE BRAND
  // =========================================================

  Future<void> saveBrand({
    required int localId,
    required Map<String, dynamic> data,
  }) async {
    final shopId =
    await _requireShopId();

    final cloudData = <String, dynamic>{
      'localId': localId,
      'name': data['name']?.toString() ?? '',
      'createdAt':
      data['createdAt']?.toString() ?? '',
      'updatedAt':
      DateTime.now().toIso8601String(),
      'syncSource': 'local',
      'syncedAt':
      DateTime.now().toIso8601String(),
    };

    if (_isWindows) {
      await _windowsSetDocument(
        path:
        'shops/$shopId/brands/$localId',
        data: cloudData,
      );

      debugPrint(
        'Windows Brand Cloud Sync SUCCESS: '
            '$shopId/brands/$localId',
      );

      return;
    }

    await _firestore
        .collection('shops')
        .doc(shopId)
        .collection('brands')
        .doc(localId.toString())
        .set(
      cloudData,
      SetOptions(merge: true),
    );

    debugPrint(
      'Brand Cloud Sync SUCCESS: '
          '$localId',
    );
  }

  // =========================================================
  // DELETE CATEGORY
  // =========================================================

  Future<void> deleteCategory(
      int localId,
      ) async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      await _windowsDeleteDocument(
        'shops/$shopId/categories/$localId',
      );

      debugPrint(
        'Windows Category Cloud Delete SUCCESS: '
            '$localId',
      );

      return;
    }

    await _firestore
        .collection('shops')
        .doc(shopId)
        .collection('categories')
        .doc(localId.toString())
        .delete();
  }

  // =========================================================
  // DELETE BRAND
  // =========================================================

  Future<void> deleteBrand(
      int localId,
      ) async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      await _windowsDeleteDocument(
        'shops/$shopId/brands/$localId',
      );

      debugPrint(
        'Windows Brand Cloud Delete SUCCESS: '
            '$localId',
      );

      return;
    }

    await _firestore
        .collection('shops')
        .doc(shopId)
        .collection('brands')
        .doc(localId.toString())
        .delete();
  }

  // Generic shop-scoped records used by master-data sync.
  Future<void> saveMasterRecord({
    required String collection,
    required String cloudId,
    required Map<String, dynamic> data,
  }) async {
    _validateMasterCollection(collection);
    final shopId = await _requireShopId();
    final path = 'shops/$shopId/$collection/$cloudId';

    if (_isWindows) {
      await _windowsSetDocument(path: path, data: data);
      return;
    }

    await _firestore
        .collection('shops')
        .doc(shopId)
        .collection(collection)
        .doc(cloudId)
        .set(data, SetOptions(merge: true));
  }

  Future<List<Map<String, dynamic>>> getMasterRecords(
    String collection,
  ) async {
    _validateMasterCollection(collection);
    final shopId = await _requireShopId();
    if (_isWindows) {
      return _windowsListDocuments('shops/$shopId/$collection');
    }

    final snapshot = await _firestore
        .collection('shops')
        .doc(shopId)
        .collection(collection)
        .get();
    return snapshot.docs
        .map((doc) => {...doc.data(), 'cloudId': doc.id})
        .toList();
  }

  Future<void> deleteMasterRecord({
    required String collection,
    required String cloudId,
  }) async {
    _validateMasterCollection(collection);
    final shopId = await _requireShopId();
    final path = 'shops/$shopId/$collection/$cloudId';
    if (_isWindows) {
      await _windowsDeleteDocument(path);
      return;
    }
    await _firestore
        .collection('shops')
        .doc(shopId)
        .collection(collection)
        .doc(cloudId)
        .delete();
  }

  void _validateMasterCollection(String collection) {
    if (!_syncableMasterCollections.contains(collection)) {
      throw ArgumentError.value(collection, 'collection');
    }
  }

  // =========================================================
  // GET CLOUD CATEGORIES
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getCloudCategories() async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      return _windowsListDocuments(
        'shops/$shopId/categories',
      );
    }

    final collection =
    _firestore
        .collection('shops')
        .doc(shopId)
        .collection('categories');

    final snapshot =
    await collection.get();

    return snapshot.docs.map((doc) {
      return {
        ...doc.data(),
        'cloudId': doc.id,
      };
    }).toList();
  }

  // =========================================================
  // GET CLOUD BRANDS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getCloudBrands() async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      return _windowsListDocuments(
        'shops/$shopId/brands',
      );
    }

    final collection =
    _firestore
        .collection('shops')
        .doc(shopId)
        .collection('brands');

    final snapshot =
    await collection.get();

    return snapshot.docs.map((doc) {
      return {
        ...doc.data(),
        'cloudId': doc.id,
      };
    }).toList();
  }

  // =========================================================
  // WINDOWS SET DOCUMENT
  // =========================================================

  Future<void> _windowsSetDocument({
    required String path,
    required Map<String, dynamic> data,
  }) async {
    final token =
        _windowsAuth.idToken;

    if (token == null ||
        token.isEmpty) {
      throw Exception(
        'Firebase ID token is missing. Please login again.',
      );
    }

    final encodedPath =
    path
        .split('/')
        .map(Uri.encodeComponent)
        .join('/');

    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/'
          'projects/$_projectId/'
          'databases/(default)/documents/'
          '$encodedPath',
    );

    final response =
    await http.patch(
      uri,
      headers: {
        'Authorization':
        'Bearer $token',
        'Content-Type':
        'application/json',
      },
      body: jsonEncode({
        'fields':
        _encodeFirestoreFields(data),
      }),
    );

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Firestore SET failed: '
            '${_extractError(response.body)}',
      );
    }
  }

  // =========================================================
  // WINDOWS DELETE DOCUMENT
  // =========================================================

  Future<void> _windowsDeleteDocument(
      String path,
      ) async {
    final token =
        _windowsAuth.idToken;

    if (token == null ||
        token.isEmpty) {
      throw Exception(
        'Firebase ID token is missing. Please login again.',
      );
    }

    final encodedPath =
    path
        .split('/')
        .map(Uri.encodeComponent)
        .join('/');

    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/'
          'projects/$_projectId/'
          'databases/(default)/documents/'
          '$encodedPath',
    );

    final response =
    await http.delete(
      uri,
      headers: {
        'Authorization':
        'Bearer $token',
      },
    );

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Firestore DELETE failed: '
            '${_extractError(response.body)}',
      );
    }
  }

  // =========================================================
  // WINDOWS LIST DOCUMENTS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  _windowsListDocuments(
      String collectionPath,
      ) async {
    final token =
        _windowsAuth.idToken;

    if (token == null ||
        token.isEmpty) {
      throw Exception(
        'Firebase ID token is missing. Please login again.',
      );
    }

    final encodedPath =
    collectionPath
        .split('/')
        .map(Uri.encodeComponent)
        .join('/');

    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/'
          'projects/$_projectId/'
          'databases/(default)/documents/'
          '$encodedPath',
    );

    final response =
    await http.get(
      uri,
      headers: {
        'Authorization':
        'Bearer $token',
        'Content-Type':
        'application/json',
      },
    );

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Firestore LIST failed: '
            '${_extractError(response.body)}',
      );
    }

    final body =
    jsonDecode(response.body)
    as Map<String, dynamic>;

    final documents =
        body['documents']
        as List<dynamic>? ??
            [];

    return documents.map((raw) {
      final document =
      Map<String, dynamic>.from(
        raw as Map,
      );

      final fields =
      Map<String, dynamic>.from(
        document['fields'] as Map? ?? {},
      );

      final decoded =
      _decodeFirestoreFields(fields);

      decoded['cloudId'] =
          _documentIdFromName(
            document['name'],
          );

      return decoded;
    }).toList();
  }

  // =========================================================
  // FIRESTORE ENCODER
  // =========================================================

  Map<String, dynamic> _encodeFirestoreFields(
      Map<String, dynamic> data,
      ) {
    final result =
    <String, dynamic>{};

    data.forEach((key, value) {
      if (value == null) {
        result[key] = {
          'nullValue': null,
        };
      } else if (value is bool) {
        result[key] = {
          'booleanValue': value,
        };
      } else if (value is int) {
        result[key] = {
          'integerValue':
          value.toString(),
        };
      } else if (value is double) {
        result[key] = {
          'doubleValue': value,
        };
      } else {
        result[key] = {
          'stringValue':
          value.toString(),
        };
      }
    });

    return result;
  }

  // =========================================================
  // FIRESTORE DECODER
  // =========================================================

  Map<String, dynamic>
  _decodeFirestoreFields(
      Map<String, dynamic> fields,
      ) {
    final result =
    <String, dynamic>{};

    fields.forEach((key, value) {
      if (value is! Map) {
        result[key] = value;
        return;
      }

      if (value.containsKey(
        'stringValue',
      )) {
        result[key] =
        value['stringValue'];
      } else if (value.containsKey(
        'integerValue',
      )) {
        result[key] =
            int.tryParse(
              value['integerValue']
                  .toString(),
            ) ??
                0;
      } else if (value.containsKey(
        'doubleValue',
      )) {
        result[key] =
            double.tryParse(
              value['doubleValue']
                  .toString(),
            ) ??
                0.0;
      } else if (value.containsKey(
        'booleanValue',
      )) {
        result[key] =
            value['booleanValue'] == true;
      } else if (value.containsKey(
        'nullValue',
      )) {
        result[key] = null;
      } else if (value.containsKey(
        'timestampValue',
      )) {
        result[key] =
        value['timestampValue'];
      } else {
        result[key] = value;
      }
    });

    return result;
  }

  // =========================================================
  // READ STRING FIELD
  // =========================================================

  String? _readStringField(
      Map<String, dynamic> fields,
      String key,
      ) {
    final value =
    fields[key];

    if (value is Map) {
      return value['stringValue']
          ?.toString();
    }

    return null;
  }

  // =========================================================
  // DOCUMENT ID
  // =========================================================

  String _documentIdFromName(
      dynamic name,
      ) {
    if (name == null) {
      return '';
    }

    final value =
    name.toString();

    final parts =
    value.split('/');

    return parts.isEmpty
        ? value
        : parts.last;
  }

  // =========================================================
  // ERROR
  // =========================================================

  String _extractError(
      String body,
      ) {
    try {
      final data =
      jsonDecode(body)
      as Map<String, dynamic>;

      final error =
      data['error']
      as Map<String, dynamic>?;

      return error?['message']
          ?.toString() ??
          'Unknown Firestore error.';
    } catch (_) {
      return body;
    }
  }
}
