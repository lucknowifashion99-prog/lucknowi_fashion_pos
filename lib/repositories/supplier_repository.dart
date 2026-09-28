import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/supplier.dart';
import '../services/shop_context_service.dart';

class SupplierRepository {
  final DatabaseHelper _databaseHelper =
      DatabaseHelper.instance;

  // =========================================================
  // REQUIRE CURRENT SHOP
  // =========================================================

  String _requireShopId() {
    return ShopContextService.instance.requireShopId();
  }

  // =========================================================
  // INSERT SUPPLIER
  // =========================================================

  Future<int> insert(Supplier supplier) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final data = supplier.toMap();

    // Always assign the currently logged-in shop.
    data['shopId'] = shopId;

    return await db.insert(
      'suppliers',
      data,
      conflictAlgorithm:
      ConflictAlgorithm.replace,
    );
  }

  // =========================================================
  // GET ALL SUPPLIERS
  // =========================================================

  Future<List<Supplier>> getAll() async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'suppliers',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'name ASC',
    );

    return result
        .map(
          (e) => Supplier.fromMap(e),
    )
        .toList();
  }

  // =========================================================
  // GET SUPPLIER BY ID
  // =========================================================

  Future<Supplier?> getById(int id) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'suppliers',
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

    return Supplier.fromMap(
      result.first,
    );
  }

  // =========================================================
  // GET SUPPLIER BY PHONE
  // =========================================================

  Future<Supplier?> getByPhone(
      String phone,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final cleanPhone = phone.trim();

    if (cleanPhone.isEmpty) {
      return null;
    }

    final result = await db.query(
      'suppliers',
      where: 'phone = ? AND shopId = ?',
      whereArgs: [
        cleanPhone,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return Supplier.fromMap(
      result.first,
    );
  }

  // =========================================================
  // UPDATE SUPPLIER
  // =========================================================

  Future<int> update(
      Supplier supplier,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    if (supplier.id == null) {
      return 0;
    }

    final data = supplier.toMap();

    // Never allow another shop's ID to be written.
    data['shopId'] = shopId;

    return await db.update(
      'suppliers',
      data,
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        supplier.id,
        shopId,
      ],
    );
  }

  // =========================================================
  // DELETE SUPPLIER
  // =========================================================

  Future<int> delete(int id) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    return await db.delete(
      'suppliers',
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
    );
  }

  // =========================================================
  // ONE-TIME LEGACY SUPPLIER MIGRATION
  // =========================================================
  //
  // IMPORTANT:
  // Run this only on the device containing old supplier
  // data belonging to the currently logged-in shop.
  // =========================================================

  Future<int>
  migrateLegacySuppliersToCurrentShop() async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    return await db.update(
      'suppliers',
      {
        'shopId': shopId,
      },
      where:
      'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );
  }
}