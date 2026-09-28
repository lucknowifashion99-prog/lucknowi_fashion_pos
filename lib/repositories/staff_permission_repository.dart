import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/staff_permission.dart';
import '../services/shop_context_service.dart';

class StaffPermissionRepository {
  final DatabaseHelper _databaseHelper =
      DatabaseHelper.instance;

  // =========================================================
  // SHOP ID
  // =========================================================

  String _requireShopId() {
    return ShopContextService.instance.requireShopId();
  }

  // =========================================================
  // GET ALL PERMISSIONS FOR STAFF
  // =========================================================

  Future<List<StaffPermission>> getByStaffId(
      int staffId,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff_permissions',
      where: 'shopId = ? AND staffId = ?',
      whereArgs: [
        shopId,
        staffId,
      ],
      orderBy: 'permission ASC',
    );

    return result
        .map(
          (e) => StaffPermission.fromMap(e),
    )
        .toList();
  }

  // =========================================================
  // GET SINGLE PERMISSION
  // =========================================================

  Future<StaffPermission?> getPermission({
    required int staffId,
    required String permission,
  }) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    final result = await db.query(
      'staff_permissions',
      where:
      'shopId = ? AND staffId = ? AND permission = ?',
      whereArgs: [
        shopId,
        staffId,
        permission,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return StaffPermission.fromMap(
      result.first,
    );
  }

  // =========================================================
  // CHECK PERMISSION
  // =========================================================

  Future<bool> hasPermission({
    required int staffId,
    required String permission,
  }) async {
    final result = await getPermission(
      staffId: staffId,
      permission: permission,
    );

    return result?.allowed ?? false;
  }

  // =========================================================
  // SAVE SINGLE PERMISSION
  // =========================================================

  Future<void> savePermission({
    required int staffId,
    required String permission,
    required bool allowed,
  }) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    await db.insert(
      'staff_permissions',
      {
        'shopId': shopId,
        'staffId': staffId,
        'permission': permission,
        'allowed': allowed ? 1 : 0,
      },
      conflictAlgorithm:
      ConflictAlgorithm.replace,
    );
  }

  // =========================================================
  // SAVE ALL PERMISSIONS
  // =========================================================

  Future<void> savePermissions({
    required int staffId,
    required Map<String, bool> permissions,
  }) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    await db.transaction(
          (txn) async {
        for (final entry
        in permissions.entries) {
          await txn.insert(
            'staff_permissions',
            {
              'shopId': shopId,
              'staffId': staffId,
              'permission': entry.key,
              'allowed': entry.value ? 1 : 0,
            },
            conflictAlgorithm:
            ConflictAlgorithm.replace,
          );
        }
      },
    );
  }

  // =========================================================
  // INITIALIZE DEFAULT PERMISSIONS
  // =========================================================

  Future<void> initializeStaffPermissions(
      int staffId,
      ) async {
    final Map<String, bool> permissions = {
      for (final permission
      in StaffPermissionType.all)
        permission: false,
    };

    await savePermissions(
      staffId: staffId,
      permissions: permissions,
    );
  }

  // =========================================================
  // DELETE STAFF PERMISSIONS
  // =========================================================

  Future<void> deleteForStaff(
      int staffId,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final String shopId = _requireShopId();

    await db.delete(
      'staff_permissions',
      where: 'shopId = ? AND staffId = ?',
      whereArgs: [
        shopId,
        staffId,
      ],
    );
  }

  // =========================================================
  // GET PERMISSION MAP
  // =========================================================

  Future<Map<String, bool>> getPermissionMap(
      int staffId,
      ) async {
    final permissions =
    await getByStaffId(staffId);

    final Map<String, bool> result = {
      for (final permission
      in StaffPermissionType.all)
        permission: false,
    };

    for (final permission in permissions) {
      result[permission.permission] =
          permission.allowed;
    }

    return result;
  }
}