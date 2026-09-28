import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'cloud_user_service.dart';
import 'shop_context_service.dart';
import 'windows_firebase_auth_service.dart';
import 'windows_firestore_rest_service.dart';

class CloudProductService {
  CloudProductService._();

  static final CloudProductService instance =
  CloudProductService._();

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final WindowsFirestoreRestService _windowsFirestore =
      WindowsFirestoreRestService.instance;

  final WindowsFirebaseAuthService _windowsAuth =
      WindowsFirebaseAuthService.instance;

  // =========================================================
  // PLATFORM
  // =========================================================

  bool get _isWindows =>
      !kIsWeb && Platform.isWindows;

  // =========================================================
  // SHOP ID
  // =========================================================

  Future<String> _requireShopId() async {
    // -------------------------------------------------------
    // FIRST PRIORITY: CURRENT SHOP CONTEXT
    // -------------------------------------------------------

    final contextShopId =
        ShopContextService.instance.shopId;

    if (contextShopId != null &&
        contextShopId.trim().isNotEmpty) {
      return contextShopId.trim();
    }

    // -------------------------------------------------------
    // WINDOWS
    // -------------------------------------------------------

    if (_isWindows) {
      final uid =
          _windowsAuth.currentUid;

      if (uid == null || uid.isEmpty) {
        throw Exception(
          'Firebase session is missing. Please login again.',
        );
      }

      final document =
      await _windowsFirestore
          .getCurrentUserDocument();

      final fields =
          document['fields']
          as Map<String, dynamic>? ??
              {};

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

      final cleanShopId =
      shopId.trim();

      ShopContextService.instance
          .setShop(cleanShopId);

      return cleanShopId;
    }

    // -------------------------------------------------------
    // ANDROID / NATIVE FIREBASE
    // -------------------------------------------------------

    final shopId =
    await CloudUserService.instance
        .getCurrentShopId();

    if (shopId == null ||
        shopId.trim().isEmpty) {
      throw Exception(
        'Shop account is not connected. Please login again.',
      );
    }

    final cleanShopId =
    shopId.trim();

    ShopContextService.instance
        .setShop(cleanShopId);

    return cleanShopId;
  }

  // =========================================================
  // NATIVE FIRESTORE COLLECTIONS
  // =========================================================

  Future<
      CollectionReference<Map<String, dynamic>>>
  _productsCollection() async {
    final shopId =
    await _requireShopId();

    return _firestore
        .collection('shops')
        .doc(shopId)
        .collection('products');
  }

  Future<
      CollectionReference<Map<String, dynamic>>>
  _variantsCollection() async {
    final shopId =
    await _requireShopId();

    return _firestore
        .collection('shops')
        .doc(shopId)
        .collection('variants');
  }

  // =========================================================
  // SAVE PRODUCT
  // =========================================================

  Future<void> saveProduct({
    required int localId,
    required Map<String, dynamic> data,
  }) async {
    final shopId =
    await _requireShopId();

    final cloudData =
    <String, dynamic>{
      ...data,
      'shopId': shopId,
      'localId': localId,
      'syncedAt':
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    };

    // -------------------------------------------------------
    // WINDOWS REST
    // -------------------------------------------------------

    if (_isWindows) {
      final path =
          'shops/$shopId/products/$localId';

      final fields =
      _toFirestoreFields(
        cloudData,
      );

      await _windowsFirestore.setDocument(
        path: path,
        fields: fields,
      );

      debugPrint(
        'Windows Product Cloud Sync SUCCESS: $path',
      );

      return;
    }

    // -------------------------------------------------------
    // ANDROID / NATIVE FIREBASE
    // -------------------------------------------------------

    final collection =
    await _productsCollection();

    await collection
        .doc(localId.toString())
        .set(
      cloudData,
      SetOptions(
        merge: true,
      ),
    );

    debugPrint(
      'Native Product Cloud Sync SUCCESS: '
          'shops/$shopId/products/$localId',
    );
  }

  // =========================================================
  // SAVE VARIANT
  // =========================================================

