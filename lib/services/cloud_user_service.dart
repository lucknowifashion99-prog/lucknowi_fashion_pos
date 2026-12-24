import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shop_context_service.dart';
import 'windows_firebase_auth_service.dart';
import 'windows_firestore_rest_service.dart';

class CloudUserService {
  CloudUserService._();

  static final CloudUserService instance =
  CloudUserService._();

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  final FirebaseAuth _auth =
      FirebaseAuth.instance;

  final WindowsFirebaseAuthService _windowsAuth =
      WindowsFirebaseAuthService.instance;

  final WindowsFirestoreRestService _windowsFirestore =
      WindowsFirestoreRestService.instance;

  static const String _shopIdKey = 'cloud_shop_id';

  static const String _usernameKey = 'cloud_username';

  static const String _roleKey = 'cloud_role';

  static const String _phoneKey = 'cloud_phone';

  // =========================================================
  // CURRENT FIREBASE UID
  // =========================================================

  String? get currentUid {
    // -------------------------------------------------------
    // NATIVE FIREBASE
    // -------------------------------------------------------

    final nativeUid = _auth.currentUser?.uid;

    if (nativeUid != null && nativeUid.isNotEmpty) {
      return nativeUid;
    }

    // -------------------------------------------------------
    // WINDOWS FIREBASE REST
    // -------------------------------------------------------

    return _windowsAuth.currentUid;
  }

  // =========================================================
  // LOAD CURRENT USER
  // =========================================================

  Future<Map<String, dynamic>?> loadCurrentUserData() async {
    // -------------------------------------------------------
    // 1. WINDOWS FIREBASE REST SESSION
    // -------------------------------------------------------

    if (_windowsAuth.currentUid != null &&
        _windowsAuth.currentUid!.isNotEmpty &&
        _windowsAuth.idToken != null &&
        _windowsAuth.idToken!.isNotEmpty) {
      try {
        final document =
        await _windowsFirestore.getCurrentUserDocument();

        final rawFields = document['fields'];

        if (rawFields is Map) {
          final fields =
          Map<String, dynamic>.from(rawFields);

          final data = _decodeFirestoreFields(fields);

          if (data.isNotEmpty) {
            return data;
          }
        }
      } catch (e) {
        // ---------------------------------------------------
        // IMPORTANT:
        // Do NOT return null here.
        //
        // OTP/custom-token login may have a valid native
        // Firebase session. So we continue below.
        // ---------------------------------------------------

        // ignore: avoid_print
        print(
          'WINDOWS CLOUD USER LOAD WARNING: $e',
        );
      }
    }

    // -------------------------------------------------------
    // 2. NATIVE FIREBASE AUTH SESSION
    // -------------------------------------------------------

    final user = _auth.currentUser;

    if (user != null) {
      try {
        final snapshot = await _firestore
            .collection('users')
            .doc(user.uid)
            .get();

        if (snapshot.exists) {
          final data = snapshot.data();

          if (data != null && data.isNotEmpty) {
            return data;
          }
        }
      } catch (e) {
        // ---------------------------------------------------
        // Native Firebase lookup failed.
        // ---------------------------------------------------

        // ignore: avoid_print
        print(
          'NATIVE CLOUD USER LOAD WARNING: $e',
        );
      }
    }

    // -------------------------------------------------------
    // 3. NO VERIFIED FIREBASE USER
    // -------------------------------------------------------

    return null;
  }

  // =========================================================
  // GET CURRENT SHOP ID
  // =========================================================

