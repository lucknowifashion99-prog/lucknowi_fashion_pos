import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../repositories/brand_repository.dart';
import '../repositories/category_repository.dart';
import 'cloud_user_service.dart';
import 'windows_firebase_auth_service.dart';
import 'windows_firestore_rest_service.dart';

class CategoryBrandCloudSyncResult {
  final int categoriesUploaded;
  final int brandsUploaded;
  final int categoriesDownloaded;
  final int brandsDownloaded;
  final int uploadFailed;
  final int downloadFailed;
  final int masterDataUploaded;
  final int masterDataDownloaded;
  final int masterDataFailed;
  final List<String> errors;

  const CategoryBrandCloudSyncResult({
    required this.categoriesUploaded,
    required this.brandsUploaded,
    required this.categoriesDownloaded,
    required this.brandsDownloaded,
    required this.uploadFailed,
    required this.downloadFailed,
    this.masterDataUploaded = 0,
    this.masterDataDownloaded = 0,
    this.masterDataFailed = 0,
    this.errors = const [],
  });

  // Compatibility getters for CategoryScreen
  int get totalUploaded =>
      categoriesUploaded + brandsUploaded + masterDataUploaded;

  int get totalDownloaded =>
      categoriesDownloaded + brandsDownloaded + masterDataDownloaded;

  int get totalFailed => uploadFailed + downloadFailed + masterDataFailed;
}

class CategoryBrandCloudSyncService {
  CategoryBrandCloudSyncService._();

  static final CategoryBrandCloudSyncService instance =
  CategoryBrandCloudSyncService._();

  final CategoryRepository _categoryRepository =
  CategoryRepository();

  final BrandRepository _brandRepository =
  BrandRepository();

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final WindowsFirestoreRestService _windowsFirestore =
      WindowsFirestoreRestService.instance;

  final WindowsFirebaseAuthService _windowsAuth =
      WindowsFirebaseAuthService.instance;

  static const String _projectId =
      'lucknowi-fashion-pos';

  bool get _isWindows =>
      !kIsWeb && Platform.isWindows;

  // ============================================================
  // MAIN SYNC
  // ============================================================

