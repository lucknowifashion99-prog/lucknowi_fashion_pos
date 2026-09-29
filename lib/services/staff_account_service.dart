import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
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

  final FirebaseAuth _firebaseAuth =
      FirebaseAuth.instance;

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
    final cleanUsername =
    username.trim().toLowerCase();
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
    // -------------------------------------------------------

    String staffUid;

    if (!kIsWeb && Platform.isWindows) {
      // =====================================================
      // WINDOWS
      // =====================================================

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
        final message =
        e.toString().toLowerCase();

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
    } else {
      // =====================================================
      // ANDROID / NATIVE FIREBASE
      // =====================================================

      try {
        final credential =
        await _firebaseAuth
            .createUserWithEmailAndPassword(
          email:
          '${cleanUsername}@lucknowifashion.app',
          password: cleanPassword,
        );

        final uid =
        credential.user?.uid.trim();

        if (uid == null || uid.isEmpty) {
          throw Exception(
            'Firebase did not return a staff UID.',
          );
        }

        staffUid = uid;

        // Owner session remains the current Firebase
        // session on Android only if this operation is
        // performed from an authenticated Owner flow.
        //
        // Staff account creation through native Firebase
        // switches FirebaseAuth.currentUser to the newly
        // created staff. The application should restore
        // Owner session after creating the staff account.
        //
        // This is handled by the caller/session layer.
      } on FirebaseAuthException catch (e) {
        if (e.code == 'email-already-in-use') {
          throw Exception(
            'This Staff ID already exists. '
                'Please use another username.',
          );
        }

        if (e.code == 'weak-password') {
          throw Exception(
            'Staff password must be at least 6 characters.',
          );
        }

        rethrow;
      }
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

    if (!kIsWeb && Platform.isWindows) {
      // -----------------------------------------------------
      // WINDOWS FIRESTORE REST
      // -----------------------------------------------------

      await _windowsFirestore.setDocument(
        path: 'users/$staffUid',
        fields: _toFirestoreFields(
          cloudData,
        ),
      );
    } else {
      // -----------------------------------------------------
      // ANDROID FIRESTORE
      // -----------------------------------------------------

      await _firestore
          .collection('users')
          .doc(staffUid)
          .set(
        cloudData,
        SetOptions(merge: true),
      );
    }

    // -------------------------------------------------------
    // RETURN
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

    // =======================================================
    // WINDOWS OWNER REGISTRATION
    // =======================================================

    if (!kIsWeb && Platform.isWindows) {
      return await _createOwnerAccountWindows(
        name: cleanName,
        shopName: cleanShopName,
        username: cleanUsername,
        password: cleanPassword,
        phoneNumber: cleanPhone,
      );
    }

    // =======================================================
    // ANDROID / NATIVE OWNER REGISTRATION
    // =======================================================

    return await _createOwnerAccountNative(
      name: cleanName,
      shopName: cleanShopName,
      username: cleanUsername,
      password: cleanPassword,
      phoneNumber: cleanPhone,
    );
  }

  // =========================================================
  // WINDOWS OWNER ACCOUNT
  // =========================================================

  Future<StaffAccountResult> _createOwnerAccountWindows({
    required String name,
    required String shopName,
    required String username,
    required String password,
    required String phoneNumber,
  }) async {
    String ownerUid;

    // -------------------------------------------------------
    // CREATE OR RECOVER FIREBASE ACCOUNT
    // -------------------------------------------------------

    try {
      final firebaseResult =
      await _windowsAuth.createAccount(
        username: username,
        password: password,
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

      // -----------------------------------------------------
      // IMPORTANT:
      // createAccount() deliberately does not replace the
      // current session.
      //
      // Login as new Owner so Firestore REST has the new
      // Owner access token.
      // -----------------------------------------------------

      final ownerLogin =
      await _windowsAuth.login(
        username: username,
        password: password,
      );

      if (ownerLogin == null) {
        throw Exception(
          'Firebase account was created, but Owner login '
              'could not be established.',
        );
      }
    } catch (e) {
      final message =
      e.toString().toLowerCase();

      final alreadyExists =
          message.contains('email_exists') ||
              message.contains('email exists') ||
              message.contains('already exists');

      if (!alreadyExists) {
        rethrow;
      }

      // -----------------------------------------------------
      // PREVIOUSLY CREATED ACCOUNT
      // -----------------------------------------------------

      final existingLogin =
      await _windowsAuth.login(
        username: username,
        password: password,
      );

      if (existingLogin == null) {
        throw Exception(
          'This Owner account already exists, but login '
              'failed. Please check the username and password.',
        );
      }

      ownerUid =
          existingLogin.uid.trim();

      if (ownerUid.isEmpty) {
        throw Exception(
          'Existing Firebase account did not return a UID.',
        );
      }
    }

    // -------------------------------------------------------
    // SHOP ID
    // -------------------------------------------------------

    final shopId =
        'shop_$ownerUid';

    final now =
    DateTime.now().toIso8601String();

    // -------------------------------------------------------
    // USER DOCUMENT
    // -------------------------------------------------------

    final userData =
    <String, dynamic>{
      'uid': ownerUid,
      'firebaseUid': ownerUid,
      'shopId': shopId,
      'name': name,
      'username': username,
      'phoneNumber': phoneNumber,
      'role': 'Owner',
      'isActive': true,
      'createdAt': now,
      'updatedAt': now,
    };

    // -------------------------------------------------------
    // SHOP DOCUMENT
    // -------------------------------------------------------

    final shopData =
    <String, dynamic>{
      'shopId': shopId,
      'ownerUid': ownerUid,
      'ownerName': name,
      'shopName': shopName,
      'phoneNumber': phoneNumber,
      'createdAt': now,
      'updatedAt': now,
      'isActive': true,
    };

    // -------------------------------------------------------
    // VERIFY NEW OWNER SESSION
    // -------------------------------------------------------

    final token =
        _windowsAuth.idToken;

    if (token == null || token.isEmpty) {
      throw Exception(
        'Firebase Owner session was created, '
            'but no access token is available.',
      );
    }

    // -------------------------------------------------------
    // USERS/{UID}
    // -------------------------------------------------------

    await _windowsFirestore.setDocument(
      path: 'users/$ownerUid',
      fields: _toFirestoreFields(
        userData,
      ),
    );

    // -------------------------------------------------------
    // SHOPS/{SHOP_ID}
    // -------------------------------------------------------

    await _windowsFirestore.setDocument(
      path: 'shops/$shopId',
      fields: _toFirestoreFields(
        shopData,
      ),
    );

    // -------------------------------------------------------
    // SET SHOP CONTEXT
    // -------------------------------------------------------

    ShopContextService.instance.setShop(
      shopId,
    );

    return StaffAccountResult(
      uid: ownerUid,
      username: username,
      role: 'Owner',
      phoneNumber: phoneNumber,
      shopId: shopId,
    );
  }

  // =========================================================
  // ANDROID / NATIVE OWNER ACCOUNT
  // =========================================================

  Future<StaffAccountResult> _createOwnerAccountNative({
    required String name,
    required String shopName,
    required String username,
    required String password,
    required String phoneNumber,
  }) async {
    final email =
        '$username@lucknowifashion.app';

    UserCredential credential;

    // -------------------------------------------------------
    // CREATE FIREBASE ACCOUNT
    // -------------------------------------------------------

    try {
      credential =
      await _firebaseAuth
          .createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        // ---------------------------------------------------
        // ACCOUNT WAS CREATED IN A PREVIOUS ATTEMPT
        // ---------------------------------------------------

        try {
          credential =
          await _firebaseAuth
              .signInWithEmailAndPassword(
            email: email,
            password: password,
          );
        } on FirebaseAuthException catch (_) {
          throw Exception(
            'This Owner account already exists, but login '
                'failed. Please check the username and password.',
          );
        }
      } else if (e.code == 'weak-password') {
        throw Exception(
          'Password must be at least 6 characters.',
        );
      } else if (e.code == 'invalid-email') {
        throw Exception(
          'Invalid username.',
        );
      } else {
        throw Exception(
          e.message ??
              'Firebase Owner account creation failed.',
        );
      }
    }

    // -------------------------------------------------------
    // UID
    // -------------------------------------------------------

    final ownerUid =
    credential.user?.uid.trim();

    if (ownerUid == null ||
        ownerUid.isEmpty) {
      throw Exception(
        'Firebase did not return Owner UID.',
      );
    }

    // -------------------------------------------------------
    // SHOP ID
    // -------------------------------------------------------

    final shopId =
        'shop_$ownerUid';

    final now =
    DateTime.now().toIso8601String();

    // -------------------------------------------------------
    // OWNER USER DOCUMENT
    // -------------------------------------------------------

    final userData =
    <String, dynamic>{
      'uid': ownerUid,
      'firebaseUid': ownerUid,
      'shopId': shopId,
      'name': name,
      'username': username,
      'phoneNumber': phoneNumber,
      'role': 'Owner',
      'isActive': true,
      'createdAt': now,
      'updatedAt': now,
    };

    // -------------------------------------------------------
    // SHOP DOCUMENT
    // -------------------------------------------------------

    final shopData =
    <String, dynamic>{
      'shopId': shopId,
      'ownerUid': ownerUid,
      'ownerName': name,
      'shopName': shopName,
      'phoneNumber': phoneNumber,
      'createdAt': now,
      'updatedAt': now,
      'isActive': true,
    };

    // -------------------------------------------------------
    // FIRESTORE USER
    // -------------------------------------------------------

    await _firestore
        .collection('users')
        .doc(ownerUid)
        .set(
      userData,
      SetOptions(merge: true),
    );

    // -------------------------------------------------------
    // FIRESTORE SHOP
    // -------------------------------------------------------

    await _firestore
        .collection('shops')
        .doc(shopId)
        .set(
      shopData,
      SetOptions(merge: true),
    );

    // -------------------------------------------------------
    // SET SHOP CONTEXT
    // -------------------------------------------------------

    ShopContextService.instance.setShop(
      shopId,
    );

    // -------------------------------------------------------
    // SAVE CLOUD SESSION
    // -------------------------------------------------------

    try {
      await _cloudUser.saveCurrentUserSession(
        userData,
      );
    } catch (e) {
      debugPrint(
        'Owner cloud session save warning: $e',
      );
    }

    return StaffAccountResult(
      uid: ownerUid,
      username: username,
      role: 'Owner',
      phoneNumber: phoneNumber,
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