  Future<String?> getCurrentShopId() async {
    // IMPORTANT:
    // Saved SharedPreferences shopId is NOT treated as
    // authentication proof.
    //
    // First verify the authenticated Firebase user and read
    // shopId from users/{uid}.

    final data = await loadCurrentUserData();

    final cloudShopId =
    data?['shopId']?.toString().trim();

    if (cloudShopId != null &&
        cloudShopId.isNotEmpty) {
      // -----------------------------------------------------
      // SAVE VERIFIED SHOP ID LOCALLY
      // -----------------------------------------------------

      final prefs =
      await SharedPreferences.getInstance();

      await prefs.setString(
        _shopIdKey,
        cloudShopId,
      );

      // -----------------------------------------------------
      // UPDATE GLOBAL SHOP CONTEXT
      // -----------------------------------------------------

      ShopContextService.instance.setShop(
        cloudShopId,
      );

      return cloudShopId;
    }

    // -------------------------------------------------------
    // NO VERIFIED SHOP
    // -------------------------------------------------------

    ShopContextService.instance.clear();

    return null;
  }

  // =========================================================
  // SAVE CURRENT USER SESSION
  // =========================================================

  Future<void> saveCurrentUserSession(
      Map<String, dynamic> data,
      ) async {
    final prefs =
    await SharedPreferences.getInstance();

    final shopId =
    data['shopId']?.toString().trim();

    final username =
    data['username']?.toString().trim();

    final role =
    data['role']?.toString().trim();

    final phone =
    data['phoneNumber']?.toString().trim();

    // -------------------------------------------------------
    // SHOP ID
    // -------------------------------------------------------

    if (shopId != null && shopId.isNotEmpty) {
      await prefs.setString(
        _shopIdKey,
        shopId,
      );

      ShopContextService.instance.setShop(
        shopId,
      );
    }

    // -------------------------------------------------------
    // USERNAME
    // -------------------------------------------------------

    if (username != null && username.isNotEmpty) {
      await prefs.setString(
        _usernameKey,
        username,
      );
    }

    // -------------------------------------------------------
    // ROLE
    // -------------------------------------------------------

    if (role != null && role.isNotEmpty) {
      await prefs.setString(
        _roleKey,
        role,
      );
    }

    // -------------------------------------------------------
    // PHONE
    // -------------------------------------------------------

    if (phone != null && phone.isNotEmpty) {
      await prefs.setString(
        _phoneKey,
        phone,
      );
    }
  }

  // =========================================================
  // SAVED SHOP ID
  // =========================================================

  Future<String?> getSavedShopId() async {
    final prefs =
    await SharedPreferences.getInstance();

    final shopId =
    prefs.getString(_shopIdKey);

    if (shopId != null &&
        shopId.trim().isNotEmpty) {
      return shopId.trim();
    }

    return null;
  }

  // =========================================================
  // SAVED USERNAME
  // =========================================================

  Future<String?> getSavedUsername() async {
    final prefs =
    await SharedPreferences.getInstance();

    return prefs.getString(_usernameKey);
  }

  // =========================================================
  // SAVED ROLE
  // =========================================================

  Future<String?> getSavedRole() async {
    final prefs =
    await SharedPreferences.getInstance();

    return prefs.getString(_roleKey);
  }

  // =========================================================
  // SAVED PHONE
  // =========================================================

  Future<String?> getSavedPhone() async {
    final prefs =
    await SharedPreferences.getInstance();

    return prefs.getString(_phoneKey);
  }

  // =========================================================
  // CLEAR SESSION / LOGOUT
  // =========================================================

  Future<void> clearSession() async {
    final prefs =
    await SharedPreferences.getInstance();

    await prefs.remove(_shopIdKey);

    await prefs.remove(_usernameKey);

    await prefs.remove(_roleKey);

    await prefs.remove(_phoneKey);

    // IMPORTANT:
    // Never leave previous shop active after logout.
    ShopContextService.instance.clear();
  }

  // =========================================================
  // LOAD SHOP DATA
  // =========================================================