  Future<CategoryBrandCloudSyncResult> syncAll() async {
    int categoriesUploaded = 0;
    int brandsUploaded = 0;

    int categoriesDownloaded = 0;
    int brandsDownloaded = 0;

    int uploadFailed = 0;
    int downloadFailed = 0;
    final errors = <String>[];

    print(
      'CATEGORY + BRAND CLOUD SYNC STARTED',
    );

    // ----------------------------------------------------------
    // 1. LOCAL -> CLOUD : CATEGORIES
    // ----------------------------------------------------------

    try {
      final categories =
      await _categoryRepository.getAll();

      print(
        'Local Categories Found: '
            '${categories.length}',
      );

      for (final category in categories) {
        try {
          if (category.id == null) {
            continue;
          }

          await _saveCategory(
            localId: category.id!,
            data: category.toMap(),
          );

          categoriesUploaded++;

          print(
            'Category Cloud Sync SUCCESS: '
                '${category.name} '
                '→ Cloud:${category.id}',
          );
        } catch (e) {
          uploadFailed++;
          errors.add('Category upload failed (${category.name}): $e');

          print(
            'Category Cloud Sync FAILED: '
                '${category.name} '
                '→ $e',
          );
        }
      }
    } catch (e) {
      uploadFailed++;
      errors.add('Could not read local categories: $e');

      print(
        'Category Local Read Failed: $e',
      );
    }

    // ----------------------------------------------------------
    // 2. LOCAL -> CLOUD : BRANDS
    // ----------------------------------------------------------

    try {
      final brands =
      await _brandRepository.getAll();

      print(
        'Local Brands Found: '
            '${brands.length}',
      );

      for (final brand in brands) {
        try {
          if (brand.id == null) {
            continue;
          }

          await _saveBrand(
            localId: brand.id!,
            data: brand.toMap(),
          );

          brandsUploaded++;

          print(
            'Brand Cloud Sync SUCCESS: '
                '${brand.name} '
                '→ Cloud:${brand.id}',
          );
        } catch (e) {
          uploadFailed++;
          errors.add('Brand upload failed (${brand.name}): $e');

          print(
            'Brand Cloud Sync FAILED: '
                '${brand.name} '
                '→ $e',
          );
        }
      }
    } catch (e) {
      uploadFailed++;
      errors.add('Could not read local brands: $e');

      print(
        'Brand Local Read Failed: $e',
      );
    }

    // ----------------------------------------------------------
    // 3. CLOUD -> LOCAL : CATEGORIES
    // ----------------------------------------------------------

    try {
      final cloudCategories =
      await _getCloudCategories();

      print(
        'Cloud Categories Found: '
            '${cloudCategories.length}',
      );

      for (final cloudCategory in cloudCategories) {
        final name =
            cloudCategory['name']?.toString().trim() ?? '';

        if (name.isEmpty) {
          print(
            'Cloud Category SKIPPED: name is missing.',
          );
          continue;
        }

        try {
          await _upsertCloudCategory(
            cloudCategory,
          );

          categoriesDownloaded++;

          print(
            'Cloud Category synced successfully: '
                '$name',
          );
        } catch (e) {
          downloadFailed++;
          errors.add('Category download failed ($name): $e');

          print(
            'Cloud Category Local Sync FAILED: $e',
          );
        }
      }
    } catch (e) {
      downloadFailed++;
      errors.add('Could not download categories: $e');

      print(
        'Cloud Categories Fetch Failed: $e',
      );
    }

    // ----------------------------------------------------------
    // 4. CLOUD -> LOCAL : BRANDS
    // ----------------------------------------------------------

    try {
      final cloudBrands =
      await _getCloudBrands();

      print(
        'Cloud Brands Found: '
            '${cloudBrands.length}',
      );

      for (final cloudBrand in cloudBrands) {
        final name =
            cloudBrand['name']?.toString().trim() ?? '';

        if (name.isEmpty) {
          print(
            'Cloud Brand SKIPPED: name is missing.',
          );
          continue;
        }

        try {
          await _upsertCloudBrand(
            cloudBrand,
          );

          brandsDownloaded++;

          print(
            'Cloud Brand synced successfully: '
                '$name',
          );
        } catch (e) {
          downloadFailed++;
          errors.add('Brand download failed ($name): $e');

          print(
            'Cloud Brand Local Sync FAILED: $e',
          );
        }
      }
    } catch (e) {
      downloadFailed++;
      errors.add('Could not download brands: $e');

      print(
        'Cloud Brands Fetch Failed: $e',
      );
    }

    print(
      'CATEGORY + BRAND CLOUD SYNC FINISHED',
    );

    print(
      'Categories Upload: '
          '$categoriesUploaded',
    );

    print(
      'Brands Upload: '
          '$brandsUploaded',
    );

    print(
      'Categories Download: '
          '$categoriesDownloaded',
    );

    print(
      'Brands Download: '
          '$brandsDownloaded',
    );

    print(
      'Upload Failed: '
          '$uploadFailed',
    );

    print(
      'Download Failed: '
          '$downloadFailed',
    );

    return CategoryBrandCloudSyncResult(
      categoriesUploaded: categoriesUploaded,
      brandsUploaded: brandsUploaded,
      categoriesDownloaded: categoriesDownloaded,
      brandsDownloaded: brandsDownloaded,
      uploadFailed: uploadFailed,
      downloadFailed: downloadFailed,
      errors: errors,
    );
  }

  // ============================================================
  // SHOP ID
  // ============================================================

  Future<String> _requireShopId() async {
    // Android
    if (!_isWindows) {
      final shopId =
      await CloudUserService.instance.getCurrentShopId();

      if (shopId == null || shopId.isEmpty) {
        throw Exception(
          'Shop ID not found for current Firebase user.',
        );
      }

      return shopId;
    }

    // Windows
    final token = _windowsAuth.idToken;
    final uid = _windowsAuth.currentUid;

    if (token == null || token.isEmpty) {
      throw Exception(
        'Firebase ID token is missing. Please login again.',
      );
    }

    if (uid == null || uid.isEmpty) {
      throw Exception(
        'Firebase UID is missing. Please login again.',
      );
    }

    final encodedUid = Uri.encodeComponent(uid);

    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/'
          'projects/$_projectId/'
          'databases/(default)/documents/users/'
          '$encodedUid',
    );

