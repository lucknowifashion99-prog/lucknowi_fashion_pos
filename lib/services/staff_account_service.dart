import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import 'cloud_user_service.dart';
import 'shop_context_service.dart';
import 'windows_firebase_auth_service.dart';
import 'windows_firestore_rest_service.dart';

class StaffAccountResult {
  final String uid;
  final String username;
  final String role;
  final String? phoneNumber;
  final String shopId;

  const StaffAccountResult({
    required this.uid,
    required this.username,
    required this.role,
    required this.phoneNumber,
    required this.shopId,
  });
}

class StaffAccountService {
  StaffAccountService._();

  static final StaffAccountService instance =
  StaffAccountService._();

  final CloudUserService _cloudUser =
      CloudUserService.instance;

  final WindowsFirebaseAuthService _windowsAuth =
      WindowsFirebaseAuthService.instance;

  final WindowsFirestoreRestService _windowsFirestore =
      WindowsFirestoreRestService.instance;

  final FirebaseFirestore _firestore =
      FirebaseFirestore.instance;

  // =========================================================
  // CREATE STAFF ACCOUNT
  // Existing Owner -> Staff/Admin
  // =========================================================

  Future<StaffAccountResult> createStaffAccount({
    required String name,
    required String username,
    required String password,
    required String role,
    String? phoneNumber,
  }) async {
    final cleanName = name.trim();
    final cleanUsername = username.trim().toLowerCase();
    final cleanPassword = password.trim();
    final cleanRole = role.trim();
    final cleanPhone = phoneNumber?.trim();

    // -------------------------------------------------------
    // VALIDATION
    // -------------------------------------------------------

    if (cleanName.isEmpty) {
      throw ArgumentError(
        'Staff name cannot be empty.',
      );
    }

    if (cleanUsername.isEmpty) {
      throw ArgumentError(
        'Staff username cannot be empty.',
      );
    }

    if (!RegExp(
      r'^[a-zA-Z0-9._-]{3,30}$',
    ).hasMatch(cleanUsername)) {
      throw ArgumentError(
        'Username can contain only letters, numbers, '
            'dot, underscore and hyphen.',
      );
    }

    if (cleanPassword.length < 6) {
      throw ArgumentError(
        'Staff password must be at least 6 characters.',
      );
    }

    if (cleanRole.isEmpty) {
      throw ArgumentError(
        'Staff role cannot be empty.',
      );
    }

    if (cleanRole == 'Owner') {
      throw ArgumentError(
        'Owner account cannot be created from Staff Management.',
      );
    }

    // -------------------------------------------------------
    // VERIFY CURRENT OWNER + SHOP
    // -------------------------------------------------------

    final currentUser =
    await _cloudUser.loadCurrentUserData();

    if (currentUser == null) {
      throw Exception(
        'Current owner session could not be verified. '
            'Please login again.',
      );
    }

    final currentRole =
        currentUser['role']
            ?.toString()
            .trim() ??
            '';

    if (currentRole != 'Owner') {
      throw Exception(
        'Only the Owner can create staff accounts.',
      );
    }

    final cloudShopId =
        currentUser['shopId']
            ?.toString()
            .trim() ??
            '';

    if (cloudShopId.isEmpty) {
      throw Exception(
        'Owner shop ID is missing. Please login again.',
      );
    }

    ShopContextService.instance.setShop(
      cloudShopId,
    );

    // -------------------------------------------------------
    // WINDOWS:
    // REFRESH EXISTING OWNER SESSION
    // -------------------------------------------------------

    if (!kIsWeb && Platform.isWindows) {
      final refreshed =
      await _windowsAuth.restoreSession();

      if (refreshed == null) {
        throw Exception(
          'Firebase session expired. Please login again.',
        );
      }
    }

    // -------------------------------------------------------
    // CREATE FIREBASE STAFF ACCOUNT
    //
    // IMPORTANT:
    // createAccount() does NOT replace the current Owner
    // session.
    //
    // DO NOT LOGIN AS THE NEW STAFF HERE.
    // The Owner token must remain active so the Owner can
    // create the staff profile.
    // -------------------------------------------------------

    String staffUid;

    try {
      final firebaseResult =
      await _windowsAuth.createAccount(
        username: cleanUsername,
        password: cleanPassword,
      );

      final createdUid =
      firebaseResult?.uid?.trim();

      if (createdUid == null ||
          createdUid.isEmpty) {
        throw Exception(
          'Firebase did not return a staff UID.',
        );
      }

      staffUid = createdUid;
    } catch (e) {
      final message = e.toString().toLowerCase();

      if (message.contains('email_exists') ||
          message.contains('email exists') ||
          message.contains('already exists')) {
        throw Exception(
          'This Staff ID already exists. '
              'Please use another username.',
        );
      }

      rethrow;
    }

    // -------------------------------------------------------
    // FIRESTORE STAFF USER PROFILE
    // -------------------------------------------------------

    final now =
    DateTime.now().toIso8601String();

    final cloudData =
    <String, dynamic>{
      'uid': staffUid,
      'firebaseUid': staffUid,
      'shopId': cloudShopId,
      'name': cleanName,
      'username': cleanUsername,
      'phoneNumber': cleanPhone ?? '',
      'role': cleanRole,
      'isActive': true,
      'createdAt': now,
      'updatedAt': now,
    };

    try {
      if (!kIsWeb && Platform.isWindows) {
        // Current Owner token is still active here.
        await _windowsFirestore.setDocument(
          path: 'users/$staffUid',
          fields: _toFirestoreFields(
            cloudData,
          ),
        );
      } else {
        await _firestore
            .collection('users')
            .doc(staffUid)
            .set(cloudData);
      }
    } catch (e) {
      rethrow;
    }

    // -------------------------------------------------------
    // IMPORTANT:
    // Owner session remains active.
    // We do NOT login as staff.
    // -------------------------------------------------------

    return StaffAccountResult(
      uid: staffUid,
      username: cleanUsername,
      role: cleanRole,
      phoneNumber: cleanPhone,
      shopId: cloudShopId,
    );
  }

