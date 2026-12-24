import '../database/database_helper.dart';
import '../models/product.dart';
import '../models/product_variant.dart';
import '../services/shop_context_service.dart';

class ProductRepository {
  final DatabaseHelper _db = DatabaseHelper.instance;

  final ShopContextService _shopContext =
      ShopContextService.instance;

  // ============================================================
  // SHOP ID
  // ============================================================

  String _requireShopId() {
    return _shopContext.requireShopId();
  }

  // ============================================================
  // PRODUCTS
  // ============================================================

  Future<List<Product>> getProducts() async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final result = await db.query(
      'products',
      where: 'shopId = ?',
      whereArgs: [shopId],
      orderBy: 'id DESC',
    );

    return result.map(Product.fromMap).toList();
  }

  Future<List<Product>> getAllProducts() async {
    return getProducts();
  }

  Future<Product?> getProductById(int id) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final result = await db.query(
      'products',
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

    return Product.fromMap(result.first);
  }

  Future<int?> getProductIdByCloudId(
      String cloudId,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final result = await db.query(
      'products',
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

  Future<int> insertProduct(Product product) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final map = Map<String, dynamic>.from(
      product.toMap(),
    );

    map['shopId'] = shopId;

    return db.insert(
      'products',
      map,
    );
  }

  Future<int> updateProduct(Product product) async {
    if (product.id == null) {
      throw Exception(
        'Product ID is required for update.',
      );
    }

    final db = await _db.database;
    final shopId = _requireShopId();

    final map = Map<String, dynamic>.from(
      product.toMap(),
    );

    map['shopId'] = shopId;

    return db.update(
      'products',
      map,
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        product.id,
        shopId,
      ],
    );
  }

  Future<int> deleteProduct(int id) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    return db.delete(
      'products',
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
    );
  }

  Future<List<Product>> searchProducts(
      String query,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final value = query.trim();

    if (value.isEmpty) {
      return getProducts();
    }

    final result = await db.query(
      'products',
      where: '''
        shopId = ?
        AND (
          name LIKE ?
          OR department LIKE ?
          OR hsn LIKE ?
        )
      ''',
      whereArgs: [
        shopId,
        '%$value%',
        '%$value%',
        '%$value%',
      ],
      orderBy: 'id DESC',
    );

    return result.map(Product.fromMap).toList();
  }

  // ============================================================
  // CLOUD → LOCAL PRODUCT
  // ============================================================

  Future<int> upsertCloudProduct(
      Map<String, dynamic> data,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final cloudId = data['cloudId']?.toString();

    if (cloudId == null || cloudId.isEmpty) {
      throw Exception(
        'Cloud product is missing cloudId.',
      );
    }

    // ----------------------------------------------------------
    // 1. MATCH BY CLOUD ID + SHOP ID
    // ----------------------------------------------------------

    final byCloudId = await db.query(
      'products',
      where: 'cloudId = ? AND shopId = ?',
      whereArgs: [
        cloudId,
        shopId,
      ],
      limit: 1,
    );

    if (byCloudId.isNotEmpty) {
      final localId = byCloudId.first['id'] as int;

      await db.update(
        'products',
        {
          'name': data['name'],
          'categoryId': _toInt(
            data['categoryId'],
          ),
          'brandId': _toNullableInt(
            data['brandId'],
          ),
          'department': data['department'],
          'hsn': data['hsn'],
          'gst': _toDouble(
            data['gst'],
          ),
          'description': data['description'],
          'createdAt': data['createdAt'],
          'updatedAt': data['updatedAt'],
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

    // ----------------------------------------------------------
    // 2. SAME DEVICE FALLBACK
    // ----------------------------------------------------------

    final sourceId = int.tryParse(cloudId);

    if (sourceId != null) {
      final byLocalId = await db.query(
        'products',
        where: 'id = ? AND shopId = ?',
        whereArgs: [
          sourceId,
          shopId,
        ],
        limit: 1,
      );

      if (byLocalId.isNotEmpty) {
        final localName = byLocalId.first['name']
            ?.toString()
            .trim();

        final cloudName = data['name']
            ?.toString()
            .trim();

        if (localName != null &&
            cloudName != null &&
            localName.isNotEmpty &&
            localName == cloudName) {
          await db.update(
            'products',
            {
              'name': data['name'],
              'categoryId': _toInt(
                data['categoryId'],
              ),
              'brandId': _toNullableInt(
                data['brandId'],
              ),
              'department': data['department'],
              'hsn': data['hsn'],
              'gst': _toDouble(
                data['gst'],
              ),
              'description': data['description'],
              'createdAt': data['createdAt'],
              'updatedAt': data['updatedAt'],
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

    // ----------------------------------------------------------
    // 3. INSERT NEW PRODUCT
    // ----------------------------------------------------------

    return db.insert(
      'products',
      {
        'name': data['name'],
        'categoryId': _toInt(
          data['categoryId'],
        ),
        'brandId': _toNullableInt(
          data['brandId'],
        ),
        'department': data['department'],
        'hsn': data['hsn'],
        'gst': _toDouble(
          data['gst'],
        ),
        'description': data['description'],
        'createdAt': data['createdAt'],
        'updatedAt': data['updatedAt'],
        'cloudId': cloudId,
        'shopId': shopId,
      },
    );
  }

  // ============================================================
  // VARIANTS
  // ============================================================

  Future<List<ProductVariant>> getVariants(
      int productId,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final result = await db.query(
      'product_variants',
      where: 'productId = ? AND shopId = ?',
      whereArgs: [
        productId,
        shopId,
      ],
      orderBy: 'id DESC',
    );

    return result
        .map(ProductVariant.fromMap)
        .toList();
  }

  Future<ProductVariant?> getVariantById(
      int id,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final result = await db.query(
      'product_variants',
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

    return ProductVariant.fromMap(
      result.first,
    );
  }

  // ============================================================
  // INSERT VARIANT
  // ============================================================

  Future<int> insertVariant(
      ProductVariant variant,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final map = Map<String, dynamic>.from(
      variant.toMap(),
    );

    final sku =
        map['sku']?.toString().trim() ?? '';

    final barcode =
        map['barcode']?.toString().trim() ?? '';

    // ----------------------------------------------------------
    // VALIDATION
    // ----------------------------------------------------------

    if (sku.isEmpty) {
      throw Exception(
        'SKU is required.',
      );
    }

    if (barcode.isEmpty) {
      throw Exception(
        'Barcode is required.',
      );
    }

    // ----------------------------------------------------------
    // CHECK DUPLICATE BARCODE
    // ----------------------------------------------------------

    final existingBarcode = await db.query(
      'product_variants',
      columns: [
        'id',
        'productId',
        'sku',
        'barcode',
      ],
      where: 'barcode = ? AND shopId = ?',
      whereArgs: [
        barcode,
        shopId,
      ],
      limit: 1,
    );

    if (existingBarcode.isNotEmpty) {
      final existingId =
      existingBarcode.first['id'];

      final existingProductId =
      existingBarcode.first['productId'];

      throw Exception(
        'Barcode already exists.\n'
            'Barcode: $barcode\n'
            'Variant ID: $existingId\n'
            'Product ID: $existingProductId',
      );
    }

    // ----------------------------------------------------------
    // CHECK DUPLICATE SKU
    // ----------------------------------------------------------

    final existingSku = await db.query(
      'product_variants',
      columns: [
        'id',
        'productId',
        'sku',
        'barcode',
      ],
      where: 'sku = ? AND shopId = ?',
      whereArgs: [
        sku,
        shopId,
      ],
      limit: 1,
    );

    if (existingSku.isNotEmpty) {
      final existingId =
      existingSku.first['id'];

      final existingProductId =
      existingSku.first['productId'];

      throw Exception(
        'SKU already exists.\n'
            'SKU: $sku\n'
            'Variant ID: $existingId\n'
            'Product ID: $existingProductId',
      );
    }

    // ----------------------------------------------------------
    // PREPARE DATA
    // ----------------------------------------------------------

    map['sku'] = sku;
    map['barcode'] = barcode;

    map['isActive'] =
    _toBool(
      map['isActive'],
    )
        ? 1
        : 0;

    map['shopId'] = shopId;

    // createdAt is NOT NULL
    map['createdAt'] =
        DateTime.now().toIso8601String();

    // ----------------------------------------------------------
    // INSERT
    // ----------------------------------------------------------

    try {
      final id = await db.insert(
        'product_variants',
        map,
      );

      print(
        '======================================',
      );
      print('VARIANT INSERT SUCCESS');
      print('Local Variant ID: $id');
      print(
        'Product ID: ${variant.productId}',
      );
      print('SKU: $sku');
      print('Barcode: $barcode');
      print(
        '======================================',
      );

      return id;
    } catch (e) {
      print(
        '======================================',
      );
      print('VARIANT INSERT FAILED');
      print(e);
      print(
        '======================================',
      );

      rethrow;
    }
  }

  // ============================================================
  // UPDATE VARIANT
  // ============================================================

  Future<int> updateVariant(
      ProductVariant variant,
      ) async {
    if (variant.id == null) {
      throw Exception(
        'Variant ID is required for update.',
      );
    }

    final db = await _db.database;
    final shopId = _requireShopId();

    final map = Map<String, dynamic>.from(
      variant.toMap(),
    );

    final sku =
        map['sku']?.toString().trim() ?? '';

    final barcode =
        map['barcode']?.toString().trim() ?? '';

    // ----------------------------------------------------------
    // CHECK DUPLICATE BARCODE
    // EXCLUDE CURRENT VARIANT
    // ----------------------------------------------------------

    if (barcode.isNotEmpty) {
      final existingBarcode = await db.query(
        'product_variants',
        columns: ['id'],
        where:
        'barcode = ? AND shopId = ? AND id != ?',
        whereArgs: [
          barcode,
          shopId,
          variant.id,
        ],
        limit: 1,
      );

      if (existingBarcode.isNotEmpty) {
        throw Exception(
          'Barcode already exists in another variant.\n'
              'Barcode: $barcode',
        );
      }
    }

    // ----------------------------------------------------------
    // CHECK DUPLICATE SKU
    // EXCLUDE CURRENT VARIANT
    // ----------------------------------------------------------

    if (sku.isNotEmpty) {
      final existingSku = await db.query(
        'product_variants',
        columns: ['id'],
        where:
        'sku = ? AND shopId = ? AND id != ?',
        whereArgs: [
          sku,
          shopId,
          variant.id,
        ],
        limit: 1,
      );

      if (existingSku.isNotEmpty) {
        throw Exception(
          'SKU already exists in another variant.\n'
              'SKU: $sku',
        );
      }
    }

    map['sku'] = sku;
    map['barcode'] = barcode;

    map['isActive'] =
    _toBool(
      map['isActive'],
    )
        ? 1
        : 0;

    map['shopId'] = shopId;

    return db.update(
      'product_variants',
      map,
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        variant.id,
        shopId,
      ],
    );
  }

  // ============================================================
  // DELETE VARIANT
  // ============================================================

  Future<int> deleteVariant(
      int id,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    return db.delete(
      'product_variants',
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        id,
        shopId,
      ],
    );
  }

  // ============================================================
  // VARIANT SEARCH
  // ============================================================

  Future<ProductVariant?> getVariantByBarcode(
      String barcode,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final value = barcode.trim();

    if (value.isEmpty) {
      return null;
    }

    final result = await db.query(
      'product_variants',
      where: 'barcode = ? AND shopId = ?',
      whereArgs: [
        value,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return ProductVariant.fromMap(
      result.first,
    );
  }

  Future<ProductVariant?> getVariantBySku(
      String sku,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final value = sku.trim();

    if (value.isEmpty) {
      return null;
    }

    final result = await db.query(
      'product_variants',
      where: 'sku = ? AND shopId = ?',
      whereArgs: [
        value,
        shopId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return ProductVariant.fromMap(
      result.first,
    );
  }

  Future<ProductVariant?>
  searchVariantBySkuOrBarcode(
      String query,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final value = query.trim();

    if (value.isEmpty) {
      return null;
    }

    final result = await db.query(
      'product_variants',
      where: '''
        shopId = ?
        AND (
          sku = ?
          OR barcode = ?
        )
      ''',
      whereArgs: [
        shopId,
        value,
        value,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return ProductVariant.fromMap(
      result.first,
    );
  }

  // ============================================================
  // CLOUD → LOCAL VARIANT
  // ============================================================

  Future<int> upsertCloudVariant(
      Map<String, dynamic> data, {
        required int localProductId,
      }) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final cloudId =
    data['cloudId']?.toString();

    if (cloudId == null || cloudId.isEmpty) {
      throw Exception(
        'Cloud variant is missing cloudId.',
      );
    }

    final isActive =
    _toBool(
      data['isActive'],
    )
        ? 1
        : 0;

    // ----------------------------------------------------------
    // 1. MATCH BY CLOUD ID + SHOP ID
    // ----------------------------------------------------------

    final byCloudId = await db.query(
      'product_variants',
      where: 'cloudId = ? AND shopId = ?',
      whereArgs: [
        cloudId,
        shopId,
      ],
      limit: 1,
    );

    if (byCloudId.isNotEmpty) {
      final localId =
      byCloudId.first['id'] as int;

      await db.update(
        'product_variants',
        {
          'productId': localProductId,
          'sku': data['sku'],
          'barcode': data['barcode'],
          'color': data['color'],
          'size': data['size'],
          'purchasePrice': _toDouble(
            data['purchasePrice'],
          ),
          'sellingPrice': _toDouble(
            data['sellingPrice'],
          ),
          'stock': _toDouble(
            data['stock'],
          ),
          'image': data['image'],
          'isActive': isActive,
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

    // Local data may already contain this variant under another cloud ID.
    // Reuse it by barcode/SKU within the mapped parent product to avoid
    // violating the database's unique barcode and SKU constraints.
    final barcode = data['barcode']?.toString().trim() ?? '';
    final sku = data['sku']?.toString().trim() ?? '';
    for (final identity in [
      if (barcode.isNotEmpty) {'barcode': barcode},
      if (sku.isNotEmpty) {'sku': sku},
    ]) {
      final field = identity.keys.first;
      final value = identity.values.first;
      final matchingVariants = await db.query(
        'product_variants',
        where: '$field = ? AND shopId = ?',
        whereArgs: [value, shopId],
        limit: 1,
      );
      if (matchingVariants.isNotEmpty) {
        final localId = matchingVariants.first['id'] as int;
        await db.update(
          'product_variants',
          {
            'productId': localProductId,
            'sku': data['sku'],
            'barcode': data['barcode'],
            'color': data['color'],
            'size': data['size'],
            'purchasePrice': _toDouble(data['purchasePrice']),
            'sellingPrice': _toDouble(data['sellingPrice']),
            'stock': _toDouble(data['stock']),
            'image': data['image'],
            'isActive': isActive,
            'cloudId': cloudId,
            'shopId': shopId,
          },
          where: 'id = ? AND shopId = ?',
          whereArgs: [localId, shopId],
        );
        return localId;
      }
    }

    // ----------------------------------------------------------
    // 2. SAME DEVICE FALLBACK
    // ----------------------------------------------------------

    final sourceId =
    int.tryParse(cloudId);

    if (sourceId != null) {
      final byLocalId = await db.query(
        'product_variants',
        where: 'id = ? AND shopId = ?',
        whereArgs: [
          sourceId,
          shopId,
        ],
        limit: 1,
      );

      if (byLocalId.isNotEmpty) {
        final localSku =
        byLocalId.first['sku']
            ?.toString()
            .trim();

        final cloudSku =
        data['sku']
            ?.toString()
            .trim();

        final localBarcode =
        byLocalId.first['barcode']
            ?.toString()
            .trim();

        final cloudBarcode =
        data['barcode']
            ?.toString()
            .trim();

        final skuMatches =
            cloudSku != null &&
                cloudSku.isNotEmpty &&
                localSku == cloudSku;

        final barcodeMatches =
            cloudBarcode != null &&
                cloudBarcode.isNotEmpty &&
                localBarcode ==
                    cloudBarcode;

        if (skuMatches ||
            barcodeMatches) {
          await db.update(
            'product_variants',
            {
              'productId':
              localProductId,
              'sku': data['sku'],
              'barcode':
              data['barcode'],
              'color': data['color'],
              'size': data['size'],
              'purchasePrice':
              _toDouble(
                data['purchasePrice'],
              ),
              'sellingPrice':
              _toDouble(
                data['sellingPrice'],
              ),
              'stock': _toDouble(
                data['stock'],
              ),
              'image': data['image'],
              'isActive':
              isActive,
              'cloudId':
              cloudId,
              'shopId': shopId,
            },
            where:
            'id = ? AND shopId = ?',
            whereArgs: [
              sourceId,
              shopId,
            ],
          );

          return sourceId;
        }
      }
    }

    // ----------------------------------------------------------
    // 3. INSERT NEW VARIANT
    // ----------------------------------------------------------

    return db.insert(
      'product_variants',
      {
        'productId':
        localProductId,
        'sku': data['sku'],
        'barcode':
        data['barcode'],
        'color':
        data['color'],
        'size':
        data['size'],
        'purchasePrice':
        _toDouble(
          data['purchasePrice'],
        ),
        'sellingPrice':
        _toDouble(
          data['sellingPrice'],
        ),
        'stock':
        _toDouble(
          data['stock'],
        ),
        'image':
        data['image'],
        'isActive':
        isActive,
        'cloudId':
        cloudId,
        'shopId':
        shopId,
        'createdAt':
        data['createdAt'] ??
            DateTime.now()
                .toIso8601String(),
      },
    );
  }

  // ============================================================
  // STOCK
  // ============================================================

  Future<int> updateVariantStock(
      int variantId,
      num stock,
      ) async {
    final db = await _db.database;
    final shopId = _requireShopId();

    return db.update(
      'product_variants',
      {
        'stock': stock.toDouble(),
      },
      where: 'id = ? AND shopId = ?',
      whereArgs: [
        variantId,
        shopId,
      ],
    );
  }

  Future<int> increaseVariantStock(
      int variantId,
      double quantity,
      ) async {
    final variant =
    await getVariantById(
      variantId,
    );

    if (variant == null) {
      throw Exception(
        'Variant not found: $variantId',
      );
    }

    return updateVariantStock(
      variantId,
      variant.stock + quantity,
    );
  }

  Future<int> decreaseVariantStock(
      int variantId,
      double quantity,
      ) async {
    final variant =
    await getVariantById(
      variantId,
    );

    if (variant == null) {
      throw Exception(
        'Variant not found: $variantId',
      );
    }

    final newStock =
        variant.stock - quantity;

    return updateVariantStock(
      variantId,
      newStock < 0 ? 0 : newStock,
    );
  }

  // ============================================================
  // LEGACY PRODUCT MIGRATION
  // ============================================================

  Future<int>
  migrateLegacyProductsToCurrentShop() async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final result = await db.update(
      'products',
      {
        'shopId': shopId,
      },
      where:
      'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );

    return result;
  }

  // ============================================================
  // LEGACY VARIANT MIGRATION
  // ============================================================

  Future<int>
  migrateLegacyVariantsToCurrentShop() async {
    final db = await _db.database;
    final shopId = _requireShopId();

    final result = await db.update(
      'product_variants',
      {
        'shopId': shopId,
      },
      where:
      'shopId IS NULL OR TRIM(shopId) = ?',
      whereArgs: [''],
    );

    return result;
  }

  // ============================================================
  // LEGACY DATA MIGRATION
  // ============================================================

  Future<Map<String, int>>
  migrateLegacyProductDataToCurrentShop() async {
    final products =
    await migrateLegacyProductsToCurrentShop();

    final variants =
    await migrateLegacyVariantsToCurrentShop();

    return {
      'products': products,
      'variants': variants,
    };
  }

  // ============================================================
  // HELPERS
  // ============================================================

  int _toInt(dynamic value) {
    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value?.toString() ?? '',
    ) ??
        0;
  }

  int? _toNullableInt(dynamic value) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    return int.tryParse(
      value.toString(),
    );
  }

  double _toDouble(dynamic value) {
    if (value is double) {
      return value;
    }

    if (value is num) {
      return value.toDouble();
    }

    return double.tryParse(
      value?.toString() ?? '',
    ) ??
        0.0;
  }

  bool _toBool(dynamic value) {
    if (value is bool) {
      return value;
    }

    if (value is num) {
      return value != 0;
    }

    final text = value
        ?.toString()
        .toLowerCase()
        .trim();

    return text == 'true' ||
        text == '1' ||
        text == 'yes';
  }
}
