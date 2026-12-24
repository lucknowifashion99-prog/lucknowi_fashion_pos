import 'package:flutter/material.dart';

import '../models/product.dart';
import '../models/product_variant.dart';
import '../repositories/product_repository.dart';
import '../services/cloud_product_service.dart';
import '../services/cloud_to_local_sync_service.dart';

class ProductProvider extends ChangeNotifier {
  // =========================================================
  // SERVICES
  // =========================================================

  final ProductRepository _repository = ProductRepository();

  final CloudProductService _cloudService =
      CloudProductService.instance;

  final CloudToLocalSyncService _cloudToLocalSync =
      CloudToLocalSyncService.instance;

  // =========================================================
  // DATA
  // =========================================================

  List<Product> _products = [];

  List<ProductVariant> _variants = [];

  // =========================================================
  // LOADING
  // =========================================================

  bool _loadingProducts = false;

  bool _loadingVariants = false;

  // =========================================================
  // GETTERS
  // =========================================================

  List<Product> get products => _products;

  List<ProductVariant> get variants => _variants;

  bool get loadingProducts => _loadingProducts;

  bool get loadingVariants => _loadingVariants;

  // =========================================================
  // LOAD PRODUCTS
  // =========================================================

  Future<void> loadProducts() async {
    _loadingProducts = true;
    notifyListeners();

    try {
      _products = await _repository.getAllProducts();
    } catch (e) {
      debugPrint('LOAD PRODUCTS ERROR: $e');
      rethrow;
    } finally {
      _loadingProducts = false;
      notifyListeners();
    }
  }

  // =========================================================
  // ADD PRODUCT
  // =========================================================

  Future<void> addProduct(Product product) async {
    try {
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

      if (savedProduct != null) {
        try {
          await _cloudService.saveProduct(
            localId: newProductId,
            data: savedProduct.toMap(),
          );
        } catch (e) {
          debugPrint('CLOUD ADD PRODUCT ERROR: $e');
        }
      }
    } catch (e) {
      debugPrint('ADD PRODUCT ERROR: $e');
      rethrow;
    }
  }

  // =========================================================
  // UPDATE PRODUCT
  // =========================================================

  Future<void> updateProduct(Product product) async {
    try {
      await _repository.updateProduct(product);

      await loadProducts();

      if (product.id == null) {
        return;
      }

      Product? updatedProduct;

      for (final item in _products) {
        if (item.id == product.id) {
          updatedProduct = item;
          break;
        }
      }

      if (updatedProduct != null) {
        try {
          await _cloudService.saveProduct(
            localId: updatedProduct.id!,
            data: updatedProduct.toMap(),
          );
        } catch (e) {
          debugPrint('CLOUD UPDATE PRODUCT ERROR: $e');
        }
      }
    } catch (e) {
      debugPrint('UPDATE PRODUCT ERROR: $e');
      rethrow;
    }
  }

  // =========================================================
  // DELETE PRODUCT
  // =========================================================

  Future<void> deleteProduct(int id) async {
    try {
      await _repository.deleteProduct(id);

      _variants.removeWhere(
            (variant) => variant.productId == id,
      );

      await loadProducts();

      notifyListeners();

      try {
        await _cloudService.deleteProduct(id);
      } catch (e) {
        debugPrint('CLOUD DELETE PRODUCT ERROR: $e');
      }
    } catch (e) {
      debugPrint('DELETE PRODUCT ERROR: $e');
      rethrow;
    }
  }

  // =========================================================
  // LOAD VARIANTS
  // =========================================================

  Future<void> loadVariants(int productId) async {
    if (productId <= 0) {
      debugPrint(
        'LOAD VARIANTS: Invalid Product ID = $productId',
      );

      _variants = [];

      notifyListeners();

      return;
    }

    _loadingVariants = true;

    notifyListeners();

    try {
      final List<ProductVariant> loadedVariants =
      await _repository.getVariants(productId);

      _variants = List<ProductVariant>.from(
        loadedVariants,
      );

      debugPrint(
        'LOAD VARIANTS: Product ID=$productId '
            'Count=${_variants.length}',
      );
    } catch (e) {
      debugPrint('LOAD VARIANTS ERROR: $e');

      _variants = [];

      rethrow;
    } finally {
      _loadingVariants = false;

      notifyListeners();
    }
  }

  // =========================================================
  // ADD VARIANT
  // =========================================================

  Future<void> addVariant(ProductVariant variant) async {
    if (variant.productId <= 0) {
      throw Exception(
        'Invalid Product ID: ${variant.productId}',
      );
    }

    try {
      debugPrint(
        'ADD VARIANT: Product ID=${variant.productId}',
      );

      final int newVariantId =
      await _repository.insertVariant(variant);

      debugPrint(
        'VARIANT INSERTED: ID=$newVariantId',
      );

      // Reload variants immediately
      await loadVariants(variant.productId);

      ProductVariant? savedVariant;

      for (final item in _variants) {
        if (item.id == newVariantId) {
          savedVariant = item;
          break;
        }
      }

      // Cloud sync
      if (savedVariant != null) {
        try {
          await _cloudService.saveVariant(
            localId: newVariantId,
            data: savedVariant.toMap(),
          );
        } catch (e) {
          debugPrint(
            'CLOUD ADD VARIANT ERROR: $e',
          );
        }
      }

      notifyListeners();
    } catch (e) {
      debugPrint('ADD VARIANT ERROR: $e');
      rethrow;
    }
  }