  Future<Map<String, dynamic>?> loadShopData(
      String shopId,
      ) async {
    final cleanShopId = shopId.trim();

    if (cleanShopId.isEmpty) {
      return null;
    }

    // -------------------------------------------------------
    // WINDOWS
    // -------------------------------------------------------

    if (_windowsAuth.currentUid != null &&
        _windowsAuth.currentUid!.isNotEmpty &&
        _windowsAuth.idToken != null &&
        _windowsAuth.idToken!.isNotEmpty) {
      try {
        final document =
        await _windowsFirestore.getDocument(
          path: 'shops/$cleanShopId',
        );

        final rawFields = document['fields'];

        if (rawFields is Map) {
          return _decodeFirestoreFields(
            Map<String, dynamic>.from(rawFields),
          );
        }
      } catch (_) {
        // Fall through to native Firebase.
      }
    }

    // -------------------------------------------------------
    // NATIVE FIREBASE
    // -------------------------------------------------------

    try {
      final snapshot = await _firestore
          .collection('shops')
          .doc(cleanShopId)
          .get();

      if (!snapshot.exists) {
        return null;
      }

      return snapshot.data();
    } catch (_) {
      return null;
    }
  }

  // =========================================================
  // LOAD GENERAL SETTINGS
  // =========================================================

  Future<Map<String, dynamic>?> loadGeneralSettings(
      String shopId,
      ) async {
    final cleanShopId = shopId.trim();

    if (cleanShopId.isEmpty) {
      return null;
    }

    try {
      final snapshot = await _firestore
          .collection('shops')
          .doc(cleanShopId)
          .collection('settings')
          .doc('general')
          .get();

      if (!snapshot.exists) {
        return null;
      }

      return snapshot.data();
    } catch (_) {
      return null;
    }
  }

  // =========================================================
  // FIRESTORE REST DECODER
  // =========================================================

  Map<String, dynamic> _decodeFirestoreFields(
      Map<String, dynamic> fields,
      ) {
    final result =
    <String, dynamic>{};

    for (final entry in fields.entries) {
      result[entry.key] =
          _decodeFirestoreValue(
            entry.value,
          );
    }

    return result;
  }

  // =========================================================
  // FIRESTORE VALUE DECODER
  // =========================================================

  dynamic _decodeFirestoreValue(
      dynamic value,
      ) {
    if (value is! Map) {
      return value;
    }

    final map =
    Map<String, dynamic>.from(value);

    // -------------------------------------------------------
    // STRING
    // -------------------------------------------------------

    if (map.containsKey('stringValue')) {
      return map['stringValue'];
    }

    // -------------------------------------------------------
    // INTEGER
    // -------------------------------------------------------

    if (map.containsKey('integerValue')) {
      return int.tryParse(
        map['integerValue'].toString(),
      ) ??
          0;
    }

    // -------------------------------------------------------
    // DOUBLE
    // -------------------------------------------------------

    if (map.containsKey('doubleValue')) {
      return double.tryParse(
        map['doubleValue'].toString(),
      ) ??
          0.0;
    }

    // -------------------------------------------------------
    // BOOLEAN
    // -------------------------------------------------------

    if (map.containsKey('booleanValue')) {
      return map['booleanValue'];
    }

    // -------------------------------------------------------
    // NULL
    // -------------------------------------------------------

    if (map.containsKey('nullValue')) {
      return null;
    }

    // -------------------------------------------------------
    // TIMESTAMP
    // -------------------------------------------------------

    if (map.containsKey('timestampValue')) {
      return map['timestampValue'];
    }

    // -------------------------------------------------------
    // REFERENCE
    // -------------------------------------------------------

    if (map.containsKey('referenceValue')) {
      return map['referenceValue'];
    }

    // -------------------------------------------------------
    // ARRAY
    // -------------------------------------------------------

    if (map.containsKey('arrayValue')) {
      final arrayData =
      map['arrayValue'];

      if (arrayData is Map) {
        final values =
        arrayData['values'];

        if (values is List) {
          return values
              .map(_decodeFirestoreValue)
              .toList();
        }
      }

      return [];
    }

    // -------------------------------------------------------
    // MAP
    // -------------------------------------------------------

    if (map.containsKey('mapValue')) {
      final mapData =
      map['mapValue'];

      if (mapData is Map) {
        final fields =
        mapData['fields'];

        if (fields is Map) {
          return _decodeFirestoreFields(
            Map<String, dynamic>.from(
              fields,
            ),
          );
        }
      }

      return {};
    }

    return map;
  }
}