    print(
      'WINDOWS USER DOCUMENT GET: $uri',
    );

    final response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
    );

    print(
      'WINDOWS USER DOCUMENT STATUS: '
          '${response.statusCode}',
    );

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      print(
        'WINDOWS USER DOCUMENT ERROR: '
            '${response.body}',
      );

      throw Exception(
        'Unable to read Firebase user document: '
            '${_extractError(response.body)}',
      );
    }

    final body = jsonDecode(response.body);

    if (body is! Map<String, dynamic>) {
      throw Exception(
        'Invalid Firebase user document response.',
      );
    }

    final rawFields = body['fields'];

    if (rawFields is! Map) {
      throw Exception(
        'Firebase user document has no fields.',
      );
    }

    final fields =
    Map<String, dynamic>.from(rawFields);

    final decoded =
    _decodeFirestoreFields(fields);

    final shopId =
    decoded['shopId']?.toString();

    print(
      'WINDOWS USER SHOP ID: $shopId',
    );

    if (shopId == null || shopId.isEmpty) {
      throw Exception(
        'Shop ID not found in users/$uid document.',
      );
    }

    return shopId;
  }

  // ============================================================
  // SAVE CATEGORY
  // ============================================================

  Future<void> _saveCategory({
    required int localId,
    required Map<String, dynamic> data,
  }) async {
    final shopId =
    await _requireShopId();

    final path =
        'shops/$shopId/categories/$localId';

    if (_isWindows) {
      await _windowsSetDocument(
        path: path,
        fields: {
          'localId': localId,
          'name': data['name']?.toString() ?? '',
          'image': data['image'],
          'createdAt':
          data['createdAt']?.toString() ??
              DateTime.now()
                  .toIso8601String(),
          'syncSource': 'windows',
          'syncedAt':
          DateTime.now()
              .toIso8601String(),
        },
      );

      return;
    }

    await _firestore
        .doc(path)
        .set(
      {
        'localId': localId,
        'name': data['name'],
        'image': data['image'],
        'createdAt': data['createdAt'],
        'syncSource': 'android',
        'syncedAt':
        FieldValue.serverTimestamp(),
      },
      SetOptions(
        merge: true,
      ),
    );
  }

  // ============================================================
  // SAVE BRAND
  // ============================================================

  Future<void> _saveBrand({
    required int localId,
    required Map<String, dynamic> data,
  }) async {
    final shopId =
    await _requireShopId();

    final path =
        'shops/$shopId/brands/$localId';

    if (_isWindows) {
      await _windowsSetDocument(
        path: path,
        fields: {
          'localId': localId,
          'name': data['name']?.toString() ?? '',
          'createdAt':
          data['createdAt']?.toString() ??
              DateTime.now()
                  .toIso8601String(),
          'syncSource': 'windows',
          'syncedAt':
          DateTime.now()
              .toIso8601String(),
        },
      );

      return;
    }

    await _firestore
        .doc(path)
        .set(
      {
        'localId': localId,
        'name': data['name'],
        'createdAt': data['createdAt'],
        'syncSource': 'android',
        'syncedAt':
        FieldValue.serverTimestamp(),
      },
      SetOptions(
        merge: true,
      ),
    );
  }

  // ============================================================
  // CLOUD -> LOCAL CATEGORY
  // ============================================================

  Future<void> _upsertCloudCategory(
      Map<String, dynamic> data,
      ) async {
    final cloudId =
    data['cloudId']?.toString();

    if (cloudId == null ||
        cloudId.isEmpty) {
      throw Exception(
        'Cloud category ID missing.',
      );
    }

    await _categoryRepository
        .upsertCloudCategory(data);
  }

  // ============================================================
  // CLOUD -> LOCAL BRAND
  // ============================================================

  Future<void> _upsertCloudBrand(
      Map<String, dynamic> data,
      ) async {
    final cloudId =
    data['cloudId']?.toString();

    if (cloudId == null ||
        cloudId.isEmpty) {
      throw Exception(
        'Cloud brand ID missing.',
      );
    }

    await _brandRepository
        .upsertCloudBrand(data);
  }

  // ============================================================
  // GET CLOUD CATEGORIES
  // ============================================================

  Future<List<Map<String, dynamic>>>
  _getCloudCategories() async {
    final shopId =
    await _requireShopId();

    final collectionPath =
        'shops/$shopId/categories';

    if (_isWindows) {
      return _windowsListDocuments(
        collectionPath,
      );
    }

    final snapshot =
    await _firestore
        .collection(
      collectionPath,
    )
        .get();

    return snapshot.docs.map((doc) {
      final data =
      Map<String, dynamic>.from(
        doc.data(),
      );

      data['cloudId'] = doc.id;

      return data;
    }).toList();
  }

  // ============================================================
  // GET CLOUD BRANDS
  // ============================================================

  Future<List<Map<String, dynamic>>>
  _getCloudBrands() async {
    final shopId =
    await _requireShopId();

    final collectionPath =
        'shops/$shopId/brands';

    if (_isWindows) {
      return _windowsListDocuments(
        collectionPath,
      );
    }

    final snapshot =
    await _firestore
        .collection(
      collectionPath,
    )
        .get();

    return snapshot.docs.map((doc) {
      final data =
      Map<String, dynamic>.from(
        doc.data(),
      );

      data['cloudId'] = doc.id;

      return data;
    }).toList();
  }

  // ============================================================
  // WINDOWS FIRESTORE LIST
  // ============================================================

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

    final pathParts =
    collectionPath
        .split('/')
        .where(
          (part) =>
      part.trim().isNotEmpty,
    )
        .toList();

    if (pathParts.length < 2) {
      throw Exception(
        'Invalid Firestore collection path: '
            '$collectionPath',
      );
    }

    final encodedPath =
    pathParts
        .map(
      Uri.encodeComponent,
    )
        .join('/');

    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/'
          'projects/$_projectId/'
          'databases/(default)/documents/'
          '$encodedPath'
          '?pageSize=1000',
    );

    print(
      'WINDOWS FIRESTORE LIST: '
          '$uri',
    );

    final response =
    await http.get(
      uri,
      headers: {
        'Authorization':
        'Bearer $token',
        'Content-Type':
        'application/json',
        'Accept':
        'application/json',
      },
    );

    print(
      'WINDOWS FIRESTORE LIST STATUS: '
          '${response.statusCode}',
    );

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      print(
        'WINDOWS FIRESTORE LIST ERROR: '
            '${response.body}',
      );

      throw Exception(
        'Firestore LIST failed: '
            '${_extractError(
          response.body,
        )}',
      );
    }

    final decodedBody =
    jsonDecode(response.body);

    if (decodedBody
    is! Map<String, dynamic>) {
      return [];
    }

    final documents =
        decodedBody['documents']
        as List<dynamic>? ??
            [];

    print(
      'WINDOWS FIRESTORE LIST FOUND: '
          '${documents.length}',
    );

    final result =
    <Map<String, dynamic>>[];

    for (final rawDocument
    in documents) {
      if (rawDocument is! Map) {
        continue;
      }

      final document =
      Map<String, dynamic>.from(
        rawDocument,
      );

      final rawFields =
      document['fields'];

      final fields =
      rawFields is Map
          ? Map<String, dynamic>.from(
        rawFields,
      )
          : <String, dynamic>{};

      final decoded =
      _decodeFirestoreFields(
        fields,
      );

      final documentName =
          document['name']
              ?.toString() ??
              '';

      if (documentName.isNotEmpty) {
        decoded['cloudId'] =
            _documentIdFromName(
              documentName,
            );
      }

      result.add(decoded);
    }

    return result;
  }

  // ============================================================
  // WINDOWS SET DOCUMENT
  // ============================================================

  Future<void> _windowsSetDocument({
    required String path,
    required Map<String, dynamic> fields,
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
        .where(
          (part) =>
      part.trim().isNotEmpty,
    )
        .map(
      Uri.encodeComponent,
    )
        .join('/');

    final uri = Uri.parse(
      'https://firestore.googleapis.com/v1/'
          'projects/$_projectId/'
          'databases/(default)/documents/'
          '$encodedPath',
    );

    final firestoreFields =
    <String, dynamic>{};

    fields.forEach(
          (key, value) {
        firestoreFields[key] =
            _encodeFirestoreValue(value);
      },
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
        'fields': firestoreFields,
      }),
    );

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Firestore SET failed: '
            '${_extractError(
          response.body,
        )}',
      );
    }
  }

  // ============================================================
  // FIRESTORE ENCODE
  // ============================================================

  Map<String, dynamic>
  _encodeFirestoreValue(
      dynamic value,
      ) {
    if (value == null) {
      return {
        'nullValue': null,
      };
    }

    if (value is bool) {
      return {
        'booleanValue': value,
      };
    }

    if (value is int) {
      return {
        'integerValue':
        value.toString(),
      };
    }

    if (value is double) {
      return {
        'doubleValue': value,
      };
    }

    if (value is num) {
      return {
        'doubleValue':
        value.toDouble(),
      };
    }

    if (value is Map) {
      final mapFields =
      <String, dynamic>{};

      value.forEach(
            (key, itemValue) {
          mapFields[key.toString()] =
              _encodeFirestoreValue(
                itemValue,
              );
        },
      );

      return {
        'mapValue': {
          'fields': mapFields,
        },
      };
    }

    if (value is List) {
      return {
        'arrayValue': {
          'values': value
              .map(
            _encodeFirestoreValue,
          )
              .toList(),
        },
      };
    }

    return {
      'stringValue':
      value.toString(),
    };
  }

  // ============================================================
  // FIRESTORE DECODE
  // ============================================================

  Map<String, dynamic>
  _decodeFirestoreFields(
      Map<String, dynamic> fields,
      ) {
    final result =
    <String, dynamic>{};

    fields.forEach(
          (key, value) {
        result[key] =
            _decodeFirestoreValue(
              value,
            );
      },
    );

    return result;
  }

  dynamic _decodeFirestoreValue(
      dynamic value,
      ) {
    if (value is! Map) {
      return value;
    }

    final map =
    Map<String, dynamic>.from(
      value,
    );

    if (map.containsKey(
      'stringValue',
    )) {
      return map['stringValue'];
    }

    if (map.containsKey(
      'integerValue',
    )) {
      return int.tryParse(
        map['integerValue']
            .toString(),
      ) ??
          0;
    }

    if (map.containsKey(
      'doubleValue',
    )) {
      return double.tryParse(
        map['doubleValue']
            .toString(),
      ) ??
          0.0;
    }

    if (map.containsKey(
      'booleanValue',
    )) {
      return map['booleanValue'];
    }

    if (map.containsKey(
      'nullValue',
    )) {
      return null;
    }

    if (map.containsKey(
      'timestampValue',
    )) {
      return map['timestampValue'];
    }

    if (map.containsKey(
      'referenceValue',
    )) {
      return map['referenceValue'];
    }

    if (map.containsKey(
      'arrayValue',
    )) {
      final array =
      map['arrayValue'];

      if (array is Map) {
        final values =
        array['values'];

        if (values is List) {
          return values
              .map(
            _decodeFirestoreValue,
          )
              .toList();
        }
      }

      return [];
    }

    if (map.containsKey(
      'mapValue',
    )) {
      final mapValue =
      map['mapValue'];

      if (mapValue is Map) {
        final nestedFields =
        mapValue['fields'];

        if (nestedFields is Map) {
          return _decodeFirestoreFields(
            Map<String, dynamic>.from(
              nestedFields,
            ),
          );
        }
      }

      return {};
    }

    return map;
  }

  // ============================================================
  // DOCUMENT ID
  // ============================================================

  String _documentIdFromName(
      dynamic name,
      ) {
    final value =
        name?.toString() ?? '';

    if (value.isEmpty) {
      return '';
    }

    final parts =
    value.split('/');

    return parts.isNotEmpty
        ? parts.last
        : '';
  }

  // ============================================================
  // ERROR
  // ============================================================

  String _extractError(
      String body,
      ) {
    try {
      final decoded =
      jsonDecode(body);

      if (decoded is Map) {
        final error =
        decoded['error'];

        if (error is Map) {
          final message =
          error['message'];

          if (message != null) {
            return message.toString();
          }
        }
      }
    } catch (_) {
      // Ignore JSON parse errors.
    }

    return body;
  }
}
