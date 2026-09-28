import 'package:flutter/material.dart';

import '../models/product.dart';
import '../models/product_variant.dart';
import '../repositories/product_repository.dart';
import '../services/cloud_product_service.dart';
import '../services/cloud_to_local_sync_service.dart';

class ProductProvider extends ChangeNotifier {
  final ProductRepository _repository = ProductRepository();

  final CloudProductService _cloudService =
      CloudProductService.instance;

  final CloudToLocalSyncService _cloudToLocalSync =
      CloudToLocalSyncService.instance;

  List<Product> _products = [];
  List<ProductVariant> _variants = [];

  List<Product> get products => _products;
  List<ProductVariant> get variants => _variants;

  // =========================================================
  // LOAD PRODUCTS
  // =========================================================

  Future<void> loadProducts() async {
    _products = await _repository.getAllProducts();
    notifyListeners();
  }

  // =========================================================
  // ADD PRODUCT
  // =========================================================

  Future<void> addProduct(Product product) async {
    final int newProductId =
    await _repository.insertProduct(product);

    await loadProducts();

    Product? savedProduct;

    for (final item in _products) {
      if (item.id == newProductId) {
        savedProduct = item;
        break;
      }
    }

    // Automatic Cloud Sync
    if (savedProduct != null) {
      try {
        await _cloudService.saveProduct(
          localId: newProductId,
          data: savedProduct.toMap(),
        );
      } catch (_) {
        // Local save continues even if cloud is unavailable.
      }
    }
  }

  // =========================================================
  // UPDATE PRODUCT
  // =========================================================

  Future<void> updateProduct(Product product) async {
    await _repository.updateProduct(product);

    await loadProducts();

    if (product.id != null) {
      try {
        Product? updatedProduct;

        for (final item in _products) {
          if (item.id == product.id) {
            updatedProduct = item;
            break;
          }
        }

        if (updatedProduct != null) {
          await _cloudService.saveProduct(
            localId: updatedProduct.id!,
            data: updatedProduct.toMap(),
          );
        }
      } catch (_) {
        // Local POS continues normally.
      }
    }
  }

  // =========================================================
  // DELETE PRODUCT
  // =========================================================

  Future<void> deleteProduct(int id) async {
    await _repository.deleteProduct(id);

    _variants.removeWhere(
          (variant) => variant.productId == id,
    );

    await loadProducts();

    try {
      await _cloudService.deleteProduct(id);
    } catch (_) {
      // Local delete remains successful.
    }
  }

  // =========================================================
  // LOAD VARIANTS
  // =========================================================

  Future<void> loadVariants(int productId) async {
    _variants =
    await _repository.getVariants(productId);

    notifyListeners();
  }

  // =========================================================
  // ADD VARIANT
  // =========================================================

  Future<void> addVariant(
      ProductVariant variant,
      ) async {
    final int newVariantId =
    await _repository.insertVariant(variant);

    await loadVariants(variant.productId);

    ProductVariant? savedVariant;

    for (final item in _variants) {
      if (item.id == newVariantId) {
        savedVariant = item;
        break;
      }
    }

    // Automatic Cloud Sync
    if (savedVariant != null) {
      try {
        await _cloudService.saveVariant(
          localId: newVariantId,
          data: savedVariant.toMap(),
        );
      } catch (_) {
        // Local save continues if cloud is unavailable.
      }
    }
  }

  // =========================================================
  // UPDATE VARIANT
  // =========================================================

  Future<void> updateVariant(
      ProductVariant variant,
      ) async {
    await _repository.updateVariant(variant);

    await loadVariants(variant.productId);

    if (variant.id != null) {
      try {
        ProductVariant? updatedVariant;

        for (final item in _variants) {
          if (item.id == variant.id) {
            updatedVariant = item;
            break;
          }
        }

        if (updatedVariant != null) {
          await _cloudService.saveVariant(
            localId: updatedVariant.id!,
            data: updatedVariant.toMap(),
          );
        }
      } catch (_) {
        // Local POS continues normally.
      }
    }
  }

  // =========================================================
  // DELETE VARIANT
  // =========================================================

  Future<void> deleteVariant(
      ProductVariant variant,
      ) async {
    if (variant.id == null) {
      return;
    }

    final int variantId = variant.id!;
    final int productId = variant.productId;

    await _repository.deleteVariant(variantId);

    await loadVariants(productId);

    try {
      await _cloudService.deleteVariant(variantId);
    } catch (_) {
      // Local delete remains successful.
    }
  }

  // =========================================================
  // UPDATE STOCK
  // =========================================================

  Future<void> updateStock(
      ProductVariant variant,
      int stock,
      ) async {
    await _repository.updateVariantStock(
      variant.id!,
      stock,
    );

    await loadVariants(variant.productId);

    if (variant.id != null) {
      try {
        ProductVariant? updatedVariant;

        for (final item in _variants) {
          if (item.id == variant.id) {
            updatedVariant = item;
            break;
          }
        }

        if (updatedVariant != null) {
          await _cloudService.saveVariant(
            localId: updatedVariant.id!,
            data: updatedVariant.toMap(),
          );
        }
      } catch (_) {
        // Local stock update remains successful.
      }
    }
  }

  // =========================================================
  // LEGACY DATA → CURRENT SHOP
  // =========================================================

  Future<Map<String, int>>
  migrateLegacyProductData() async {
    final result =
    await _repository
        .migrateLegacyProductDataToCurrentShop();

    await loadProducts();

    notifyListeners();

    return result;
  }

  // =========================================================
  // CLOUD → LOCAL SYNC
  // =========================================================

  Future<CloudToLocalSyncResult>
  syncCloudToLocal() async {
    final result =
    await _cloudToLocalSync
        .syncProductsAndVariants();

    await loadProducts();

    notifyListeners();

    return result;
  }

  // =========================================================
  // SEARCH VARIANTS
  // =========================================================

  Future<List<ProductVariant>>
  loadVariantsForSearch(
      int productId,
      ) async {
    return await _repository.getVariants(productId);
  }

  // =========================================================
  // SKU / BARCODE SEARCH
  // =========================================================

  Future<ProductVariant?>
  searchVariantBySkuOrBarcode(
      String query,
      ) async {
    return await _repository
        .searchVariantBySkuOrBarcode(query);
  }

  // =========================================================
  // CLEAR VARIANTS
  // =========================================================

  Future<void> clearVariants() async {
    _variants = [];
    notifyListeners();
  }
}