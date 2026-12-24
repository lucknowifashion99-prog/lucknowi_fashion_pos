import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import '../models/category.dart';
import '../services/shop_context_service.dart';

class CategoryRepository {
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

  Future<int> insert(Category category) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final data = category.toMap();

    // Always force current shop
    data['shopId'] = shopId;

    return await db.insert(
      'categories',
      data,
      conflictAlgorithm:
      ConflictAlgorithm.replace,
    );
  }

  // =========================================================
  // GET ALL
  // =========================================================

  Future<List<Category>> getAll() async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'categories',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'name ASC',
    );

    return result
        .map(
          (e) => Category.fromMap(e),
    )
        .toList();
  }

  // =========================================================
  // GET BY ID
  // =========================================================

  Future<Category?> getById(int id) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final result = await db.query(
      'categories',
      where: 'id = ? AND shopId = ?',
      whereArgs: [id, shopId],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return Category.fromMap(result.first);
  }

  // =========================================================
  // UPDATE
  // =========================================================

  Future<int> update(
      Category category,
      ) async {
    final Database db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    final data = category.toMap();

    // Never allow another shop ID
    data['shopId'] = shopId;

    return await db.update(
      'categories',
      data,
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        category.id,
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
      'categories',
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
      'categories',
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
      'categories',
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

  Future<int> upsertCloudCategory(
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
        'Cloud category is missing cloudId.',
      );
    }

    // -------------------------------------------------------
    // Validate name
    // -------------------------------------------------------

    final name =
    data['name']?.toString().trim();

    if (name == null || name.isEmpty) {
      throw Exception(
        'Cloud category is missing name.',
      );
    }

    final createdAt =
        data['createdAt']?.toString() ??
            DateTime.now().toIso8601String();

    // -------------------------------------------------------
    // 1. Match cloudId + CURRENT SHOP
    // -------------------------------------------------------

    final byCloudId = await db.query(
      'categories',
      where: 'cloudId = ? AND shopId = ?',
      whereArgs: [
        cloudId,
        shopId,
      ],
      limit: 1,
    );

    final byName = await db.query(
      'categories',
      where: 'name = ? AND shopId = ?',
      whereArgs: [name, shopId],
      limit: 1,
    );

    if (byCloudId.isNotEmpty) {
      final localId =
      byCloudId.first['id'] as int;

      // A previous sync can attach this cloudId to the wrong local row.
      // Prefer the row already owning the unique category name, then clear
      // the stale mapping to avoid UNIQUE(shopId, name) update failures.
      if (byName.isNotEmpty && byName.first['id'] != localId) {
        await db.update(
          'categories',
          {'cloudId': null},
          where: 'id = ? AND shopId = ?',
          whereArgs: [localId, shopId],
        );
        final namedLocalId = byName.first['id'] as int;
        await db.update(
          'categories',
          {
            'image': data['image'],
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
        'categories',
        {
          'name': name,
          'image': data['image'],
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
    // 2. Same-device fallback by local ID
    // -------------------------------------------------------

    final sourceId =
    int.tryParse(cloudId);

    if (sourceId != null) {
      final byLocalId = await db.query(
        'categories',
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
            'categories',
            {
              'name': name,
              'image': data['image'],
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
    // 3. Existing category by NAME + CURRENT SHOP
    // -------------------------------------------------------

    if (byName.isNotEmpty) {
      final localId =
      byName.first['id'] as int;

      await db.update(
        'categories',
        {
          'image': data['image'],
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
    // 4. NEW CATEGORY
    // -------------------------------------------------------

    return await db.insert(
      'categories',
      {
        'name': name,
        'image': data['image'],
        'createdAt': createdAt,
        'cloudId': cloudId,
        'shopId': shopId,
      },
    );
  }

  // =========================================================
  // LEGACY DATA MIGRATION
  // =========================================================

  Future<int> migrateLegacyCategoriesToCurrentShop() async {
    final db =
    await _databaseHelper.database;

    final shopId = _requireShopId();

    return await db.update(
      'categories',
      {
        'shopId': shopId,
      },
      where: 'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );
  }
}