  // =========================================================
  // CREATE NEW OWNER / SHOP ACCOUNT
  // Public Registration
  // =========================================================

  Future<StaffAccountResult> createOwnerAccount({
    required String name,
    required String shopName,
    required String username,
    required String password,
    required String phoneNumber,
  }) async {
    final cleanName = name.trim();
    final cleanShopName = shopName.trim();
    final cleanUsername =
    username.trim().toLowerCase();
    final cleanPassword = password.trim();
    final cleanPhone = phoneNumber.trim();

    // -------------------------------------------------------
    // VALIDATION
    // -------------------------------------------------------

    if (cleanName.isEmpty) {
      throw ArgumentError(
        'Owner name cannot be empty.',
      );
    }

    if (cleanShopName.isEmpty) {
      throw ArgumentError(
        'Shop name cannot be empty.',
      );
    }

    if (cleanUsername.isEmpty) {
      throw ArgumentError(
        'Username cannot be empty.',
      );
    }

    if (!RegExp(
      r'^[a-zA-Z0-9._-]{3,30}$',
    ).hasMatch(cleanUsername)) {
      throw ArgumentError(
        'Username can contain only letters, numbers, '
            'dot, underscore and hyphen.',
      );
    }

    if (cleanPassword.length < 6) {
      throw ArgumentError(
        'Password must be at least 6 characters.',
      );
    }

    if (!RegExp(
      r'^\+91[6-9]\d{9}$',
    ).hasMatch(cleanPhone)) {
      throw ArgumentError(
        'Please enter a valid Indian mobile number.',
      );
    }

    // -------------------------------------------------------
    // CREATE OR RECOVER FIREBASE OWNER ACCOUNT
    // -------------------------------------------------------
    //
    // New account:
    //   createAccount() -> login()
    //
    // Existing account:
    //   login() -> recover/complete Firestore documents
    //
    // This is important because your previous test already
    // created the Firebase Auth account.
    // -------------------------------------------------------

    String ownerUid;

    try {
      final firebaseResult =
      await _windowsAuth.createAccount(
        username: cleanUsername,
        password: cleanPassword,
      );

      final createdUid =
      firebaseResult?.uid?.trim();

      if (createdUid == null ||
          createdUid.isEmpty) {
        throw Exception(
          'Firebase did not return Owner UID.',
        );
      }

      ownerUid = createdUid;
    } catch (e) {
      final message = e.toString().toLowerCase();

      final alreadyExists =
          message.contains('email_exists') ||
              message.contains('email exists') ||
              message.contains('already exists');

      if (!alreadyExists) {
        rethrow;
      }

      // -----------------------------------------------------
      // ACCOUNT ALREADY EXISTS
      //
      // Recover the account created during the previous
      // registration attempt.
      // -----------------------------------------------------

      final existingLogin =
      await _windowsAuth.login(
        username: cleanUsername,
        password: cleanPassword,
      );

      if (existingLogin == null) {
        throw Exception(
          'This Owner account already exists, but login '
              'failed. Please check the username and password.',
        );
      }

      final existingUid =
      existingLogin.uid.trim();

      if (existingUid.isEmpty) {
        throw Exception(
          'Existing Firebase account did not return a UID.',
        );
      }

      ownerUid = existingUid;
    }

    // -------------------------------------------------------
    // NEW UNIQUE SHOP ID
    // -------------------------------------------------------

    final shopId =
        'shop_$ownerUid';

    final now =
    DateTime.now().toIso8601String();

    // -------------------------------------------------------
    // OWNER USER DOCUMENT
    // users/{ownerUid}
    // -------------------------------------------------------

    final userData =
    <String, dynamic>{
      'uid': ownerUid,
      'firebaseUid': ownerUid,
      'shopId': shopId,
      'name': cleanName,
      'username': cleanUsername,
      'phoneNumber': cleanPhone,
      'role': 'Owner',
      'isActive': true,
      'createdAt': now,
      'updatedAt': now,
    };

    // -------------------------------------------------------
    // SHOP DOCUMENT
    // shops/{shopId}
    // -------------------------------------------------------

    final shopData =
    <String, dynamic>{
      'shopId': shopId,
      'ownerUid': ownerUid,
      'ownerName': cleanName,
      'shopName': cleanShopName,
      'phoneNumber': cleanPhone,
      'createdAt': now,
      'updatedAt': now,
      'isActive': true,
    };

    // -------------------------------------------------------
    // WINDOWS
    // -------------------------------------------------------

    if (!kIsWeb && Platform.isWindows) {
      // -----------------------------------------------------
      // At this point _windowsAuth.login() has established
      // the NEW OWNER session.
      // -----------------------------------------------------

      final token =
          _windowsAuth.idToken;

      if (token == null ||
          token.isEmpty) {
        throw Exception(
          'Firebase Owner session was created, '
              'but no access token is available.',
        );
      }

      // -----------------------------------------------------
      // CREATE / UPDATE OWNER USER DOCUMENT
      // -----------------------------------------------------

      await _windowsFirestore.setDocument(
        path: 'users/$ownerUid',
        fields: _toFirestoreFields(
          userData,
        ),
      );

      // -----------------------------------------------------
      // CREATE / UPDATE SHOP DOCUMENT
      // -----------------------------------------------------

      await _windowsFirestore.setDocument(
        path: 'shops/$shopId',
        fields: _toFirestoreFields(
          shopData,
        ),
      );
    } else {
      // -----------------------------------------------------
      // ANDROID / NATIVE FIREBASE
      // -----------------------------------------------------

      throw UnsupportedError(
        'Native Owner registration will be connected '
            'through FirebaseAuth in the Android registration flow.',
      );
    }

    // -------------------------------------------------------
    // SET CURRENT SHOP CONTEXT
    // -------------------------------------------------------

    ShopContextService.instance.setShop(
      shopId,
    );

    // -------------------------------------------------------
    // RETURN OWNER ACCOUNT RESULT
    // -------------------------------------------------------

    return StaffAccountResult(
      uid: ownerUid,
      username: cleanUsername,
      role: 'Owner',
      phoneNumber: cleanPhone,
      shopId: shopId,
    );
  }

