import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/brand.dart';
import '../services/shop_context_service.dart';

class BrandRepository {
  final DatabaseHelper _databaseHelper =
      DatabaseHelper.instance;

  // =========================================================
  // SHOP ID
  // =========================================================

  String _requireShopId() {
    return ShopContextService.instance.requireShopId();
  }

  // =========================================================
  // INSERT
  // =========================================================

  Future<int> insert(Brand brand) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final data = brand.toMap();

    // Always use currently logged-in shop
    data['shopId'] = shopId;

    return await db.insert(
      'brands',
      data,
      conflictAlgorithm:
      ConflictAlgorithm.replace,
    );
  }

  // =========================================================
  // GET ALL
  // =========================================================

  Future<List<Brand>> getAll() async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'brands',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'name ASC',
    );

    return result
        .map(
          (e) => Brand.fromMap(e),
    )
        .toList();
  }

  // =========================================================
  // GET BY ID
  // =========================================================

  Future<Brand?> getById(int id) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'brands',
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

    return Brand.fromMap(result.first);
  }

  // =========================================================
  // UPDATE
  // =========================================================

  Future<int> update(
      Brand brand,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    if (brand.id == null) {
      throw ArgumentError(
        'Brand ID is required for update.',
      );
    }

    final data = brand.toMap();

    // Never allow another shop ID
    data['shopId'] = shopId;

    return await db.update(
      'brands',
      data,
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        brand.id,
        shopId,
      ],
    );
  }

  // =========================================================
  // DELETE
  // =========================================================

  Future<int> delete(int id) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    return await db.delete(
      'brands',
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
    );
  }

  // =========================================================
  // CLOUD ID
  // =========================================================

  Future<int?> getIdByCloudId(
      String cloudId,
      ) async {
    final db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'brands',
      columns: ['id'],
      where: 'cloudId = ? AND shopId = ?',
      whereArgs: [
        cloudId,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return result.first['id'] as int;
  }

  Future<int?> getIdByName(String name) async {
    final db = await _databaseHelper.database;
    final shopId = _requireShopId();
    final result = await db.query(
      'brands',
      columns: ['id'],
      where: 'LOWER(TRIM(name)) = LOWER(TRIM(?)) AND shopId = ?',
      whereArgs: [name, shopId],
      limit: 1,
    );
    if (result.isEmpty) return null;
    return result.first['id'] as int;
  }

  // =========================================================
  // SET CLOUD ID
  // =========================================================

  Future<void> setCloudId(
      int localId,
      String cloudId,
      ) async {
    final db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    await db.update(
      'brands',
      {
        'cloudId': cloudId,
        'shopId': shopId,
      },
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        localId,
        shopId,
      ],
    );
  }

  // =========================================================
  // CLOUD → LOCAL UPSERT
  // =========================================================

  Future<int> upsertCloudBrand(
      Map<String, dynamic> data,
      ) async {
    final db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    // -------------------------------------------------------
    // Validate cloudId
    // -------------------------------------------------------

    final cloudId =
    data['cloudId']?.toString().trim();

    if (cloudId == null || cloudId.isEmpty) {
      throw Exception(
        'Cloud brand is missing cloudId.',
      );
    }

    // -------------------------------------------------------
    // Validate name
    // -------------------------------------------------------

    final name =
    data['name']?.toString().trim();

    if (name == null || name.isEmpty) {
      throw Exception(
        'Cloud brand is missing name.',
      );
    }

    final createdAt =
        data['createdAt']?.toString() ??
            DateTime.now().toIso8601String();

    // -------------------------------------------------------
    // 1. Match cloudId + CURRENT SHOP
    // -------------------------------------------------------

    final byCloudId = await db.query(
      'brands',
      where: 'cloudId = ? AND shopId = ?',
      whereArgs: [
        cloudId,
        shopId,
      ],
      limit: 1,
    );

    final byName = await db.query(
      'brands',
      where: 'name = ? AND shopId = ?',
      whereArgs: [name, shopId],
      limit: 1,
    );

    if (byCloudId.isNotEmpty) {
      final localId =
      byCloudId.first['id'] as int;

      if (byName.isNotEmpty && byName.first['id'] != localId) {
        await db.update(
          'brands',
          {'cloudId': null},
          where: 'id = ? AND shopId = ?',
          whereArgs: [localId, shopId],
        );
        final namedLocalId = byName.first['id'] as int;
        await db.update(
          'brands',
          {
            'createdAt': byName.first['createdAt'] ?? createdAt,
            'cloudId': cloudId,
            'shopId': shopId,
          },
          where: 'id = ? AND shopId = ?',
          whereArgs: [namedLocalId, shopId],
        );
        return namedLocalId;
      }

      await db.update(
        'brands',
        {
          'name': name,
          'createdAt': createdAt,
          'cloudId': cloudId,
          'shopId': shopId,
        },
        where: 'id = ? AND shopId = ?',
        whereArgs: [
          localId,
          shopId,
        ],
      );

      return localId;
    }

    // -------------------------------------------------------
    // 2. Same-device fallback
    // -------------------------------------------------------

    final sourceId =
    int.tryParse(cloudId);

    if (sourceId != null) {
      final byLocalId = await db.query(
        'brands',
        where: 'id = ? AND shopId = ?',
        whereArgs: [
          sourceId,
          shopId,
        ],
        limit: 1,
      );

      if (byLocalId.isNotEmpty) {
        final localName =
        byLocalId.first['name']
            ?.toString()
            .trim();

        if (localName == name) {
          await db.update(
            'brands',
            {
              'name': name,
              'createdAt':
              byLocalId.first['createdAt'] ??
                  createdAt,
              'cloudId': cloudId,
              'shopId': shopId,
            },
            where: 'id = ? AND shopId = ?',
            whereArgs: [
              sourceId,
              shopId,
            ],
          );

          return sourceId;
        }
      }
    }

    // -------------------------------------------------------
    // 3. Existing brand by NAME + CURRENT SHOP
    // -------------------------------------------------------

    if (byName.isNotEmpty) {
      final localId =
      byName.first['id'] as int;

      await db.update(
        'brands',
        {
          'name': name,
          'createdAt':
          byName.first['createdAt'] ??
              createdAt,
          'cloudId': cloudId,
          'shopId': shopId,
        },
        where: 'id = ? AND shopId = ?',
        whereArgs: [
          localId,
          shopId,
        ],
      );

      return localId;
    }

    // -------------------------------------------------------
    // 4. NEW BRAND
    // -------------------------------------------------------

    return await db.insert(
      'brands',
      {
        'name': name,
        'createdAt': createdAt,
        'cloudId': cloudId,
        'shopId': shopId,
      },
    );
  }

  // =========================================================
  // LEGACY BRAND MIGRATION
  // =========================================================

  Future<int> migrateLegacyBrandsToCurrentShop() async {
    final db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    return await db.update(
      'brands',
      {
        'shopId': shopId,
      },
      where: 'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );
  }
}