  // =========================================================
  // UPDATE VARIANT
  // =========================================================

  Future<void> updateVariant(ProductVariant variant) async {
    if (variant.id == null) {
      throw Exception(
        'Variant ID is required for update.',
      );
    }

    if (variant.productId <= 0) {
      throw Exception(
        'Invalid Product ID: ${variant.productId}',
      );
    }

    try {
      await _repository.updateVariant(variant);

      await loadVariants(variant.productId);

      ProductVariant? updatedVariant;

      for (final item in _variants) {
        if (item.id == variant.id) {
          updatedVariant = item;
          break;
        }
      }

      if (updatedVariant != null) {
        try {
          await _cloudService.saveVariant(
            localId: updatedVariant.id!,
            data: updatedVariant.toMap(),
          );
        } catch (e) {
          debugPrint(
            'CLOUD UPDATE VARIANT ERROR: $e',
          );
        }
      }

      notifyListeners();
    } catch (e) {
      debugPrint('UPDATE VARIANT ERROR: $e');
      rethrow;
    }
  }

  // =========================================================
  // DELETE VARIANT
  // =========================================================

  Future<void> deleteVariant(ProductVariant variant) async {
    if (variant.id == null) {
      return;
    }

    final int variantId = variant.id!;

    final int productId = variant.productId;

    try {
      await _repository.deleteVariant(variantId);

      _variants.removeWhere(
            (item) => item.id == variantId,
      );

      notifyListeners();

      await loadVariants(productId);

      try {
        await _cloudService.deleteVariant(
          variantId,
        );
      } catch (e) {
        debugPrint(
          'CLOUD DELETE VARIANT ERROR: $e',
        );
      }
    } catch (e) {
      debugPrint('DELETE VARIANT ERROR: $e');
      rethrow;
    }
  }

  // =========================================================
  // UPDATE STOCK
  // =========================================================

  Future<void> updateStock(
      ProductVariant variant,
      int stock,
      ) async {
    if (variant.id == null) {
      throw Exception(
        'Variant ID is required.',
      );
    }

    if (variant.productId <= 0) {
      throw Exception(
        'Invalid Product ID.',
      );
    }

    try {
      await _repository.updateVariantStock(
        variant.id!,
        stock,
      );

      await loadVariants(
        variant.productId,
      );

      ProductVariant? updatedVariant;

      for (final item in _variants) {
        if (item.id == variant.id) {
          updatedVariant = item;
          break;
        }
      }

      if (updatedVariant != null) {
        try {
          await _cloudService.saveVariant(
            localId: updatedVariant.id!,
            data: updatedVariant.toMap(),
          );
        } catch (e) {
          debugPrint(
            'CLOUD STOCK UPDATE ERROR: $e',
          );
        }
      }

      notifyListeners();
    } catch (e) {
      debugPrint('UPDATE STOCK ERROR: $e');
      rethrow;
    }
  }

  // =========================================================
  // LOAD VARIANTS FOR SEARCH
  // =========================================================

  Future<List<ProductVariant>> loadVariantsForSearch(
      int productId,
      ) async {
    try {
      return await _repository.getVariants(
        productId,
      );
    } catch (e) {
      debugPrint(
        'LOAD VARIANTS SEARCH ERROR: $e',
      );
      rethrow;
    }
  }

  // =========================================================
  // SEARCH VARIANT BY SKU / BARCODE
  // =========================================================

  Future<ProductVariant?> searchVariantBySkuOrBarcode(
      String query,
      ) async {
    final String value = query.trim();

    if (value.isEmpty) {
      return null;
    }

    try {
      return await _repository.searchVariantBySkuOrBarcode(
        value,
      );
    } catch (e) {
      debugPrint(
        'SEARCH VARIANT ERROR: $e',
      );
      rethrow;
    }
  }

  // =========================================================
  // CLEAR VARIANTS
  // =========================================================

  Future<void> clearVariants() async {
    _variants = [];

    notifyListeners();
  }

  // =========================================================
  // MIGRATE LEGACY DATA
  // =========================================================

  Future<Map<String, int>> migrateLegacyProductData() async {
    try {
      final result =
      await _repository
          .migrateLegacyProductDataToCurrentShop();

      await loadProducts();

      await clearVariants();

      return result;
    } catch (e) {
      debugPrint(
        'MIGRATE LEGACY DATA ERROR: $e',
      );
      rethrow;
    }
  }

  // =========================================================
  // CLOUD → LOCAL SYNC
  // =========================================================

  Future<CloudToLocalSyncResult> syncCloudToLocal() async {
    try {
      final result =
      await _cloudToLocalSync
          .syncProductsAndVariants();

      await loadProducts();

      await clearVariants();

      return result;
    } catch (e) {
      debugPrint(
        'CLOUD TO LOCAL SYNC ERROR: $e',
      );
      rethrow;
    }
  }
}