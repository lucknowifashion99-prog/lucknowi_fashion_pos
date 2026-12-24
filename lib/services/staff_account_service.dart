import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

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
  // CLOUD FUNCTION URLS
  // =========================================================

  static const String _createOwnerUrl =
      'https://asia-south1-lucknowi-fashion-pos.cloudfunctions.net/'
      'createOwnerAccount';

  static const String _updateStaffUrl =
      'https://asia-south1-lucknowi-fashion-pos.cloudfunctions.net/'
      'updateStaffAccount';

  // =========================================================
  // CREATE STAFF ACCOUNT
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

    final cleanPassword =
    password.trim();

    final cleanRole =
    role.trim();

    final cleanPhone =
    phoneNumber?.trim();

    // =======================================================
    // VALIDATION
    // =======================================================

    if (cleanName.isEmpty) {
      throw ArgumentError(
        'Staff name cannot be empty.',
      );
    }

    if (cleanUsername.isEmpty ||
        !RegExp(
          r'^[a-zA-Z0-9._-]{3,30}$',
        ).hasMatch(cleanUsername)) {
      throw ArgumentError(
        'Invalid Staff username.',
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

    if (cleanRole.toLowerCase() == 'owner') {
      throw ArgumentError(
        'Owner account cannot be created from Staff Management.',
      );
    }

    // =======================================================
    // VERIFY CURRENT OWNER
    // =======================================================

    final currentUser =
    await _cloudUser.loadCurrentUserData();

    if (currentUser == null) {
      throw Exception(
        'Current owner session could not be verified. Please login again.',
      );
    }

    final currentRole =
        currentUser['role']
            ?.toString()
            .trim()
            .toLowerCase() ??
            '';

    if (currentRole != 'owner') {
      throw Exception(
        'Only the Owner can create staff accounts.',
      );
    }

    final shopId =
        currentUser['shopId']
            ?.toString()
            .trim() ??
            '';

    if (shopId.isEmpty) {
      throw Exception(
        'Owner shop ID is missing. Please login again.',
      );
    }

    ShopContextService.instance.setShop(
      shopId,
    );

    // =======================================================
    // WINDOWS
    // =======================================================

    if (!kIsWeb && Platform.isWindows) {
      final refreshed =
      await _windowsAuth.restoreSession();

      if (refreshed == null) {
        throw Exception(
          'Firebase session expired. Please login again.',
        );
      }

      String staffUid;

      try {
        final result =
        await _windowsAuth.createAccount(
          username: cleanUsername,
          password: cleanPassword,
        );

        staffUid =
            result?.uid?.trim() ?? '';

        if (staffUid.isEmpty) {
          throw Exception(
            'Firebase did not return a staff UID.',
          );
        }
      } catch (e) {
        final message =
        e.toString().toLowerCase();

        if (message.contains('email_exists') ||
            message.contains('email exists') ||
            message.contains('already exists')) {
          throw Exception(
            'This Staff ID already exists. Please use another username.',
          );
        }

        rethrow;
      }

      final now =
      DateTime.now().toIso8601String();

      final cloudData =
      <String, dynamic>{
        'uid': staffUid,
        'firebaseUid': staffUid,
        'shopId': shopId,
        'name': cleanName,
        'username': cleanUsername,
        'phoneNumber': cleanPhone ?? '',
        'role': cleanRole,
        'isActive': true,
        'createdAt': now,
        'updatedAt': now,
      };

      await _windowsFirestore.setDocument(
        path: 'users/$staffUid',
        fields: _toFirestoreFields(
          cloudData,
        ),
      );

      return StaffAccountResult(
        uid: staffUid,
        username: cleanUsername,
        role: cleanRole,
        phoneNumber: cleanPhone,
        shopId: shopId,
      );
    }

    // =======================================================
    // ANDROID / IOS / WEB
    //
    // USE SECONDARY FIREBASE APP
    //
    // Owner session remains untouched.
    // =======================================================

    FirebaseApp? secondaryApp;

    try {
      const secondaryAppName =
          'LucknowiFashionStaffCreator';

      try {
        secondaryApp =
            Firebase.app(
              secondaryAppName,
            );
      } catch (_) {
        secondaryApp =
        await Firebase.initializeApp(
          name: secondaryAppName,
          options:
          Firebase.app().options,
        );
      }

      final secondaryAuth =
      FirebaseAuth.instanceFor(
        app: secondaryApp,
      );

      UserCredential credential;

      try {
        credential =
        await secondaryAuth
            .createUserWithEmailAndPassword(
          email:
          '$cleanUsername@lucknowifashion.app',
          password:
          cleanPassword,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code ==
            'email-already-in-use' ||
            e.code ==
                'account-exists-with-different-credential') {
          throw Exception(
            'This Staff ID already exists. Please use another username.',
          );
        }

        if (e.code ==
            'weak-password') {
          throw Exception(
            'Staff password must be at least 6 characters.',
          );
        }

        rethrow;
      }

      final staffUid =
          credential.user?.uid.trim() ??
              '';

      if (staffUid.isEmpty) {
        throw Exception(
          'Firebase did not return a staff UID.',
        );
      }

      // =====================================================
      // CREATE FIRESTORE USER DOCUMENT
      // =====================================================

      final now =
      DateTime.now().toIso8601String();

      final cloudData =
      <String, dynamic>{
        'uid': staffUid,
        'firebaseUid': staffUid,
        'shopId': shopId,
        'name': cleanName,
        'username': cleanUsername,
        'phoneNumber': cleanPhone ?? '',
        'role': cleanRole,
        'isActive': true,
        'createdAt': now,
        'updatedAt': now,
      };

      await _firestore
          .collection('users')
          .doc(staffUid)
          .set(
        cloudData,
        SetOptions(
          merge: true,
        ),
      );

      // =====================================================
      // SIGN OUT SECONDARY AUTH ONLY
      // =====================================================

      await secondaryAuth.signOut();

      return StaffAccountResult(
        uid: staffUid,
        username: cleanUsername,
        role: cleanRole,
        phoneNumber: cleanPhone,
        shopId: shopId,
      );
    } catch (e) {
      try {
        if (secondaryApp != null) {
          await FirebaseAuth.instanceFor(
            app: secondaryApp,
          ).signOut();
        }
      } catch (_) {}

      rethrow;
    }
  }

  // =========================================================
  // UPDATE STAFF ACCOUNT
  //
  // Updates:
  // 1. Firebase Authentication email
  // 2. Firestore Staff username/details
  //
  // Password remains unchanged.
  //
  // Owner Firebase session remains unchanged.
  // =========================================================

  Future<StaffAccountResult> updateStaffAccount({
    required String staffUid,
    required String name,
    required String username,
    required String role,
    String? phoneNumber,
    bool? isActive,
  }) async {
    final cleanStaffUid =
    staffUid.trim();

    final cleanName =
    name.trim();

    final cleanUsername =
    username.trim().toLowerCase();

    final cleanRole =
    role.trim();

    final cleanPhone =
        phoneNumber?.trim() ?? '';

    // =======================================================
    // VALIDATION
    // =======================================================

    if (cleanStaffUid.isEmpty) {
      throw ArgumentError(
        'Staff Firebase UID cannot be empty.',
      );
    }

    if (cleanName.isEmpty) {
      throw ArgumentError(
        'Staff name cannot be empty.',
      );
    }

    if (!RegExp(
      r'^[a-z0-9._-]{3,30}$',
    ).hasMatch(cleanUsername)) {
      throw ArgumentError(
        'Staff ID must be 3-30 characters and can contain only lowercase letters, numbers, dot, underscore and hyphen.',
      );
    }

    if (cleanRole.isEmpty) {
      throw ArgumentError(
        'Staff role cannot be empty.',
      );
    }

    if (cleanRole.toLowerCase() == 'owner') {
      throw ArgumentError(
        'Staff cannot have Owner role.',
      );
    }

    // =======================================================
    // VERIFY CURRENT OWNER
    // =======================================================

    final currentUser =
    await _cloudUser.loadCurrentUserData();

    if (currentUser == null) {
      throw Exception(
        'Current owner session could not be verified. Please login again.',
      );
    }

    final currentRole =
        currentUser['role']
            ?.toString()
            .trim()
            .toLowerCase() ??
            '';

    if (currentRole != 'owner') {
      throw Exception(
        'Only the Owner can update staff accounts.',
      );
    }

    final shopId =
        currentUser['shopId']
            ?.toString()
            .trim() ??
            '';

    if (shopId.isEmpty) {
      throw Exception(
        'Owner shop ID is missing. Please login again.',
      );
    }

    ShopContextService.instance.setShop(
      shopId,
    );

    // =======================================================
    // GET OWNER FIREBASE ID TOKEN
    // =======================================================

    String? idToken;

    // =======================================================
    // WINDOWS
    // =======================================================

    if (!kIsWeb && Platform.isWindows) {
      idToken =
          _windowsAuth.idToken;

      // If token is not available, restore Owner session.
      if (idToken == null ||
          idToken.trim().isEmpty) {
        final restored =
        await _windowsAuth.restoreSession();

        if (restored == null) {
          throw Exception(
            'Firebase session expired. Please login again.',
          );
        }

        idToken =
            _windowsAuth.idToken;
      }
    }

    // =======================================================
    // ANDROID / IOS / WEB
    // =======================================================

    else {
      final owner =
          _firebaseAuth.currentUser;

      if (owner == null) {
        throw Exception(
          'Owner Firebase session not found. Please login again.',
        );
      }

      idToken =
      await owner.getIdToken(true);
    }

    if (idToken == null ||
        idToken.trim().isEmpty) {
      throw Exception(
        'Unable to get Owner Firebase authentication token.',
      );
    }

    // =======================================================
    // CALL CLOUD FUNCTION
    // =======================================================

    final response =
    await http
        .post(
      Uri.parse(
        _updateStaffUrl,
      ),
      headers: {
        'Content-Type':
        'application/json',
        'Accept':
        'application/json',
        'Authorization':
        'Bearer ${idToken.trim()}',
      },
      body: jsonEncode({
        'staffUid':
        cleanStaffUid,
        'username':
        cleanUsername,
        'name':
        cleanName,
        'phoneNumber':
        cleanPhone,
        'role':
        cleanRole,
        if (isActive != null)
          'isActive':
          isActive,
      }),
    )
        .timeout(
      const Duration(
        seconds: 30,
      ),
    );

    debugPrint(
      'updateStaffAccount status: '
          '${response.statusCode}',
    );

    debugPrint(
      'updateStaffAccount response: '
          '${response.body}',
    );

    // =======================================================
    // DECODE RESPONSE
    // =======================================================

    Map<String, dynamic> data =
    <String, dynamic>{};

    try {
      final decoded =
      jsonDecode(
        response.body,
      );

      if (decoded is Map) {
        data =
        Map<String, dynamic>.from(
          decoded,
        );
      }
    } catch (_) {
      // Invalid JSON will be handled below.
    }

    // =======================================================
    // ERROR HANDLING
    // =======================================================

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        data['success'] != true) {
      throw Exception(
        data['message']
            ?.toString() ??
            'Unable to update Staff account.',
      );
    }

    // =======================================================
    // READ RETURNED STAFF DATA
    // =======================================================

    Map<String, dynamic> staffData =
    <String, dynamic>{};

    final returnedStaff =
    data['staff'];

    if (returnedStaff is Map) {
      staffData =
      Map<String, dynamic>.from(
        returnedStaff,
      );
    } else {
      // Support response where Staff
      // fields are returned directly.
      staffData = data;
    }

    final returnedUid =
    staffData['uid']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? staffData['uid']
        .toString()
        .trim()
        : cleanStaffUid;

    final returnedUsername =
    staffData['username']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? staffData['username']
        .toString()
        .trim()
        .toLowerCase()
        : cleanUsername;

    final returnedRole =
    staffData['role']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? staffData['role']
        .toString()
        .trim()
        : cleanRole;

    final returnedPhone =
        staffData['phoneNumber']
            ?.toString()
            .trim() ??
            cleanPhone;

    final returnedShopId =
    staffData['shopId']
        ?.toString()
        .trim()
        .isNotEmpty ==
        true
        ? staffData['shopId']
        .toString()
        .trim()
        : shopId;

    // =======================================================
    // SUCCESS
    // =======================================================

    return StaffAccountResult(
      uid: returnedUid,
      username: returnedUsername,
      role: returnedRole,
      phoneNumber: returnedPhone,
      shopId: returnedShopId,
    );
  }

  // =========================================================
  // CREATE OWNER ACCOUNT
  // =========================================================

  Future<StaffAccountResult> createOwnerAccount({
    required String name,
    required String shopName,
    required String username,
    required String password,
    required String phoneNumber,
    required String registrationAccessToken,
  }) async {
    final cleanName =
    name.trim();

    final cleanShopName =
    shopName.trim();

    final cleanUsername =
    username.trim().toLowerCase();

    final cleanPassword =
        password;

    final cleanPhone =
    phoneNumber.trim();

    final token =
    registrationAccessToken.trim();

    // =======================================================
    // VALIDATION
    // =======================================================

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

    if (!RegExp(
      r'^[a-zA-Z0-9._-]{3,30}$',
    ).hasMatch(cleanUsername)) {
      throw ArgumentError(
        'Invalid username.',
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

    if (token.isEmpty) {
      throw ArgumentError(
        'Registration OTP verification is missing. Please verify OTP again.',
      );
    }

    // =======================================================
    // CREATE OWNER VIA CLOUD FUNCTION
    // =======================================================

    final response =
    await http
        .post(
      Uri.parse(
        _createOwnerUrl,
      ),
      headers: const {
        'Content-Type':
        'application/json',
        'Accept':
        'application/json',
      },
      body: jsonEncode({
        'accessToken':
        token,
        'name':
        cleanName,
        'shopName':
        cleanShopName,
        'username':
        cleanUsername,
        'password':
        cleanPassword,
      }),
    )
        .timeout(
      const Duration(
        seconds: 30,
      ),
    );

    debugPrint(
      'createOwnerAccount status: '
          '${response.statusCode}',
    );

    debugPrint(
      'createOwnerAccount response: '
          '${response.body}',
    );

    Map<String, dynamic>? data;

    try {
      final decoded =
      jsonDecode(
        response.body,
      );

      if (decoded
      is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}

    if (response.statusCode == 409) {
      throw Exception(
        data?['message']?.toString() ??
            'This account is already registered.',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        data?['message']?.toString() ??
            'Owner account creation failed.',
      );
    }

    final success =
        data?['success'] == true;

    if (!success) {
      throw Exception(
        data?['message']?.toString() ??
            'Owner account creation failed.',
      );
    }

    final uid =
        data?['uid']
            ?.toString()
            .trim() ??
            '';

    final returnedUsername =
        data?['username']
            ?.toString()
            .trim() ??
            cleanUsername;

    final returnedPhone =
        data?['phoneNumber']
            ?.toString()
            .trim() ??
            cleanPhone;

    final shopId =
        data?['shopId']
            ?.toString()
            .trim() ??
            '';

    final customToken =
        data?['customToken']
            ?.toString()
            .trim() ??
            '';

    if (uid.isEmpty) {
      throw Exception(
        'Firebase UID was not returned.',
      );
    }

    if (shopId.isEmpty) {
      throw Exception(
        'Shop ID was not returned.',
      );
    }

    // =======================================================
    // ANDROID / IOS
    // =======================================================

    if (!kIsWeb &&
        !Platform.isWindows) {
      if (customToken.isEmpty) {
        throw Exception(
          'Firebase custom token was not returned.',
        );
      }

      final credential =
      await _firebaseAuth
          .signInWithCustomToken(
        customToken,
      );

      final signedUser =
          credential.user;

      if (signedUser == null) {
        throw Exception(
          'Firebase Owner session could not be created.',
        );
      }

      final userData =
      <String, dynamic>{
        'uid': uid,
        'firebaseUid': uid,
        'shopId': shopId,
        'name': cleanName,
        'username':
        returnedUsername,
        'phoneNumber':
        returnedPhone,
        'role': 'Owner',
        'isActive': true,
      };

      ShopContextService.instance
          .setShop(
        shopId,
      );

      try {
        await _cloudUser
            .saveCurrentUserSession(
          userData,
        );
      } catch (e) {
        debugPrint(
          'Owner session save warning: $e',
        );
      }
    }

    // =======================================================
    // WINDOWS
    // =======================================================

    if (!kIsWeb &&
        Platform.isWindows) {
      final login =
      await _windowsAuth.login(
        username:
        cleanUsername,
        password:
        cleanPassword,
      );

      if (login == null) {
        throw Exception(
          'Owner account was created, but Windows login could not be established.',
        );
      }

      ShopContextService.instance
          .setShop(
        shopId,
      );
    }

    return StaffAccountResult(
      uid: uid,
      username: returnedUsername,
      role: 'Owner',
      phoneNumber: returnedPhone,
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

    for (final entry
    in data.entries) {
      fields[entry.key] =
          _toFirestoreValue(
            entry.value,
          );
    }

    return fields;
  }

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
        'integerValue':
        value.toString(),
      };
    }

    if (value is double) {
      return {
        'doubleValue':
        value,
      };
    }

    if (value is num) {
      return {
        'doubleValue':
        value.toDouble(),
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

    if (value
    is Map<String, dynamic>) {
      return {
        'mapValue': {
          'fields':
          _toFirestoreFields(
            value,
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
  // OWNER CHECK
  // =========================================================

  Future<bool> isCurrentUserOwner() async {
    final data =
    await _cloudUser
        .loadCurrentUserData();

    return data?['role']
        ?.toString()
        .trim()
        .toLowerCase() ==
        'owner';
  }

  // =========================================================
  // CURRENT SHOP
  // =========================================================

  String requireCurrentShopId() {
    return ShopContextService
        .instance
        .requireShopId();
  }
}