  Future<void> saveVariant({
    required int localId,
    required Map<String, dynamic> data,
  }) async {
    final shopId =
    await _requireShopId();

    final cloudData =
    <String, dynamic>{
      ...data,
      'shopId': shopId,
      'localId': localId,
      'syncedAt':
      DateTime.now()
          .toUtc()
          .toIso8601String(),
    };

    // -------------------------------------------------------
    // WINDOWS REST
    // -------------------------------------------------------

    if (_isWindows) {
      final path =
          'shops/$shopId/variants/$localId';

      final fields =
      _toFirestoreFields(
        cloudData,
      );

      await _windowsFirestore.setDocument(
        path: path,
        fields: fields,
      );

      debugPrint(
        'Windows Variant Cloud Sync SUCCESS: $path',
      );

      return;
    }

    // -------------------------------------------------------
    // ANDROID / NATIVE FIREBASE
    // -------------------------------------------------------

    final collection =
    await _variantsCollection();

    await collection
        .doc(localId.toString())
        .set(
      cloudData,
      SetOptions(
        merge: true,
      ),
    );

    debugPrint(
      'Native Variant Cloud Sync SUCCESS: '
          'shops/$shopId/variants/$localId',
    );
  }

  // =========================================================
  // GET ALL PRODUCTS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getCloudProducts() async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      return _listDocuments(
        'shops/$shopId/products',
      );
    }

    final collection =
    await _productsCollection();

    final snapshot =
    await collection.get();

    return snapshot.docs.map(
          (doc) {
        final data =
        doc.data();

        return {
          ...data,
          'cloudId': doc.id,
        };
      },
    ).toList();
  }

  // =========================================================
  // GET ALL VARIANTS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getCloudVariants() async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      return _listDocuments(
        'shops/$shopId/variants',
      );
    }

    final collection =
    await _variantsCollection();

    final snapshot =
    await collection.get();

    return snapshot.docs.map(
          (doc) {
        final data =
        doc.data();

        return {
          ...data,
          'cloudId': doc.id,
        };
      },
    ).toList();
  }

  // =========================================================
  // GET PRODUCT
  // =========================================================

  Future<Map<String, dynamic>?>
  getProduct(
      int localId,
      ) async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      try {
        final document =
        await _windowsFirestore.getDocument(
          path:
          'shops/$shopId/products/$localId',
        );

        final fields =
            document['fields']
            as Map<String, dynamic>? ??
                {};

        return {
          ..._decodeFirestoreFields(
            fields,
          ),
          'cloudId':
          localId.toString(),
        };
      } catch (_) {
        return null;
      }
    }

    final collection =
    await _productsCollection();

    final snapshot =
    await collection
        .doc(localId.toString())
        .get();

    if (!snapshot.exists) {
      return null;
    }

    final data =
    snapshot.data();

    if (data == null) {
      return null;
    }

    return {
      ...data,
      'cloudId': snapshot.id,
    };
  }

  // =========================================================
  // GET VARIANT
  // =========================================================

  Future<Map<String, dynamic>?>
  getVariant(
      int localId,
      ) async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      try {
        final document =
        await _windowsFirestore.getDocument(
          path:
          'shops/$shopId/variants/$localId',
        );

        final fields =
            document['fields']
            as Map<String, dynamic>? ??
                {};

        return {
          ..._decodeFirestoreFields(
            fields,
          ),
          'cloudId':
          localId.toString(),
        };
      } catch (_) {
        return null;
      }
    }

    final collection =
    await _variantsCollection();

    final snapshot =
    await collection
        .doc(localId.toString())
        .get();

    if (!snapshot.exists) {
      return null;
    }

    final data =
    snapshot.data();

    if (data == null) {
      return null;
    }

    return {
      ...data,
      'cloudId': snapshot.id,
    };
  }

  // =========================================================
  // DELETE PRODUCT
  // =========================================================

  Future<void> deleteProduct(
      int localId,
      ) async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      await _windowsFirestore.deleteDocument(
        path:
        'shops/$shopId/products/$localId',
      );

      debugPrint(
        'Windows Product Cloud Delete SUCCESS',
      );

      return;
    }

    final collection =
    await _productsCollection();

    await collection
        .doc(localId.toString())
        .delete();
  }

  // =========================================================
  // DELETE VARIANT
  // =========================================================

  Future<void> deleteVariant(
      int localId,
      ) async {
    final shopId =
    await _requireShopId();

    if (_isWindows) {
      await _windowsFirestore.deleteDocument(
        path:
        'shops/$shopId/variants/$localId',
      );

      debugPrint(
        'Windows Variant Cloud Delete SUCCESS',
      );

      return;
    }

    final collection =
    await _variantsCollection();

    await collection
        .doc(localId.toString())
        .delete();
  }

  // =========================================================
  // WINDOWS - LIST DOCUMENTS
  // =========================================================

  Future<List<Map<String, dynamic>>> _listDocuments(
      String collectionPath,
      ) async {
    final documents = await _windowsFirestore.listDocuments(
      path: collectionPath,
    );

    return documents.map((document) {
      final name =
          document['name']?.toString() ?? '';

      final parts = name.split('/');

      final documentId =
      parts.isNotEmpty ? parts.last : '';

      final fields =
          document['fields']
          as Map<String, dynamic>? ??
              {};

      final decoded =
      _decodeFirestoreFields(fields);

      return {
        ...decoded,
        'id': _toInt(decoded['localId']) ??
            _toInt(documentId),
        'cloudId': documentId,
      };
    }).toList();
  }

  // =========================================================
  // FIRESTORE FIELD ENCODER
  // =========================================================

  Map<String, dynamic>
  _toFirestoreFields(
      Map<String, dynamic> data,
      ) {
    final result =
    <String, dynamic>{};

    for (final entry
    in data.entries) {
      result[entry.key] =
          _toFirestoreValue(
            entry.value,
          );
    }

    return result;
  }

  dynamic _toFirestoreValue(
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

    if (value is DateTime) {
      return {
        'timestampValue':
        value.toUtc().toIso8601String(),
      };
    }

    if (value is List) {
      return {
        'arrayValue': {
          'values': value
              .map(
            _toFirestoreValue,
          )
              .toList(),
        },
      };
    }

    if (value is Map) {
      return {
        'mapValue': {
          'fields':
          _toFirestoreFields(
            Map<String, dynamic>.from(
              value,
            ),
          ),
        },
      };
    }

    return {
      'stringValue':
      value.toString(),
    };
  }

  // =========================================================
  // FIRESTORE FIELD DECODER
  // =========================================================

  Map<String, dynamic>
  _decodeFirestoreFields(
      Map<String, dynamic> fields,
      ) {
    final result =
    <String, dynamic>{};

    for (final entry
    in fields.entries) {
      result[entry.key] =
          _decodeFirestoreValue(
            entry.value,
          );
    }

    return result;
  }

  dynamic _decodeFirestoreValue(
      dynamic value,
      ) {
    if (value is! Map<String, dynamic>) {
      return value;
    }

    if (value.containsKey(
      'stringValue',
    )) {
      return value['stringValue'];
    }

    if (value.containsKey(
      'integerValue',
    )) {
      return int.tryParse(
        value['integerValue']
            .toString(),
      ) ??
          0;
    }

    if (value.containsKey(
      'doubleValue',
    )) {
      return double.tryParse(
        value['doubleValue']
            .toString(),
      ) ??
          0.0;
    }

    if (value.containsKey(
      'booleanValue',
    )) {
      return value['booleanValue'];
    }

    if (value.containsKey(
      'timestampValue',
    )) {
      return value['timestampValue'];
    }

    if (value.containsKey(
      'referenceValue',
    )) {
      return value['referenceValue'];
    }

    if (value.containsKey(
      'nullValue',
    )) {
      return null;
    }

    if (value.containsKey(
      'arrayValue',
    )) {
      final arrayData =
      value['arrayValue']
      as Map<String, dynamic>?;

      final values =
          arrayData?['values']
          as List<dynamic>? ??
              [];

      return values
          .map(
        _decodeFirestoreValue,
      )
          .toList();
    }

    if (value.containsKey(
      'mapValue',
    )) {
      final mapData =
      value['mapValue']
      as Map<String, dynamic>?;

      final mapFields =
          mapData?['fields']
          as Map<String, dynamic>? ??
              {};

      return _decodeFirestoreFields(
        mapFields,
      );
    }

    return value;
  }

  // =========================================================
  // STRING FIELD
  // =========================================================

  String? _readStringField(
      Map<String, dynamic> fields,
      String key,
      ) {
    final field =
    fields[key];

    if (field is Map<String, dynamic>) {
      return field['stringValue']
          ?.toString();
    }

    return null;
  }

  // =========================================================
  // HTTP ERROR
  // =========================================================

  String _extractHttpError(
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
          'Firestore request failed.';
    } catch (_) {
      return 'Firestore request failed.';
    }
  }

  // =========================================================
  // INT
  // =========================================================

  int _toInt(
      dynamic value,
      ) {
    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }
}