  // =========================================================
  // FIRESTORE REST ENCODER
  // =========================================================

  Map<String, dynamic> _toFirestoreFields(
      Map<String, dynamic> data,
      ) {
    final fields =
    <String, dynamic>{};

    for (final entry in data.entries) {
      fields[entry.key] =
          _toFirestoreValue(
            entry.value,
          );
    }

    return fields;
  }

  // =========================================================
  // FIRESTORE VALUE ENCODER
  // =========================================================

  Map<String, dynamic> _toFirestoreValue(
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
        'integerValue': value.toString(),
      };
    }

    if (value is double) {
      return {
        'doubleValue': value,
      };
    }

    if (value is num) {
      return {
        'doubleValue': value.toDouble(),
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

    if (value is Map<String, dynamic>) {
      return {
        'mapValue': {
          'fields':
          _toFirestoreFields(value),
        },
      };
    }

    return {
      'stringValue': value.toString(),
    };
  }

  // =========================================================
  // CHECK CURRENT USER OWNER
  // =========================================================

  Future<bool> isCurrentUserOwner() async {
    final data =
    await _cloudUser.loadCurrentUserData();

    return data?['role']
        ?.toString()
        .trim() ==
        'Owner';
  }

  // =========================================================
  // REQUIRE CURRENT SHOP ID
  // =========================================================

  String requireCurrentShopId() {
    return ShopContextService
        .instance
        .requireShopId();
  }
}