import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/staff.dart';
import '../models/staff_permission.dart';
import '../repositories/staff_repository.dart';
import '../repositories/staff_permission_repository.dart';
import '../services/cloud_to_local_sync_service.dart';
import '../services/cloud_user_service.dart';
import '../services/product_cloud_sync_service.dart';
import '../services/shop_context_service.dart';
import '../services/windows_firebase_auth_service.dart';
import '../services/windows_firestore_rest_service.dart';
import '../services/staff_account_service.dart';
import '../services/cloud_staff_permission_service.dart';

class StaffProvider extends ChangeNotifier {
  final StaffRepository _repository = StaffRepository();

  final StaffPermissionRepository _permissionRepository =
      StaffPermissionRepository();

  final CloudStaffPermissionService _cloudPermissionService =
      CloudStaffPermissionService.instance;

  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;

  List<Staff> _staff = [];

  Staff? _loggedInStaff;

  bool _loading = false;

  Map<String, dynamic>? _windowsCloudUserData;

  Map<String, bool> _permissions = {};
  bool _permissionsLoading = false;
  bool _addingStaff = false;

  // =========================================================
  // GETTERS
  // =========================================================

  List<Staff> get staff => List.unmodifiable(_staff);

  Staff? get loggedInStaff => _loggedInStaff;

  bool get loading => _loading;

  bool get isLoggedIn => _loggedInStaff != null;

  bool get isAdmin =>
      _loggedInStaff?.role == 'Admin' ||
          _loggedInStaff?.role == 'Owner';

  bool get isStaff => _loggedInStaff?.role == 'Staff';

  User? get firebaseUser => _firebaseAuth.currentUser;

  String? get currentShopId =>
      ShopContextService.instance.shopId;

  Map<String, bool> get permissions =>
      Map.unmodifiable(_permissions);

  bool get permissionsLoading => _permissionsLoading;

  bool get addingStaff => _addingStaff;

  // =========================================================
  // LOAD STAFF
  // =========================================================

