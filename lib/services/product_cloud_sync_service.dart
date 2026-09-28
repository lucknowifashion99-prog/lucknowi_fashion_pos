import 'package:flutter/foundation.dart';

import '../models/product.dart';
import '../repositories/product_repository.dart';
import 'shop_context_service.dart';
import 'windows_firestore_rest_service.dart';

class ProductCloudSyncService {
  ProductCloudSyncService._();

  static final ProductCloudSyncService instance =
  ProductCloudSyncService._();

  final ProductRepository _productRepository =
  ProductRepository();

  final WindowsFirestoreRestService _firestore =
      WindowsFirestoreRestService.instance;

  // =========================================================
  // GET CURRENT SHOP ID
  // =========================================================

  Future<String?> _getShopId() async {
    try {
      // -------------------------------------------------------
      // FIRST: GLOBAL SHOP CONTEXT
      // -------------------------------------------------------

      final contextShopId =
          ShopContextService.instance.shopId;

      if (contextShopId != null &&
          contextShopId.trim().isNotEmpty) {
        return contextShopId.trim();
      }

      // -------------------------------------------------------
      // FALLBACK: WINDOWS FIRESTORE USER DOCUMENT
      // -------------------------------------------------------

      final uid =
          _firestore.currentUid;

      if (uid == null || uid.isEmpty) {
        debugPrint(
          'Product Cloud Sync: Firebase UID missing.',
        );

        return null;
      }

      final userDocument =
      await _firestore.getCurrentUserDocument();

      final fields =
          userDocument['fields']
          as Map<String, dynamic>? ??
              {};

      final shopId =
      _readStringField(
        fields,
        'shopId',
      );

      if (shopId == null ||
          shopId.trim().isEmpty) {
        debugPrint(
          'Product Cloud Sync: Shop ID missing.',
        );

        return null;
      }

      final cleanShopId =
      shopId.trim();

      // Save it into global context.
      ShopContextService.instance
          .setShop(cleanShopId);

      return cleanShopId;
    } catch (e) {
      debugPrint(
        'Product Cloud Sync: Shop ID error: $e',
      );

      return null;
    }
  }

  // =========================================================
  // SYNC ONE PRODUCT
  // =========================================================

  Future<bool> syncProduct(
      Product product,
      ) async {
    try {
      if (product.id == null) {
        debugPrint(
          'Product Cloud Sync: Product ID missing.',
        );

        return false;
      }

      final shopId =
      await _getShopId();

      if (shopId == null ||
          shopId.isEmpty) {
        debugPrint(
          'Product Cloud Sync: Cannot sync '
              'without Shop ID.',
        );

        return false;
      }

      final productId =
      product.id!.toString();

      // -------------------------------------------------------
      // SHOP-SCOPED FIRESTORE PATH
      // -------------------------------------------------------

      final path =
          'shops/$shopId/products/$productId';

      final fields =
      _productToFirestoreFields(
        product,
      );

      await _firestore.setDocument(
        path: path,
        fields: fields,
      );

      debugPrint(
        '======================================',
      );

      debugPrint(
        'PRODUCT CLOUD SYNC SUCCESS',
      );

      debugPrint(
        'Shop ID: $shopId',
      );

      debugPrint(
        'Product ID: $productId',
      );

      debugPrint(
        'Path: $path',
      );

      debugPrint(
        '======================================',
      );

      return true;
    } catch (e) {
      debugPrint(
        'Product Cloud Sync error: $e',
      );

      return false;
    }
  }

  // =========================================================
  // LEGACY LOCAL DATA → CLOUD
  // =========================================================

  Future<ProductCloudSyncResult>
  migrateLegacyProductsToCloud() async {
    int success = 0;
    int failed = 0;

    try {
      final shopId = await _getShopId();

      if (shopId == null ||
          shopId.isEmpty) {
        debugPrint(
          'Legacy migration failed: Shop ID unavailable.',
        );

        return const ProductCloudSyncResult(
          total: 0,
          success: 0,
          failed: 0,
        );
      }

      // -------------------------------------------------------
      // ASSIGN CURRENT SHOP ID TO OLD PRODUCTS / VARIANTS
      // -------------------------------------------------------

      final migration =
      await _productRepository
          .migrateLegacyProductDataToCurrentShop();

      debugPrint(
        '======================================',
      );

      debugPrint(
        'LEGACY PRODUCT MIGRATION',
      );

      debugPrint(
        'Shop ID: $shopId',
      );

      debugPrint(
        'Legacy products migrated: '
            '${migration['products']}',
      );

      debugPrint(
        'Legacy variants migrated: '
            '${migration['variants']}',
      );

      debugPrint(
        '======================================',
      );

      // -------------------------------------------------------
      // GET ALL NOW SHOP-SCOPED PRODUCTS
      // -------------------------------------------------------

      final products =
      await _productRepository.getAllProducts();

      for (final product in products) {
        try {
          if (product.id == null) {
            failed++;
            continue;
          }

          final saved =
          await syncProduct(product);

          if (saved) {
            success++;
          } else {
            failed++;
          }
        } catch (e) {
          failed++;

          debugPrint(
            'Legacy product upload error: $e',
          );
        }
      }

      return ProductCloudSyncResult(
        total: products.length,
        success: success,
        failed: failed,
      );
    } catch (e) {
      debugPrint(
        'Legacy product migration error: $e',
      );

      return ProductCloudSyncResult(
        total: success + failed,
        success: success,
        failed: failed + 1,
      );
    }
  }

