import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/size.dart';
import '../services/shop_context_service.dart';

class SizeRepository {
  final DatabaseHelper _databaseHelper = DatabaseHelper.instance;

  String _requireShopId() {
    return ShopContextService.instance.requireShopId();
  }

  // =========================================================
  // INSERT
  // =========================================================

  Future<int> insert(SizeModel size) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    final data = size.toMap();
    data['shopId'] = shopId;

    return await db.insert(
      'sizes',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // =========================================================
  // GET ALL - CURRENT SHOP ONLY
  // =========================================================

  Future<List<SizeModel>> getAll() async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    final result = await db.query(
      'sizes',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'name ASC',
    );

    return result
        .map((e) => SizeModel.fromMap(e))
        .toList();
  }

  // =========================================================
  // GET BY ID - CURRENT SHOP ONLY
  // =========================================================

  Future<SizeModel?> getById(int id) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    final result = await db.query(
      'sizes',
      where: 'id = ? AND shopId = ?',
      whereArgs: [id, shopId],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return SizeModel.fromMap(result.first);
  }

  // =========================================================
  // UPDATE - CURRENT SHOP ONLY
  // =========================================================

  Future<int> update(SizeModel size) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    if (size.id == null) {
      throw ArgumentError(
        'Size ID is required for update.',
      );
    }

    final data = size.toMap();
    data['shopId'] = shopId;

    return await db.update(
      'sizes',
      data,
      where: 'id = ? AND shopId = ?',
      whereArgs: [size.id, shopId],
    );
  }

  // =========================================================
  // DELETE - CURRENT SHOP ONLY
  // =========================================================

  Future<int> delete(int id) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    return await db.delete(
      'sizes',
      where: 'id = ? AND shopId = ?',
      whereArgs: [id, shopId],
    );
  }

  // =========================================================
  // MIGRATE LEGACY SIZES
  // =========================================================
  // IMPORTANT:
  // Use only on a device containing old sizes belonging
  // to the currently logged-in shop.
  // =========================================================

  Future<int> migrateLegacySizesToCurrentShop() async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    return await db.update(
      'sizes',
      {
        'shopId': shopId,
      },
      where: 'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );
  }
}