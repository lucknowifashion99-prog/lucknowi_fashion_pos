import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/customer.dart';
import '../services/shop_context_service.dart';

class CustomerRepository {
  final DatabaseHelper _databaseHelper =
      DatabaseHelper.instance;

  // =========================================================
  // REQUIRE CURRENT SHOP
  // =========================================================

  String _requireShopId() {
    return ShopContextService.instance.requireShopId();
  }

  // =========================================================
  // INSERT CUSTOMER
  // =========================================================

  Future<int> insert(Customer customer) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final data = customer.toMap();

    // Always use the currently logged-in shop.
    data['shopId'] = shopId;

    return await db.insert(
      'customers',
      data,
      conflictAlgorithm:
      ConflictAlgorithm.replace,
    );
  }

  // =========================================================
  // GET ALL CUSTOMERS
  // =========================================================

  Future<List<Customer>> getAll() async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'customers',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'name ASC',
    );

    return result
        .map(
          (e) => Customer.fromMap(e),
    )
        .toList();
  }

  // =========================================================
  // GET CUSTOMER BY ID
  // =========================================================

  Future<Customer?> getById(int id) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'customers',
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

    return Customer.fromMap(
      result.first,
    );
  }

  // =========================================================
  // GET CUSTOMER BY PHONE
  // =========================================================

  Future<Customer?> getByPhone(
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
      'customers',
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

    return Customer.fromMap(
      result.first,
    );
  }

  // =========================================================
  // UPDATE CUSTOMER
  // =========================================================

  Future<int> update(
      Customer customer,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    if (customer.id == null) {
      return 0;
    }

    final data = customer.toMap();

    // Never allow another shop's ID to be written.
    data['shopId'] = shopId;

    return await db.update(
      'customers',
      data,
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        customer.id,
        shopId,
      ],
    );
  }

  // =========================================================
  // DELETE CUSTOMER
  // =========================================================

  Future<int> delete(int id) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    return await db.delete(
      'customers',
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
    );
  }

  // =========================================================
  // ONE-TIME LEGACY CUSTOMER MIGRATION
  // =========================================================
  //
  // Use this ONLY on the device containing old customers
  // belonging to the currently logged-in shop.
  //
  // It assigns shopId only to customers where shopId is
  // currently NULL or empty.
  // =========================================================

  Future<int> migrateLegacyCustomersToCurrentShop() async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    return await db.update(
      'customers',
      {
        'shopId': shopId,
      },
      where:
      'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );
  }
}