  // =========================================================
  // SYNC ALL LOCAL PRODUCTS
  // =========================================================

  Future<ProductCloudSyncResult>
  syncAllProducts() async {
    int success = 0;
    int failed = 0;

    try {
      final shopId =
      await _getShopId();

      if (shopId == null ||
          shopId.isEmpty) {
        debugPrint(
          'Product Cloud Sync: '
              'Shop ID unavailable.',
        );

        return const ProductCloudSyncResult(
          total: 0,
          success: 0,
          failed: 0,
        );
      }

      final products =
      await _productRepository
          .getAllProducts();

      debugPrint(
        '======================================',
      );

      debugPrint(
        'PRODUCT CLOUD SYNC STARTED',
      );

      debugPrint(
        'Shop ID: $shopId',
      );

      debugPrint(
        'Local products: ${products.length}',
      );

      debugPrint(
        '======================================',
      );

      for (final product in products) {
        final synced =
        await syncProduct(product);

        if (synced) {
          success++;
        } else {
          failed++;
        }
      }

      debugPrint(
        '======================================',
      );

      debugPrint(
        'PRODUCT CLOUD SYNC FINISHED',
      );

      debugPrint(
        'Shop ID: $shopId',
      );

      debugPrint(
        'Success: $success',
      );

      debugPrint(
        'Failed: $failed',
      );

      debugPrint(
        '======================================',
      );

      return ProductCloudSyncResult(
        total: products.length,
        success: success,
        failed: failed,
      );
    } catch (e) {
      debugPrint(
        'Product Cloud Sync All error: $e',
      );

      return ProductCloudSyncResult(
        total: success + failed,
        success: success,
        failed: failed + 1,
      );
    }
  }

  // =========================================================
  // FIRESTORE PRODUCT FIELDS
  // =========================================================

  Map<String, dynamic>
  _productToFirestoreFields(
      Product product,
      ) {
    final fields =
    <String, dynamic>{
      // -----------------------------------------------------
      // LOCAL SQLITE ID
      // -----------------------------------------------------

      'localId': {
        'integerValue':
        product.id,
      },

      // -----------------------------------------------------
      // PRODUCT NAME
      // -----------------------------------------------------

      'name': {
        'stringValue':
        product.name,
      },

      // -----------------------------------------------------
      // CATEGORY
      // -----------------------------------------------------

      'categoryId': {
        'integerValue':
        product.categoryId,
      },

      // -----------------------------------------------------
      // BRAND
      // -----------------------------------------------------

      'brandId':
      product.brandId == null
          ? {
        'nullValue': null,
      }
          : {
        'integerValue':
        product.brandId,
      },

      // -----------------------------------------------------
      // DEPARTMENT
      // -----------------------------------------------------

      'department':
      product.department == null
          ? {
        'nullValue': null,
      }
          : {
        'stringValue':
        product.department,
      },

      // -----------------------------------------------------
      // HSN
      // -----------------------------------------------------

      'hsn':
      product.hsn == null
          ? {
        'nullValue': null,
      }
          : {
        'stringValue':
        product.hsn,
      },

      // -----------------------------------------------------
      // GST
      // -----------------------------------------------------

      'gst': {
        'doubleValue':
        product.gst,
      },

      // -----------------------------------------------------
      // DESCRIPTION
      // -----------------------------------------------------

      'description':
      product.description == null
          ? {
        'nullValue': null,
      }
          : {
        'stringValue':
        product.description,
      },

      // -----------------------------------------------------
      // CREATED AT
      // -----------------------------------------------------

      'createdAt': {
        'stringValue':
        product.createdAt,
      },

      // -----------------------------------------------------
      // UPDATED AT
      // -----------------------------------------------------

      'updatedAt': {
        'stringValue':
        product.updatedAt,
      },

      // -----------------------------------------------------
      // SYNC METADATA
      // -----------------------------------------------------

      'syncSource': {
        'stringValue':
        'lucknowi_fashion_pos',
      },

      'syncedAt': {
        'timestampValue':
        DateTime.now()
            .toUtc()
            .toIso8601String(),
      },

      // -----------------------------------------------------
      // SHOP ID
      // -----------------------------------------------------

      'shopId': {
        'stringValue':
        ShopContextService.instance
            .requireShopId(),
      },
    };

    return fields;
  }

  // =========================================================
  // READ STRING FIELD
  // =========================================================

  String? _readStringField(
      Map<String, dynamic> fields,
      String key,
      ) {
    final field =
    fields[key];

    if (field
    is Map<String, dynamic>) {
      return field['stringValue']
          ?.toString();
    }

    return null;
  }
}

// ===========================================================
// SYNC RESULT
// ===========================================================

class ProductCloudSyncResult {
  final int total;
  final int success;
  final int failed;

  const ProductCloudSyncResult({
    required this.total,
    required this.success,
    required this.failed,
  });

  bool get isSuccessful =>
      failed == 0;

  @override
  String toString() {
    return 'ProductCloudSyncResult('
        'total: $total, '
        'success: $success, '
        'failed: $failed'
        ')';
  }
}