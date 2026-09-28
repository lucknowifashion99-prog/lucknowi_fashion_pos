import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/staff.dart';
import '../services/shop_context_service.dart';

class StaffRepository {
  final DatabaseHelper _databaseHelper =
      DatabaseHelper.instance;

  // =========================================================
  // SHOP ID
  // =========================================================

  String _requireShopId() {
    return ShopContextService.instance.requireShopId();
  }

  // =========================================================
  // GET ALL STAFF - CURRENT SHOP ONLY
  // =========================================================

  Future<List<Staff>> getAll() async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'id DESC',
    );

    return result
        .map((e) => Staff.fromMap(e))
        .toList();
  }

  // =========================================================
  // GET BY USERNAME - CURRENT SHOP ONLY
  // =========================================================

  Future<Staff?> getByUsername(
      String username,
      ) async {
    final String cleanUsername =
    username.trim();

    if (cleanUsername.isEmpty) {
      return null;
    }

    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff',
      where: 'username = ? AND shopId = ?',
      whereArgs: [
        cleanUsername,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return Staff.fromMap(result.first);
  }

  // =========================================================
  // GET STAFF BY PHONE NUMBER - CURRENT SHOP ONLY
  // =========================================================

  Future<Staff?> getByPhoneNumber(
      String phoneNumber,
      ) async {
    final String cleanPhone =
    phoneNumber.trim();

    if (cleanPhone.isEmpty) {
      return null;
    }

    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff',
      where: 'phoneNumber = ? AND shopId = ?',
      whereArgs: [
        cleanPhone,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return Staff.fromMap(result.first);
  }

  // =========================================================
  // GET STAFF BY FIREBASE UID - CURRENT SHOP ONLY
  // =========================================================

  Future<Staff?> getByFirebaseUid(
      String firebaseUid,
      ) async {
    final String cleanUid =
    firebaseUid.trim();

    if (cleanUid.isEmpty) {
      return null;
    }

    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff',
      where: 'firebaseUid = ? AND shopId = ?',
      whereArgs: [
        cleanUid,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return Staff.fromMap(result.first);
  }

  // =========================================================
  // GET STAFF BY ID - CURRENT SHOP ONLY
  // =========================================================

  Future<Staff?> getById(
      int id,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff',
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return Staff.fromMap(result.first);
  }

  // =========================================================
  // LINK FIREBASE ACCOUNT TO STAFF
  // =========================================================

  Future<int> linkFirebaseAccount({
    required int staffId,
    required String phoneNumber,
    required String firebaseUid,
  }) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    return await db.update(
      'staff',
      {
        'phoneNumber': phoneNumber.trim(),
        'firebaseUid': firebaseUid.trim(),
        'shopId': shopId,
      },
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        staffId,
        shopId,
      ],
    );
  }

  // =========================================================
  // ENSURE DEFAULT ADMIN
  // =========================================================

  Future<void> ensureDefaultAdmin() async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final existing = await db.query(
      'staff',
      where: 'username = ? AND shopId = ?',
      whereArgs: [
        'admin',
        shopId,
      ],
      limit: 1,
    );

    // =======================================================
    // ADMIN ALREADY EXISTS
    // =======================================================

    if (existing.isNotEmpty) {
      final existingAdmin =
          existing.first;

      final adminId =
      (existingAdmin['id'] as num?)
          ?.toInt();

      if (adminId != null) {
        await db.update(
          'staff',
          {
            'role': 'Admin',
            'isActive': 1,
            'shopId': shopId,
          },
          where: 'id = ? AND shopId = ?',
          whereArgs: [
            adminId,
            shopId,
          ],
        );
      }

      return;
    }

    // =======================================================
    // CREATE DEFAULT ADMIN
    // =======================================================

    await db.insert(
      'staff',
      {
        'shopId': shopId,
        'name': 'Administrator',
        'username': 'admin',
        'password': 'admin123',
        'role': 'Admin',
        'isActive': 1,
        'createdAt':
        DateTime.now().toIso8601String(),
      },
    );
  }

  // =========================================================
  // LOGIN - CURRENT SHOP ONLY
  // =========================================================

  Future<Staff?> login(
      String username,
      String password,
      ) async {
    final String cleanUsername =
    username.trim();

    final String cleanPassword =
    password.trim();

    if (cleanUsername.isEmpty ||
        cleanPassword.isEmpty) {
      return null;
    }

    await ensureDefaultAdmin();

    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff',
      where: '''
        username = ?
        AND password = ?
        AND isActive = 1
        AND shopId = ?
      ''',
      whereArgs: [
        cleanUsername,
        cleanPassword,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return Staff.fromMap(result.first);
  }

  // =========================================================
  // ADD STAFF
  // =========================================================

  Future<int> insert(
      Staff staff,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final data = staff.toMap();

    // Never trust shopId coming from the model.
    data['shopId'] = shopId;

    return await db.insert(
      'staff',
      data,
    );
  }

  // =========================================================
  // UPDATE STAFF
  // =========================================================

  Future<int> update(
      Staff staff,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    if (staff.id == null) {
      throw ArgumentError(
        'Staff ID is required for update.',
      );
    }

    final data = staff.toMap();

    // Force current shop.
    data['shopId'] = shopId;

    return await db.update(
      'staff',
      data,
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        staff.id,
        shopId,
      ],
    );
  }

  // =========================================================
  // DELETE STAFF
  // =========================================================

  Future<int> delete(
      int id,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    return await db.delete(
      'staff',
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
    );
  }

  // =========================================================
  // ACTIVE / INACTIVE
  // =========================================================

  Future<int> setActive(
      int id,
      bool active,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    return await db.update(
      'staff',
      {
        'isActive': active ? 1 : 0,
      },
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
    );
  }

  // =========================================================
  // MIGRATE LEGACY STAFF
  // =========================================================
  // IMPORTANT:
  // Run ONLY on an old device whose staff belong to the
  // currently logged-in shop.
  // =========================================================

  Future<int> migrateLegacyStaffToCurrentShop() async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    return await db.update(
      'staff',
      {
        'shopId': shopId,
      },
      where: 'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );
  }
}