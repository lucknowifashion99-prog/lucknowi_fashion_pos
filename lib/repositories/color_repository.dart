import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/color_model.dart';
import '../services/shop_context_service.dart';

class ColorRepository {
  final DatabaseHelper _databaseHelper = DatabaseHelper.instance;

  String _requireShopId() {
    return ShopContextService.instance.requireShopId();
  }

  // =========================================================
  // INSERT
  // =========================================================

  Future<int> insert(ColorModel color) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    final data = color.toMap();
    data['shopId'] = shopId;

    return await db.insert(
      'colors',
      data,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  // =========================================================
  // GET ALL - CURRENT SHOP ONLY
  // =========================================================

  Future<List<ColorModel>> getAll() async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    final result = await db.query(
      'colors',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'name ASC',
    );

    return result
        .map((e) => ColorModel.fromMap(e))
        .toList();
  }

  // =========================================================
  // GET BY ID - CURRENT SHOP ONLY
  // =========================================================

  Future<ColorModel?> getById(int id) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    final result = await db.query(
      'colors',
      where: 'id = ? AND shopId = ?',
      whereArgs: [id, shopId],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return ColorModel.fromMap(result.first);
  }

  // =========================================================
  // UPDATE - CURRENT SHOP ONLY
  // =========================================================

  Future<int> update(ColorModel color) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    if (color.id == null) {
      throw ArgumentError('Color ID is required for update.');
    }

    final data = color.toMap();
    data['shopId'] = shopId;

    return await db.update(
      'colors',
      data,
      where: 'id = ? AND shopId = ?',
      whereArgs: [color.id, shopId],
    );
  }

  // =========================================================
  // DELETE - CURRENT SHOP ONLY
  // =========================================================

  Future<int> delete(int id) async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    return await db.delete(
      'colors',
      where: 'id = ? AND shopId = ?',
      whereArgs: [id, shopId],
    );
  }

  // =========================================================
  // MIGRATE LEGACY COLORS
  // =========================================================
  // IMPORTANT:
  // Run this only on a device containing old/legacy colors
  // belonging to the currently logged-in shop.
  // =========================================================

  Future<int> migrateLegacyColorsToCurrentShop() async {
    final Database db = await _databaseHelper.database;
    final String shopId = _requireShopId();

    return await db.update(
      'colors',
      {
        'shopId': shopId,
      },
      where: 'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );
  }
}