  Future<void> loadStaff() async {
    _loading = true;
    notifyListeners();

    try {
      if (!ShopContextService.instance.hasShop) {
        _staff = [];
        return;
      }

      _staff = await _repository.getAll();
    } catch (e) {
      debugPrint('Load staff error: $e');
      _staff = [];
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // =========================================================
  // GET STAFF BY USERNAME
  // =========================================================

  Future<Staff?> getStaffByUsername(
      String username,
      ) async {
    final cleanUsername = username.trim();

    if (cleanUsername.isEmpty) {
      return null;
    }

    if (!ShopContextService.instance.hasShop) {
      return null;
    }

    return await _repository.getByUsername(cleanUsername);
  }

  // =========================================================
  // GET STAFF BY PHONE
  // =========================================================

  Future<Staff?> getStaffByPhone(
      String phoneNumber,
      ) async {
    final cleanPhone = phoneNumber.trim();

    if (cleanPhone.isEmpty) {
      return null;
    }

    if (!ShopContextService.instance.hasShop) {
      return null;
    }

    return await _repository.getByPhoneNumber(cleanPhone);
  }

  // =========================================================
  // GET STAFF BY FIREBASE UID
  // =========================================================

  Future<Staff?> getStaffByFirebaseUid(
      String firebaseUid,
      ) async {
    final cleanUid = firebaseUid.trim();

    if (cleanUid.isEmpty) {
      return null;
    }

    if (!ShopContextService.instance.hasShop) {
      return null;
    }

    return await _repository.getByFirebaseUid(cleanUid);
  }

  // =========================================================
  // FIREBASE EMAIL
  // =========================================================

  String _firebaseEmail(String username) {
    return '${username.trim()}@lucknowifashion.app'
        .toLowerCase();
  }

  // =========================================================
  // SET SHOP CONTEXT
  // =========================================================

  bool _setShopContextFromData(
      Map<String, dynamic>? data,
      ) {
    final shopId = data?['shopId']?.toString().trim();

    if (shopId == null || shopId.isEmpty) {
      debugPrint(
        'Shop ID missing from cloud user data.',
      );

      return false;
    }

    ShopContextService.instance.setShop(shopId);

    debugPrint(
      '======================================',
    );
    debugPrint('CURRENT SHOP CONTEXT SET');
    debugPrint('Shop ID: $shopId');
    debugPrint(
      '======================================',
    );

    return true;
  }

  // =========================================================
  // SAVE CLOUD SESSION
  // =========================================================

  Future<Map<String, dynamic>?> _saveCloudSession() async {
    try {
      final cloudUserData =
      await CloudUserService.instance
          .loadCurrentUserData();

      if (cloudUserData != null) {
        final shopReady =
        _setShopContextFromData(cloudUserData);

        if (!shopReady) {
          debugPrint(
            'Cloud session loaded but Shop ID could not be set.',
          );
        }

        await CloudUserService.instance
            .saveCurrentUserSession(
          cloudUserData,
        );
      }

      return cloudUserData;
    } catch (e) {
      debugPrint(
        'Cloud session save error: $e',
      );

      return null;
    }
  }

  // =========================================================
  // WINDOWS FIRESTORE USER READ
  // =========================================================

  Future<Map<String, dynamic>?> _loadWindowsCloudUser() async {
    try {
      // Refresh the Windows Firebase access token before any Firestore REST call.
      // This prevents an expired-token failure after the app has been open for a while.
      if (!kIsWeb && Platform.isWindows) {
        final refreshed =
            await WindowsFirebaseAuthService.instance.restoreSession();

        if (refreshed == null) {
          debugPrint(
            'Windows Firebase session could not be refreshed.',
          );
          return null;
        }
      }

      final firestore =
          WindowsFirestoreRestService.instance;

      final uid = firestore.currentUid;

      if (uid == null || uid.isEmpty) {
        debugPrint(
          'Windows Firestore: Firebase UID missing.',
        );

        return null;
      }

      final document =
      await firestore.getCurrentUserDocument();

      final fields =
          document['fields'] as Map<String, dynamic>? ?? {};

      final data = _decodeFirestoreFields(fields);

      _windowsCloudUserData = data;

      debugPrint(
        '======================================',
      );
      debugPrint(
        'WINDOWS FIRESTORE USER READ SUCCESS',
      );
      debugPrint('Firebase UID: $uid');
      debugPrint('Shop ID: ${data['shopId']}');
      debugPrint('Role: ${data['role']}');
      debugPrint('Active: ${data['isActive']}');
      debugPrint(
        '======================================',
      );

      return data;
    } catch (e) {
      debugPrint(
        'Windows Firestore user read error: $e',
      );

      return null;
    }
  }

  // =========================================================
  // FIRESTORE FIELD DECODER
  // =========================================================

  Map<String, dynamic> _decodeFirestoreFields(
      Map<String, dynamic> fields,
      ) {
    final result = <String, dynamic>{};

    for (final entry in fields.entries) {
      result[entry.key] =
          _decodeFirestoreValue(entry.value);
    }

    return result;
  }

  dynamic _decodeFirestoreValue(dynamic value) {
    if (value is! Map<String, dynamic>) {
      return value;
    }

    if (value.containsKey('stringValue')) {
      return value['stringValue'];
    }

    if (value.containsKey('integerValue')) {
      return int.tryParse(
        value['integerValue'].toString(),
      ) ??
          value['integerValue'];
    }

    if (value.containsKey('doubleValue')) {
      return double.tryParse(
        value['doubleValue'].toString(),
      ) ??
          value['doubleValue'];
    }

    if (value.containsKey('booleanValue')) {
      return value['booleanValue'];
    }

    if (value.containsKey('timestampValue')) {
      return value['timestampValue'];
    }

    if (value.containsKey('referenceValue')) {
      return value['referenceValue'];
    }

    if (value.containsKey('nullValue')) {
      return null;
    }

    if (value.containsKey('arrayValue')) {
      final arrayData =
      value['arrayValue']
      as Map<String, dynamic>?;

      final values =
          arrayData?['values'] as List<dynamic>? ?? [];

      return values
          .map(_decodeFirestoreValue)
          .toList();
    }

    if (value.containsKey('mapValue')) {
      final mapData =
      value['mapValue']
      as Map<String, dynamic>?;

      final mapFields =
          mapData?['fields']
          as Map<String, dynamic>? ??
              {};

      return _decodeFirestoreFields(mapFields);
    }

    return value;
  }

  // =========================================================
  // STAFF PERMISSIONS
  // =========================================================

  Future<void> loadPermissions() async {
    final staff = _loggedInStaff;

    if (staff == null || staff.id == null) {
      _permissions = {};
      notifyListeners();
      return;
    }

    if (staff.role == 'Owner') {
      _permissions = {
        for (final permission in StaffPermissionType.all)
          permission: true,
      };
      notifyListeners();
      return;
    }

    _permissionsLoading = true;
    notifyListeners();

    try {
      var permissionMap =
          await _permissionRepository.getPermissionMap(staff.id!);

      // Prefer cloud permissions when available so the same
      // staff account gets the same permissions on every device.
      final cloudPermissions =
          await _cloudPermissionService.getPermissions(
        staffId: staff.id!,
      );

      if (cloudPermissions != null) {
        permissionMap = {
          for (final permission in StaffPermissionType.all)
            permission: cloudPermissions[permission] ?? false,
        };

        await _permissionRepository.savePermissions(
          staffId: staff.id!,
          permissions: permissionMap,
        );
      }

      final storedPermissions =
          await _permissionRepository.getByStaffId(staff.id!);

      if (staff.role == 'Admin' && storedPermissions.isEmpty) {
        permissionMap = {
          for (final permission in StaffPermissionType.all)
            permission: true,
        };

        await _permissionRepository.savePermissions(
          staffId: staff.id!,
          permissions: permissionMap,
        );
      }

      _permissions = permissionMap;
    } catch (e) {
      debugPrint('Load staff permissions error: $e');
      _permissions = {};
    } finally {
      _permissionsLoading = false;
      notifyListeners();
    }
  }

  bool hasPermission(String permission) {
    final staff = _loggedInStaff;
    if (staff == null) return false;
    if (staff.role == 'Owner') return true;
    return _permissions[permission] ?? false;
  }

  Future<void> setPermission({
    required int staffId,
    required String permission,
    required bool allowed,
  }) async {
    await _permissionRepository.savePermission(
      staffId: staffId,
      permission: permission,
      allowed: allowed,
    );

    final currentPermissions =
        await _permissionRepository.getPermissionMap(staffId);

    await _cloudPermissionService.savePermissions(
      staffId: staffId,
      permissions: currentPermissions,
    );

    if (_loggedInStaff?.id == staffId) {
      _permissions[permission] = allowed;
      notifyListeners();
    }
  }

  Future<void> saveStaffPermissions({
    required int staffId,
    required Map<String, bool> permissions,
  }) async {
    await _permissionRepository.savePermissions(
      staffId: staffId,
      permissions: permissions,
    );

    await _cloudPermissionService.savePermissions(
      staffId: staffId,
      permissions: permissions,
    );

    if (_loggedInStaff?.id == staffId) {
      _permissions = Map<String, bool>.from(permissions);
      notifyListeners();
    }
  }

  Future<Map<String, bool>> getStaffPermissions(
      int staffId,
      ) async {
    try {
      return await _permissionRepository.getPermissionMap(staffId);
    } catch (e) {
      debugPrint('Get staff permissions error: $e');
      return {
        for (final permission in StaffPermissionType.all)
          permission: false,
      };
    }
  }

  // =========================================================
  // LEGACY STAFF MIGRATION
  // =========================================================

  Future<void> _runLegacyStaffMigrationOnce() async {
    try {
      final shopId =
          ShopContextService.instance.shopId;

      if (shopId == null || shopId.trim().isEmpty) {
        debugPrint(
          'LEGACY STAFF MIGRATION SKIPPED: Shop ID missing.',
        );
        return;
      }

      final prefs =
      await SharedPreferences.getInstance();

      final migrationKey =
          'legacy_staff_migration_done_$shopId';

      final alreadyDone =
          prefs.getBool(migrationKey) ?? false;

      if (alreadyDone) {
        debugPrint(
          'LEGACY STAFF MIGRATION: Already completed.',
        );
        return;
      }

      debugPrint(
        '======================================',
      );
      debugPrint(
        'STARTING LEGACY STAFF MIGRATION',
      );
      debugPrint('Shop ID: $shopId');
      debugPrint(
        '======================================',
      );

      final migrated =
      await _repository
          .migrateLegacyStaffToCurrentShop();

      debugPrint(
        'Legacy staff migrated: $migrated',
      );

      await prefs.setBool(
        migrationKey,
        true,
      );

      debugPrint(
        'LEGACY STAFF MIGRATION COMPLETE',
      );
    } catch (e) {
      debugPrint(
        'Legacy staff migration error: $e',
      );
    }
  }

  // =========================================================
  // LEGACY PRODUCT MIGRATION
  // =========================================================

  Future<void> _runLegacyProductMigrationOnce() async {
    try {
      final shopId =
          ShopContextService.instance.shopId;

      if (shopId == null || shopId.trim().isEmpty) {
        debugPrint(
          'LEGACY PRODUCT MIGRATION SKIPPED: Shop ID missing.',
        );
        return;
      }

      final prefs =
      await SharedPreferences.getInstance();

      final migrationKey =
          'legacy_product_migration_done_$shopId';

      final alreadyDone =
          prefs.getBool(migrationKey) ?? false;

      if (alreadyDone) {
        debugPrint(
          'LEGACY PRODUCT MIGRATION: Already completed.',
        );
        return;
      }

      debugPrint(
        '======================================',
      );
      debugPrint(
        'STARTING ONE-TIME LEGACY PRODUCT MIGRATION',
      );
      debugPrint('Shop ID: $shopId');
      debugPrint(
        '======================================',
      );

      final result =
      await ProductCloudSyncService.instance
          .migrateLegacyProductsToCloud();

      debugPrint(
        'LEGACY PRODUCT MIGRATION RESULT',
      );
      debugPrint('Total: ${result.total}');
      debugPrint('Success: ${result.success}');
      debugPrint('Failed: ${result.failed}');

      if (result.failed == 0) {
        await prefs.setBool(
          migrationKey,
          true,
        );
      }
    } catch (e) {
      debugPrint(
        'Legacy product migration error: $e',
      );
    }
  }

  // =========================================================
  // CLOUD → LOCAL SYNC
  // =========================================================

  Future<void> _runCloudToLocalSync() async {
    try {
      if (!ShopContextService.instance.hasShop) {
        debugPrint(
          'Cloud → Local Sync skipped: Shop ID missing.',
        );
        return;
      }

      debugPrint(
        '======================================',
      );
      debugPrint(
        'STARTING CLOUD → LOCAL SYNC',
      );
      debugPrint(
        'Shop ID: ${ShopContextService.instance.shopId}',
      );
      debugPrint(
        '======================================',
      );

      final result =
      await CloudToLocalSyncService.instance
          .syncProductsAndVariants();

      debugPrint(
        '======================================',
      );
      debugPrint(
        'CLOUD → LOCAL SYNC RESULT',
      );
      debugPrint(
        'Products: '
            '${result.productsSuccess}/'
            '${result.productsTotal}',
      );
      debugPrint(
        'Product Failed: '
            '${result.productsFailed}',
      );
      debugPrint(
        'Variants: '
            '${result.variantsSuccess}/'
            '${result.variantsTotal}',
      );
      debugPrint(
        'Variant Failed: '
            '${result.variantsFailed}',
      );

      if (result.errors.isNotEmpty) {
        debugPrint('SYNC ERRORS:');

        for (final error in result.errors) {
          debugPrint(' - $error');
        }
      }

      debugPrint(
        '======================================',
      );
    } catch (e) {
      debugPrint(
        'Cloud → Local Sync Error: $e',
      );
    }
  }

  // =========================================================
  // WINDOWS FIREBASE REST LOGIN
  // =========================================================

  Future<bool> _loginWithWindowsFirebase({
    required String username,
    required String password,
  }) async {
    try {
      final result =
      await WindowsFirebaseAuthService.instance
          .login(
        username: username,
        password: password,
      );

      if (result == null) {
        return false;
      }

      debugPrint(
        'Windows Firebase REST login success.',
      );
      debugPrint(
        'Firebase UID: ${result.uid}',
      );

      final cloudUserData =
      await _loadWindowsCloudUser();

      if (cloudUserData == null) {
        return false;
      }

      // IMPORTANT:
      // Set shop context BEFORE StaffRepository queries.
      if (!_setShopContextFromData(cloudUserData)) {
        return false;
      }

      await _runLegacyStaffMigrationOnce();

      final isActive =
          cloudUserData['isActive'] == true ||
              cloudUserData['isActive'] == 1;

      if (!isActive) {
        debugPrint(
          'Windows cloud account is inactive.',
        );
        return false;
      }

      Staff? localStaff =
      await _repository.getByFirebaseUid(
        result.uid,
      );

      if (localStaff == null) {
        localStaff =
        await _repository.getByUsername(
          username.trim(),
        );
      }

      // ------------------------------------------------------
      // CREATE LOCAL STAFF IF NEW DEVICE
      // ------------------------------------------------------

      if (localStaff == null) {
        final cloudName =
        cloudUserData['name']
            ?.toString()
            .trim()
            .isNotEmpty ==
            true
            ? cloudUserData['name']
            .toString()
            .trim()
            : username.trim();

        final cloudUsername =
        cloudUserData['username']
            ?.toString()
            .trim()
            .isNotEmpty ==
            true
            ? cloudUserData['username']
            .toString()
            .trim()
            : username.trim();

        final cloudRole =
        cloudUserData['role']
            ?.toString()
            .trim()
            .isNotEmpty ==
            true
            ? cloudUserData['role']
            .toString()
            .trim()
            : 'Admin';

        final cloudPhone =
        cloudUserData['phoneNumber']
            ?.toString()
            .trim();

        final newStaff = Staff(
          name: cloudName,
          username: cloudUsername,
          password: password,
          role: cloudRole,
          isActive: true,
          createdAt:
          DateTime.now().toIso8601String(),
          phoneNumber: cloudPhone,
          firebaseUid: result.uid,
          shopId:
          ShopContextService.instance.shopId,
        );

        final newId =
        await _repository.insert(
          newStaff,
        );

        localStaff =
            newStaff.copyWith(
              id: newId,
            );
      }

      if (!localStaff.isActive) {
        return false;
      }

      // ------------------------------------------------------
      // LINK FIREBASE UID
      // ------------------------------------------------------

      if (localStaff.id != null &&
          localStaff.firebaseUid != result.uid) {
        await _repository.linkFirebaseAccount(
          staffId: localStaff.id!,
          phoneNumber:
          localStaff.phoneNumber ?? '',
          firebaseUid: result.uid,
        );

        localStaff =
            localStaff.copyWith(
              firebaseUid: result.uid,
            );
      }

      _loggedInStaff = localStaff;

      await loadPermissions();
      await loadStaff();

      await _runLegacyProductMigrationOnce();
      await _runCloudToLocalSync();

      notifyListeners();

      return true;
    } catch (e) {
      debugPrint(
        'Windows Firebase REST login error: $e',
      );

      return false;
    }
  }

  // =========================================================
  // NATIVE FIREBASE LOGIN
  // =========================================================

  Future<bool> _loginWithFirebaseCredentials({
    required String username,
    required String password,
  }) async {
    try {
      final credential =
      await _firebaseAuth
          .signInWithEmailAndPassword(
        email: _firebaseEmail(username),
        password: password,
      );

      final firebaseUser = credential.user;

      if (firebaseUser == null) {
        return false;
      }

      final cloudUserData =
      await CloudUserService.instance
          .loadCurrentUserData();

      if (cloudUserData == null) {
        await _firebaseAuth.signOut();
        return false;
      }

      // IMPORTANT:
      // Shop context FIRST.
      if (!_setShopContextFromData(cloudUserData)) {
        await _firebaseAuth.signOut();
        return false;
      }

      await _runLegacyStaffMigrationOnce();

      final isActive =
          cloudUserData['isActive'] == true ||
              cloudUserData['isActive'] == 1;

      if (!isActive) {
        await _firebaseAuth.signOut();
        return false;
      }

      final cloudUsername =
      cloudUserData['username']
          ?.toString()
          .trim()
          .isNotEmpty ==
          true
          ? cloudUserData['username']
          .toString()
          .trim()
          : username.trim();

      final cloudRole =
      cloudUserData['role']
          ?.toString()
          .trim()
          .isNotEmpty ==
          true
          ? cloudUserData['role']
          .toString()
          .trim()
          : 'Staff';

      final cloudPhone =
      cloudUserData['phoneNumber']
          ?.toString()
          .trim();

      final cloudName =
      cloudUserData['name']
          ?.toString()
          .trim()
          .isNotEmpty ==
          true
          ? cloudUserData['name']
          .toString()
          .trim()
          : cloudUsername;

      Staff? localStaff =
      await _repository.getByFirebaseUid(
        firebaseUser.uid,
      );

      if (localStaff == null) {
        localStaff =
        await _repository.getByUsername(
          cloudUsername,
        );
      }

      // ------------------------------------------------------
      // CREATE LOCAL STAFF ON NEW DEVICE
      // ------------------------------------------------------

      if (localStaff == null) {
        final newStaff = Staff(
          name: cloudName,
          username: cloudUsername,
          password: password,
          role: cloudRole,
          isActive: true,
          createdAt:
          DateTime.now().toIso8601String(),
          phoneNumber: cloudPhone,
          firebaseUid: firebaseUser.uid,
          shopId:
          ShopContextService.instance.shopId,
        );

        final newId =
        await _repository.insert(
          newStaff,
        );

        localStaff =
            newStaff.copyWith(
              id: newId,
            );
      }

      if (!localStaff.isActive) {
        await _firebaseAuth.signOut();
        return false;
      }

      // ------------------------------------------------------
      // LINK ACCOUNT
      // ------------------------------------------------------

      if (localStaff.id != null &&
          (localStaff.firebaseUid !=
              firebaseUser.uid ||
              localStaff.phoneNumber !=
                  cloudPhone)) {
        await _repository.linkFirebaseAccount(
          staffId: localStaff.id!,
          phoneNumber: cloudPhone ?? '',
          firebaseUid: firebaseUser.uid,
        );

        localStaff =
            localStaff.copyWith(
              phoneNumber: cloudPhone,
              firebaseUid: firebaseUser.uid,
            );
      }

      await _saveCloudSession();

      _loggedInStaff = localStaff;

      await loadPermissions();
      await loadStaff();

      await _runLegacyProductMigrationOnce();
      await _runCloudToLocalSync();

      notifyListeners();

      return true;
    } on FirebaseAuthException catch (e) {
      debugPrint(
        'Firebase login error: ${e.code}',
      );

      return false;
    } catch (e) {
      debugPrint(
        'Firebase login error: $e',
      );

      return false;
    }
  }

  // =========================================================
  // NORMAL LOGIN
  // =========================================================

  Future<bool> login(
      String username,
      String password,
      ) async {
    final cleanUsername = username.trim();
    final cleanPassword = password.trim();

    if (cleanUsername.isEmpty ||
        cleanPassword.isEmpty) {
      return false;
    }

    // =======================================================
    // WINDOWS FIREBASE FIRST
    // =======================================================

    if (!kIsWeb && Platform.isWindows) {
      final firebaseLogin =
      await _loginWithWindowsFirebase(
        username: cleanUsername,
        password: cleanPassword,
      );

      if (firebaseLogin) {
        return true;
      }

      debugPrint(
        'Windows Firebase login did not complete. '
            'Trying local SQLite login...',
      );
    }

    // =======================================================
    // LOCAL SQLITE LOGIN
    // =======================================================
    //
    // IMPORTANT:
    // Saved Shop ID is only used to select the tenant.
    // Username/password still authenticate the staff.
    // =======================================================

    final savedShopId =
    await CloudUserService.instance
        .getSavedShopId();

    if (savedShopId != null &&
        savedShopId.trim().isNotEmpty) {
      ShopContextService.instance.setShop(
        savedShopId.trim(),
      );

      debugPrint(
        'Local login Shop ID restored: $savedShopId',
      );

      await _runLegacyStaffMigrationOnce();
    } else {
      debugPrint(
        'Local login: No saved Shop ID.',
      );
    }

    if (ShopContextService.instance.hasShop) {
      final localStaff =
      await _repository.login(
        cleanUsername,
        cleanPassword,
      );

      if (localStaff != null) {
        if (!localStaff.isActive) {
          return false;
        }

        _loggedInStaff = localStaff;

        await loadPermissions();
        await loadStaff();

        notifyListeners();

        return true;
      }
    }

    // =======================================================
    // ANDROID / OTHER FIREBASE
    // =======================================================

    return await _loginWithFirebaseCredentials(
      username: cleanUsername,
      password: cleanPassword,
    );
  }

  // =========================================================
  // FIREBASE PHONE / OTP LOGIN
  // =========================================================

  Future<bool> loginWithFirebaseUser(
      User firebaseUser,
      ) async {
    try {
      final uid = firebaseUser.uid;

      final phone =
      firebaseUser.phoneNumber?.trim();

      // ------------------------------------------------------
      // FIRST LOAD CLOUD USER
      // ------------------------------------------------------
      //
      // This MUST happen before StaffRepository because
      // StaffRepository now requires ShopContext.
      // ------------------------------------------------------

      final cloudUserData =
      await CloudUserService.instance
          .loadCurrentUserData();

      if (cloudUserData == null) {
        debugPrint(
          'OTP login: Cloud user data not found.',
        );

        return false;
      }

      if (!_setShopContextFromData(
        cloudUserData,
      )) {
        debugPrint(
          'OTP login: Shop ID missing.',
        );

        return false;
      }

      await CloudUserService.instance
          .saveCurrentUserSession(
        cloudUserData,
      );

      await _runLegacyStaffMigrationOnce();

      // ------------------------------------------------------
      // NOW FIND STAFF
      // ------------------------------------------------------

      Staff? staff =
      await _repository.getByFirebaseUid(uid);

      if (staff == null &&
          phone != null &&
          phone.isNotEmpty) {
        staff =
        await _repository.getByPhoneNumber(
          phone,
        );
      }

      final cloudUsername =
      cloudUserData['username']
          ?.toString()
          .trim();

      if (staff == null &&
          cloudUsername != null &&
          cloudUsername.isNotEmpty) {
        staff =
        await _repository.getByUsername(
          cloudUsername,
        );
      }

      if (staff == null) {
        debugPrint(
          'OTP login: Staff account not found.',
        );

        return false;
      }

      if (!staff.isActive) {
        debugPrint(
          'OTP login: Staff account inactive.',
        );

        return false;
      }

      // ------------------------------------------------------
      // LINK FIREBASE ACCOUNT
      // ------------------------------------------------------

      if (staff.id != null &&
          (staff.firebaseUid != uid ||
              staff.phoneNumber != phone)) {
        await _repository.linkFirebaseAccount(
          staffId: staff.id!,
          phoneNumber: phone ?? '',
          firebaseUid: uid,
        );

        staff =
            staff.copyWith(
              phoneNumber: phone,
              firebaseUid: uid,
            );
      }

      _loggedInStaff = staff;

      await loadPermissions();
      await loadStaff();

      await _runLegacyProductMigrationOnce();
      await _runCloudToLocalSync();

      notifyListeners();

      return true;
    } catch (e) {
      debugPrint(
        'OTP login error: $e',
      );

      return false;
    }
  }

  // =========================================================
  // RESTORE SAVED LOGIN SESSION
  // =========================================================

  Future<bool> restoreSession() async {
    if (_loggedInStaff != null) {
      return true;
    }

    try {
      debugPrint(
        '======================================',
      );
      debugPrint(
        'RESTORING SAVED LOGIN SESSION',
      );
      debugPrint(
        '======================================',
      );

      // =====================================================
      // WINDOWS
      // =====================================================

      if (!kIsWeb && Platform.isWindows) {
        final windowsAuth =
            WindowsFirebaseAuthService.instance;

        final session =
        await windowsAuth.restoreSession();

        if (session == null) {
          debugPrint(
            'Windows: No saved Firebase session.',
          );

          return false;
        }

        debugPrint(
          'Windows Firebase session restored.',
        );
        debugPrint(
          'Firebase UID: ${session.uid}',
        );

        final cloudUserData =
        await _loadWindowsCloudUser();

        if (cloudUserData == null) {
          debugPrint(
            'Windows: Cloud user data not found.',
          );

          await windowsAuth.clearSavedSession();

          return false;
        }

        if (!_setShopContextFromData(
          cloudUserData,
        )) {
          await windowsAuth.clearSavedSession();
          return false;
        }

        await _runLegacyStaffMigrationOnce();

        final isActive =
            cloudUserData['isActive'] == true ||
                cloudUserData['isActive'] == 1;

        if (!isActive) {
          debugPrint(
            'Windows account is inactive.',
          );

          await windowsAuth.clearSavedSession();

          ShopContextService.instance.clear();

          return false;
        }

        Staff? localStaff =
        await _repository.getByFirebaseUid(
          session.uid,
        );

        final cloudUsername =
            cloudUserData['username']
                ?.toString()
                .trim() ??
                '';

        if (localStaff == null &&
            cloudUsername.isNotEmpty) {
          localStaff =
          await _repository.getByUsername(
            cloudUsername,
          );
        }

        if (localStaff == null) {
          debugPrint(
            'Windows restore: Local staff record not found.',
          );

          return false;
        }

        if (!localStaff.isActive) {
          debugPrint(
            'Windows restore: Local staff inactive.',
          );

          return false;
        }

        _loggedInStaff = localStaff;

        await loadPermissions();
        await loadStaff();

        await _runLegacyProductMigrationOnce();
        await _runCloudToLocalSync();

        notifyListeners();

        debugPrint(
          'Windows session restored successfully.',
        );
        debugPrint(
          'Shop ID: '
              '${ShopContextService.instance.shopId}',
        );

        return true;
      }

      // =====================================================
      // ANDROID / NATIVE FIREBASE
      // =====================================================

      final firebaseUser =
          _firebaseAuth.currentUser;

      if (firebaseUser == null) {
        debugPrint(
          'Native Firebase: No saved session.',
        );

        return false;
      }

      debugPrint(
        'Native Firebase session found.',
      );
      debugPrint(
        'Firebase UID: ${firebaseUser.uid}',
      );

      final cloudUserData =
      await CloudUserService.instance
          .loadCurrentUserData();

      if (cloudUserData == null) {
        debugPrint(
          'Native Firebase: Cloud user not found.',
        );

        return false;
      }

      if (!_setShopContextFromData(
        cloudUserData,
      )) {
        debugPrint(
          'Native restore failed: Shop ID missing.',
        );

        return false;
      }

      await _runLegacyStaffMigrationOnce();

      final isActive =
          cloudUserData['isActive'] == true ||
              cloudUserData['isActive'] == 1;

      if (!isActive) {
        debugPrint(
          'Native account is inactive.',
        );

        await _firebaseAuth.signOut();

        ShopContextService.instance.clear();

        return false;
      }

      Staff? localStaff =
      await _repository.getByFirebaseUid(
        firebaseUser.uid,
      );

      final cloudUsername =
          cloudUserData['username']
              ?.toString()
              .trim() ??
              '';

      if (localStaff == null &&
          cloudUsername.isNotEmpty) {
        localStaff =
        await _repository.getByUsername(
          cloudUsername,
        );
      }

      if (localStaff == null) {
        debugPrint(
          'Native restore: Local staff record not found.',
        );

        return false;
      }

      if (!localStaff.isActive) {
        debugPrint(
          'Native restore: Local staff inactive.',
        );

        return false;
      }

      await CloudUserService.instance
          .saveCurrentUserSession(
        cloudUserData,
      );

      _loggedInStaff = localStaff;

      await loadPermissions();
      await loadStaff();

      await _runLegacyProductMigrationOnce();
      await _runCloudToLocalSync();

      notifyListeners();

      debugPrint(
        'Native Firebase session restored successfully.',
      );
      debugPrint(
        'Shop ID: '
            '${ShopContextService.instance.shopId}',
      );

      return true;
    } catch (e) {
      debugPrint(
        'Session restore error: $e',
      );

      return false;
    }
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  Future<void> logout() async {
    _loggedInStaff = null;
    _windowsCloudUserData = null;
    _permissions = {};
    _permissionsLoading = false;

    ShopContextService.instance.clear();

    try {
      await CloudUserService.instance
          .clearSession();
    } catch (_) {}

    try {
      await WindowsFirebaseAuthService.instance
          .logout();
    } catch (_) {}

    try {
      await _firebaseAuth.signOut();
    } catch (_) {}

    _staff = [];

    notifyListeners();
  }

  // =========================================================
// ADD STAFF
// =========================================================

  Future<void> addStaff(
      Staff staff,
      ) async {
    if (_addingStaff) {
      throw StateError(
        'Staff creation is already in progress. Please wait.',
      );
    }

    if (!ShopContextService.instance.hasShop) {
      throw StateError(
        'Cannot add staff: Shop ID is missing.',
      );
    }

    final shopId =
        ShopContextService.instance.requireShopId();

    final username = staff.username.trim();

    if (username.isEmpty) {
      throw ArgumentError('Staff username cannot be empty.');
    }

    // Check the local shop first so the unique shop+username index
    // is not reached unnecessarily.
    final existingLocal =
        await _repository.getByUsername(username);

    if (existingLocal != null) {
      throw Exception(
        'This Staff ID already exists in this shop. Please use another username.',
      );
    }

    _addingStaff = true;
    notifyListeners();

    try {
      final account =
          await StaffAccountService.instance.createStaffAccount(
        name: staff.name,
        username: username,
        password: staff.password,
        phoneNumber: staff.phoneNumber ?? '',
        role: staff.role,
      );

      final staffWithShop = staff.copyWith(
        shopId: shopId,
        username: username,
        firebaseUid: account.uid,
      );

      final staffId =
          await _repository.insert(staffWithShop);

      // New Admin/Staff starts with all permissions OFF.
      await _permissionRepository.initializeStaffPermissions(
        staffId,
      );

      final initialPermissions =
      await _permissionRepository.getPermissionMap(
        staffId,
      );

      await _cloudPermissionService.savePermissions(
        staffId: staffId,
        permissions: initialPermissions,
      );

      await loadStaff();
    } finally {
      _addingStaff = false;
      notifyListeners();
    }
  }

  // =========================================================
  // UPDATE STAFF
  // =========================================================

  Future<void> updateStaff(
      Staff staff,
      ) async {
    if (!ShopContextService.instance.hasShop) {
      throw StateError(
        'Cannot update staff: Shop ID is missing.',
      );
    }

    final shopId =
    ShopContextService.instance.requireShopId();

    final staffWithShop =
    staff.copyWith(
      shopId: shopId,
    );

    await _repository.update(
      staffWithShop,
    );

    if (_loggedInStaff?.id ==
        staffWithShop.id) {
      _loggedInStaff =
          staffWithShop;
      await loadPermissions();
    }

    await loadStaff();
  }

  // =========================================================
  // DELETE STAFF
  // =========================================================

  Future<void> deleteStaff(
      int id,
      ) async {
    if (!ShopContextService.instance.hasShop) {
      throw StateError(
        'Cannot delete staff: Shop ID is missing.',
      );
    }

    await _permissionRepository.deleteForStaff(id);
    await _repository.delete(id);

    if (_loggedInStaff?.id == id) {
      _loggedInStaff = null;
    }

    await loadStaff();
  }

  // =========================================================
  // ACTIVATE / DEACTIVATE
  // =========================================================

  Future<void> setStaffActive(
      int id,
      bool active,
      ) async {
    if (!ShopContextService.instance.hasShop) {
      throw StateError(
        'Cannot change staff status: Shop ID is missing.',
      );
    }

    await _repository.setActive(
      id,
      active,
    );

    if (_loggedInStaff?.id == id &&
        !active) {
      _loggedInStaff = null;
      _permissions = {};
    }

    await loadStaff();
  }
}