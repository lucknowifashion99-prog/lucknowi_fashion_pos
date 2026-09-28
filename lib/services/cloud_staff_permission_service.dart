import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'cloud_user_service.dart';
import 'shop_context_service.dart';
import 'windows_firebase_auth_service.dart';
import 'windows_firestore_rest_service.dart';

class CloudStaffPermissionService {
  CloudStaffPermissionService._();

  static final CloudStaffPermissionService instance =
      CloudStaffPermissionService._();

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final WindowsFirebaseAuthService _windowsAuth =
      WindowsFirebaseAuthService.instance;

  final WindowsFirestoreRestService _windowsFirestore =
      WindowsFirestoreRestService.instance;

  bool get _isWindows => !kIsWeb && Platform.isWindows;

  Future<String> _requireShopId() async {
    final contextShopId = ShopContextService.instance.shopId;

    if (contextShopId != null && contextShopId.trim().isNotEmpty) {
      return contextShopId.trim();
    }

    if (_isWindows) {
      final uid = _windowsAuth.currentUid;
      if (uid == null || uid.isEmpty) {
        throw Exception('Firebase session is missing. Please login again.');
      }

      final document = await _windowsFirestore.getCurrentUserDocument();
      final fields = Map<String, dynamic>.from(
        document['fields'] as Map? ?? {},
      );

      final shopId = _readStringField(fields, 'shopId');
      if (shopId == null || shopId.trim().isEmpty) {
        throw Exception('Shop account is not connected. Please login again.');
      }

      ShopContextService.instance.setShop(shopId.trim());
      return shopId.trim();
    }

    final shopId = await CloudUserService.instance.getCurrentShopId();
    if (shopId == null || shopId.trim().isEmpty) {
      throw Exception('Shop account is not connected. Please login again.');
    }

    ShopContextService.instance.setShop(shopId.trim());
    return shopId.trim();
  }

  String _path(String shopId, int staffId) {
    return 'shops/$shopId/staff_permissions/$staffId';
  }

  Future<void> savePermissions({
    required int staffId,
    required Map<String, bool> permissions,
  }) async {
    final shopId = await _requireShopId();

    final cleanPermissions = <String, bool>{
      for (final entry in permissions.entries)
        entry.key: entry.value,
    };

    final data = <String, dynamic>{
      'shopId': shopId,
      'staffId': staffId,
      'permissions': cleanPermissions,
      'updatedAt': DateTime.now().toUtc().toIso8601String(),
    };

    if (_isWindows) {
      await _windowsFirestore.setDocument(
        path: _path(shopId, staffId),
        fields: _toFirestoreFields(data),
      );
    } else {
      await _firestore
          .collection('shops')
          .doc(shopId)
          .collection('staff_permissions')
          .doc(staffId.toString())
          .set(data, SetOptions(merge: true));
    }

    debugPrint(
      'Staff permission cloud sync SUCCESS: '
      'shops/$shopId/staff_permissions/$staffId',
    );
  }

  Future<Map<String, bool>?> getPermissions({
    required int staffId,
  }) async {
    final shopId = await _requireShopId();

    Map<String, dynamic>? data;

    if (_isWindows) {
      try {
        final document =
        await _windowsFirestore.getDocument(
          path: 'shops/$shopId/staff_permissions/$staffId',
        );

        if (document == null) {
          return null;
        }

        final fields = document['fields'];
        if (fields is! Map) {
          return null;
        }

        data = _decodeFirestoreFields(
          Map<String, dynamic>.from(fields),
        );
      } catch (e) {
        debugPrint('Windows permission cloud read error: $e');
        return null;
      }
    } else {
      final snapshot = await _firestore
          .collection('shops')
          .doc(shopId)
          .collection('staff_permissions')
          .doc(staffId.toString())
          .get();

      if (!snapshot.exists) {
        return null;
      }

      data = snapshot.data();
    }

    if (data == null) {
      return null;
    }

    final rawPermissions = data['permissions'];
    if (rawPermissions is! Map) {
      return null;
    }

    final result = <String, bool>{};
    for (final entry in rawPermissions.entries) {
      final value = entry.value;
      result[entry.key.toString()] =
          value == true || value == 1 || value.toString() == 'true';
    }

    return result;
  }

  Future<bool> hasCloudPermissions({
    required int staffId,
  }) async {
    final permissions = await getPermissions(staffId: staffId);
    return permissions != null;
  }

  Map<String, dynamic> _toFirestoreFields(
      Map<String, dynamic> data,
      ) {
    final fields = <String, dynamic>{};

    for (final entry in data.entries) {
      fields[entry.key] = _toFirestoreValue(entry.value);
    }

    return fields;
  }

  Map<String, dynamic> _toFirestoreValue(dynamic value) {
    if (value == null) {
      return {'nullValue': null};
    }

    if (value is bool) {
      return {'booleanValue': value};
    }

    if (value is int) {
      return {'integerValue': value.toString()};
    }

    if (value is double) {
      return {'doubleValue': value};
    }

    if (value is num) {
      return {'doubleValue': value.toDouble()};
    }

    if (value is Map) {
      return {
        'mapValue': {
          'fields': _toFirestoreFields(
            Map<String, dynamic>.from(value),
          ),
        },
      };
    }

    if (value is List) {
      return {
        'arrayValue': {
          'values': value
              .map(_toFirestoreValue)
              .toList(),
        },
      };
    }

    return {'stringValue': value.toString()};
  }

  Map<String, dynamic> _decodeFirestoreFields(
      Map<String, dynamic> fields,
      ) {
    final result = <String, dynamic>{};

    for (final entry in fields.entries) {
      result[entry.key] = _decodeFirestoreValue(entry.value);
    }

    return result;
  }

  dynamic _decodeFirestoreValue(dynamic value) {
    if (value is! Map) {
      return value;
    }

    final map = Map<String, dynamic>.from(value);

    if (map.containsKey('stringValue')) {
      return map['stringValue'];
    }

    if (map.containsKey('integerValue')) {
      return int.tryParse(map['integerValue'].toString()) ?? 0;
    }

    if (map.containsKey('doubleValue')) {
      return double.tryParse(map['doubleValue'].toString()) ?? 0.0;
    }

    if (map.containsKey('booleanValue')) {
      return map['booleanValue'] == true;
    }

    if (map.containsKey('nullValue')) {
      return null;
    }

    if (map.containsKey('mapValue')) {
      final mapValue = map['mapValue'];
      if (mapValue is Map) {
        final nestedFields = mapValue['fields'];
        if (nestedFields is Map) {
          return _decodeFirestoreFields(
            Map<String, dynamic>.from(nestedFields),
          );
        }
      }
      return <String, dynamic>{};
    }

    if (map.containsKey('arrayValue')) {
      final arrayValue = map['arrayValue'];
      if (arrayValue is Map) {
        final values = arrayValue['values'];
        if (values is List) {
          return values.map(_decodeFirestoreValue).toList();
        }
      }
      return <dynamic>[];
    }

    return map;
  }

  String? _readStringField(
      Map<String, dynamic> fields,
      String key,
      ) {
    final raw = fields[key];
    if (raw is Map && raw['stringValue'] != null) {
      return raw['stringValue'].toString();
    }
    return null;
  }
}