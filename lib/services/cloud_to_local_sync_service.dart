import 'package:flutter/foundation.dart';

import '../repositories/brand_repository.dart';
import '../repositories/category_repository.dart';
import '../repositories/product_repository.dart';
import 'cloud_product_service.dart';
import 'cloud_master_service.dart';
import 'shop_context_service.dart';

class CloudToLocalSyncResult {
  final int productsTotal;
  final int productsSuccess;
  final int productsFailed;

  final int variantsTotal;
  final int variantsSuccess;
  final int variantsFailed;

  final List<String> errors;

  const CloudToLocalSyncResult({
    required this.productsTotal,
    required this.productsSuccess,
    required this.productsFailed,
    required this.variantsTotal,
    required this.variantsSuccess,
    required this.variantsFailed,
    required this.errors,
  });

  bool get isSuccess =>
      productsFailed == 0 && variantsFailed == 0;

  int get totalSuccess =>
      productsSuccess + variantsSuccess;

  int get totalFailed =>
      productsFailed + variantsFailed;
}

class CloudToLocalSyncService {
  CloudToLocalSyncService._();

  static final CloudToLocalSyncService instance =
  CloudToLocalSyncService._();

  final ProductRepository _repository =
  ProductRepository();

  final CategoryRepository _categoryRepository =
  CategoryRepository();

  final BrandRepository _brandRepository =
  BrandRepository();

  final CloudProductService _cloudService =
      CloudProductService.instance;

  final ShopContextService _shopContext =
      ShopContextService.instance;

  // =========================================================
  // CLOUD → LOCAL SYNC
  // =========================================================

  Future<CloudToLocalSyncResult>
  syncProductsAndVariants() async {
    int productsTotal = 0;
    int productsSuccess = 0;
    int productsFailed = 0;

    int variantsTotal = 0;
    int variantsSuccess = 0;
    int variantsFailed = 0;

    final List<String> errors = [];

    // =======================================================
    // SHOP VALIDATION
    // =======================================================

    final shopId = _shopContext.shopId;

    if (shopId == null || shopId.trim().isEmpty) {
      throw StateError(
        'Cannot sync products. '
            'No shop is currently logged in.',
      );
    }

    final currentShopId = shopId.trim();

    debugPrint(
      '================================================',
    );

    debugPrint(
      '☁️ CLOUD → LOCAL PRODUCT SYNC START',
    );

    debugPrint(
      '🏪 Shop ID: $currentShopId',
    );

    debugPrint(
      '================================================',
    );

    // =======================================================
    // CLOUD PRODUCT ID → LOCAL PRODUCT ID
    // =======================================================

    final Map<int, int> cloudProductToLocalProduct = {};

    // =======================================================
    // CLOUD CATEGORY ID → LOCAL CATEGORY ID
    // =======================================================

    final Map<String, int> cloudCategoryToLocalCategory = {};

    // =======================================================
    // CLOUD BRAND ID → LOCAL BRAND ID
    // =======================================================

    final Map<String, int> cloudBrandToLocalBrand = {};
    final Map<String, String> cloudBrandNames = {};

    // =======================================================
    // PRODUCTS
    // =======================================================

    try {
      final cloudBrands = await CloudMasterService.instance.getCloudBrands();
      for (final cloudBrand in cloudBrands) {
        final cloudId = _extractId(cloudBrand);
        final name = cloudBrand['name']?.toString().trim() ?? '';
        if (cloudId != null && name.isNotEmpty) {
          cloudBrandNames[cloudId.toString()] = name;
        }
      }

      final cloudProducts =
      await _cloudService.getCloudProducts();

      productsTotal = cloudProducts.length;

      debugPrint(
        '☁️ Cloud Products Found: $productsTotal',
      );

      // =====================================================
      // FIRST:
      // Build category mapping
      // =====================================================

      for (final cloudProduct in cloudProducts) {
        final rawCategoryId =
        cloudProduct['categoryId'];

        if (rawCategoryId == null) {
          continue;
        }

        final categoryCloudId =
        rawCategoryId.toString().trim();

        if (categoryCloudId.isEmpty) {
          continue;
        }

        if (cloudCategoryToLocalCategory
            .containsKey(categoryCloudId)) {
          continue;
        }

        try {
          final localCategoryId =
          await _categoryRepository.getIdByCloudId(
            categoryCloudId,
          );

          if (localCategoryId != null) {
            cloudCategoryToLocalCategory[
            categoryCloudId] = localCategoryId;

            debugPrint(
              '🔗 Category mapped '
                  'Cloud:$categoryCloudId '
                  '→ Local:$localCategoryId',
            );
          } else {
            debugPrint(
              '⚠️ Category mapping not found '
                  'for Cloud:$categoryCloudId',
            );
          }
        } catch (e) {
          debugPrint(
            '⚠️ Category mapping failed '
                'for Cloud:$categoryCloudId → $e',
          );
        }
      }

      // =====================================================
      // Build brand mapping
      // =====================================================

      for (final cloudProduct in cloudProducts) {
        final rawBrandId =
        cloudProduct['brandId'];

        if (rawBrandId == null) {
          continue;
        }

        final brandCloudId =
        rawBrandId.toString().trim();

        if (brandCloudId.isEmpty) {
          continue;
        }

        if (cloudBrandToLocalBrand
            .containsKey(brandCloudId)) {
          continue;
        }

        try {
          final localBrandId =
          await _brandRepository.getIdByCloudId(
            brandCloudId,
          );

          final resolvedBrandId = localBrandId ??
              await _brandRepository.getIdByName(
                cloudBrandNames[brandCloudId] ?? '',
              );

          if (resolvedBrandId != null) {
            cloudBrandToLocalBrand[
            brandCloudId] = resolvedBrandId;

            debugPrint(
              '🔗 Brand mapped '
                  'Cloud:$brandCloudId '
                  '→ Local:$resolvedBrandId',
            );
          } else {
            debugPrint(
              '⚠️ Brand mapping not found '
                  'for Cloud:$brandCloudId',
            );
          }
        } catch (e) {
          debugPrint(
            '⚠️ Brand mapping failed '
                'for Cloud:$brandCloudId → $e',
          );
        }
      }

      // =====================================================
      // NOW SYNC PRODUCTS
      // =====================================================

      for (final cloudProduct in cloudProducts) {
        try {
          // -------------------------------------------------
          // SECURITY
          // -------------------------------------------------

          final cloudShopId =
          cloudProduct['shopId']
              ?.toString()
              .trim();

          if (cloudShopId != null &&
              cloudShopId.isNotEmpty &&
              cloudShopId != currentShopId) {
            debugPrint(
              '⚠️ Ignoring product from '
                  'different shop: $cloudShopId',
            );

            continue;
          }

          // -------------------------------------------------
          // CLOUD PRODUCT ID
          // -------------------------------------------------

          final cloudId =
          _extractId(cloudProduct);

          if (cloudId == null) {
            throw Exception(
              'Product cloudId/localId missing.',
            );
          }

          // -------------------------------------------------
          // CATEGORY MAPPING
          // -------------------------------------------------

          int? localCategoryId;

          final rawCategoryId =
          cloudProduct['categoryId'];

          if (rawCategoryId != null) {
            final categoryCloudId =
            rawCategoryId.toString().trim();

            if (categoryCloudId.isNotEmpty) {
              localCategoryId =
              cloudCategoryToLocalCategory[
              categoryCloudId];

              // If mapping wasn't already found,
              // try database one more time.
              if (localCategoryId == null) {
                localCategoryId =
                await _categoryRepository
                    .getIdByCloudId(
                  categoryCloudId,
                );

                if (localCategoryId != null) {
                  cloudCategoryToLocalCategory[
                  categoryCloudId] =
                      localCategoryId;
                }
              }

              if (localCategoryId == null) {
                throw Exception(
                  'Local category not found for '
                      'cloud category $categoryCloudId.',
                );
              }
            }
          }

          // -------------------------------------------------
          // BRAND MAPPING
          // -------------------------------------------------

          int? localBrandId;

          final rawBrandId =
          cloudProduct['brandId'];

          if (rawBrandId != null) {
            final brandCloudId =
            rawBrandId.toString().trim();

            if (brandCloudId.isNotEmpty) {
              localBrandId =
              cloudBrandToLocalBrand[
              brandCloudId];

              // If mapping wasn't already found,
              // try database one more time.
              if (localBrandId == null) {
                localBrandId =
                await _brandRepository
                    .getIdByCloudId(
                  brandCloudId,
                );

                localBrandId ??= await _brandRepository.getIdByName(
                  cloudBrandNames[brandCloudId] ?? '',
                );

                if (localBrandId != null) {
                  cloudBrandToLocalBrand[
                  brandCloudId] =
                      localBrandId;
                }
              }

              if (localBrandId == null) {
                throw Exception(
                  'Local brand not found for '
                      'cloud brand $brandCloudId.',
                );
              }
            }
          }

          // -------------------------------------------------
          // FORCE CURRENT SHOP
          // -------------------------------------------------

          final productData =
          <String, dynamic>{
            ...cloudProduct,

            'cloudId':
            cloudId.toString(),

            'shopId':
            currentShopId,

            // IMPORTANT:
            // These MUST be LOCAL SQLite IDs.
            'categoryId':
            localCategoryId,

            'brandId':
            localBrandId,
          };

          debugPrint(
            '📦 Product mapping '
                'Cloud:$cloudId '
                'Category:$rawCategoryId→$localCategoryId '
                'Brand:$rawBrandId→$localBrandId',
          );

          // -------------------------------------------------
          // UPSERT LOCAL PRODUCT
          // -------------------------------------------------

          final localId =
          await _repository.upsertCloudProduct(
            productData,
          );

          // -------------------------------------------------
          // SAVE PRODUCT MAPPING
          // -------------------------------------------------

          cloudProductToLocalProduct[
          cloudId] =
              localId;

          productsSuccess++;

          debugPrint(
            '✅ Product synced '
                'Cloud:$cloudId '
                '→ Local:$localId '
                'Shop:$currentShopId',
          );
        } catch (e) {
          productsFailed++;

          final message =
              'Product sync failed: $e';

          errors.add(message);

          debugPrint(
            '❌ $message',
          );
        }
      }
    } catch (e) {
      debugPrint(
        '❌ Cloud Product Download Failed: $e',
      );

      errors.add(
        'Cloud product download failed: $e',
      );
    }

    // =======================================================
    // VARIANTS
    // =======================================================

    try {
      final cloudVariants =
      await _cloudService.getCloudVariants();

      variantsTotal =
          cloudVariants.length;

      debugPrint(
        '☁️ Cloud Variants Found: '
            '$variantsTotal',
      );

      for (final cloudVariant in cloudVariants) {
        try {
          // -------------------------------------------------
          // SECURITY
          // -------------------------------------------------

          final cloudShopId =
          cloudVariant['shopId']
              ?.toString()
              .trim();

          if (cloudShopId != null &&
              cloudShopId.isNotEmpty &&
              cloudShopId != currentShopId) {
            debugPrint(
              '⚠️ Ignoring variant from '
                  'different shop: $cloudShopId',
            );

            continue;
          }

          // -------------------------------------------------
          // CLOUD VARIANT ID
          // -------------------------------------------------

          final cloudVariantId =
          _extractId(cloudVariant);

          if (cloudVariantId == null) {
            throw Exception(
              'Variant cloudId/localId missing.',
            );
          }

          // -------------------------------------------------
          // CLOUD PARENT PRODUCT ID
          // -------------------------------------------------

          final cloudProductId =
          _toInt(
            cloudVariant['productId'],
          );

          if (cloudProductId == null) {
            throw Exception(
              'Variant productId missing.',
            );
          }

          // -------------------------------------------------
          // FIND LOCAL PARENT PRODUCT
          // -------------------------------------------------

          final localProductId =
          cloudProductToLocalProduct[
          cloudProductId];

          if (localProductId == null) {
            throw Exception(
              'Local parent product not found '
                  'for cloud product '
                  '$cloudProductId.',
            );
          }

          // -------------------------------------------------
          // FORCE CURRENT SHOP
          // -------------------------------------------------

          final variantData =
          <String, dynamic>{
            ...cloudVariant,

            'cloudId':
            cloudVariantId.toString(),

            'shopId':
            currentShopId,
          };

          // -------------------------------------------------
          // UPSERT LOCAL VARIANT
          // -------------------------------------------------

          await _repository.upsertCloudVariant(
            variantData,
            localProductId:
            localProductId,
          );

          variantsSuccess++;

          debugPrint(
            '✅ Variant synced '
                'Cloud:$cloudVariantId '
                '→ Local Product:$localProductId '
                'Shop:$currentShopId',
          );
        } catch (e) {
          variantsFailed++;

          final message =
              'Variant sync failed: $e';

          errors.add(message);

          debugPrint(
            '❌ $message',
          );
        }
      }
    } catch (e) {
      debugPrint(
        '❌ Cloud Variant Download Failed: $e',
      );

      errors.add(
        'Cloud variant download failed: $e',
      );
    }

    // =======================================================
    // RESULT
    // =======================================================

    final result =
    CloudToLocalSyncResult(
      productsTotal:
      productsTotal,

      productsSuccess:
      productsSuccess,

      productsFailed:
      productsFailed,

      variantsTotal:
      variantsTotal,

      variantsSuccess:
      variantsSuccess,

      variantsFailed:
      variantsFailed,

      errors:
      errors,
    );

    // =======================================================
    // LOG
    // =======================================================

    debugPrint(
      '================================================',
    );

    debugPrint(
      '☁️ CLOUD → LOCAL PRODUCT SYNC FINISHED',
    );

    debugPrint(
      '🏪 Shop ID: $currentShopId',
    );

    debugPrint(
      'Products: '
          '${result.productsSuccess}/'
          '${result.productsTotal}',
    );

    debugPrint(
      'Product Failed: '
          '${result.productsFailed}',
    );

    debugPrint(
      'Variants: '
          '${result.variantsSuccess}/'
          '${result.variantsTotal}',
    );

    debugPrint(
      'Variant Failed: '
          '${result.variantsFailed}',
    );

    if (errors.isNotEmpty) {
      debugPrint(
        '⚠️ SYNC ERRORS:',
      );

      for (final error in errors) {
        debugPrint(
          '   • $error',
        );
      }
    }

    debugPrint(
      '================================================',
    );

    return result;
  }

  // =========================================================
  // EXTRACT ID
  // =========================================================

  int? _extractId(
      Map<String, dynamic> data,
      ) {
    final cloudId =
    data['cloudId'];

    if (cloudId != null) {
      final parsed =
      _toInt(cloudId);

      if (parsed != null) {
        return parsed;
      }
    }

    final localId =
    data['localId'];

    if (localId != null) {
      final parsed =
      _toInt(localId);

      if (parsed != null) {
        return parsed;
      }
    }

    return _toInt(
      data['id'],
    );
  }

  // =========================================================
  // TO INT
  // =========================================================

  int? _toInt(
      dynamic value,
      ) {
    if (value == null) {
      return null;
    }

    if (value is int) {
      return value;
    }

    if (value is num) {
      return value.toInt();
    }

    final text =
    value.toString().trim();

    if (text.isEmpty) {
      return null;
    }

    return int.tryParse(text);
  }
}
