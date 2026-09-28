import 'dart:collection';

import 'package:flutter/material.dart';

import '../models/brand.dart';
import '../repositories/brand_repository.dart';
import '../services/category_brand_cloud_sync_service.dart';
import '../services/cloud_master_service.dart';

class BrandProvider extends ChangeNotifier {
  final BrandRepository _repository =
  BrandRepository();

  final CloudMasterService _cloudService =
      CloudMasterService.instance;

  final CategoryBrandCloudSyncService _syncService =
      CategoryBrandCloudSyncService.instance;

  List<Brand> _brands = [];

  // =========================================================
  // GETTERS
  // =========================================================

  UnmodifiableListView<Brand> get brands =>
      UnmodifiableListView(_brands);

  // =========================================================
  // LOAD BRANDS
  // =========================================================

  Future<void> loadBrands() async {
    _brands = await _repository.getAll();

    notifyListeners();
  }

  // =========================================================
  // GET BRAND BY ID
  // =========================================================

  Brand? getBrandById(int id) {
    for (final brand in _brands) {
      if (brand.id == id) {
        return brand;
      }
    }

    return null;
  }

  // =========================================================
  // ADD BRAND
  // =========================================================

  Future<void> addBrand(
      Brand brand,
      ) async {
    final int newBrandId =
    await _repository.insert(brand);

    await loadBrands();

    final savedBrand =
    getBrandById(newBrandId);

    if (savedBrand == null) {
      return;
    }

    // -------------------------------------------------------
    // LOCAL SAVE SUCCESSFUL
    // Cloud failure should not break local operation.
    // -------------------------------------------------------

    try {
      await _cloudService.saveBrand(
        localId: newBrandId,
        data: savedBrand.toMap(),
      );
    } catch (_) {
      // Local save remains successful.
    }
  }

  // =========================================================
  // UPDATE BRAND
  // =========================================================

  Future<void> updateBrand(
      Brand brand,
      ) async {
    if (brand.id == null) {
      throw ArgumentError(
        'Brand ID is required for update.',
      );
    }

    await _repository.update(brand);

    await loadBrands();

    final updatedBrand =
    getBrandById(brand.id!);

    if (updatedBrand == null) {
      return;
    }

    try {
      await _cloudService.saveBrand(
        localId: updatedBrand.id!,
        data: updatedBrand.toMap(),
      );
    } catch (_) {
      // Local update remains successful.
    }
  }

  // =========================================================
  // DELETE BRAND
  // =========================================================

  Future<void> deleteBrand(
      int id,
      ) async {
    await _repository.delete(id);

    await loadBrands();

    try {
      await _cloudService.deleteBrand(id);
    } catch (_) {
      // Local delete remains successful.
    }
  }

  // =========================================================
  // LEGACY BRAND MIGRATION
  // =========================================================

  Future<int> migrateLegacyBrands() async {
    final migrated =
    await _repository
        .migrateLegacyBrandsToCurrentShop();

    await loadBrands();

    return migrated;
  }

  // =========================================================
  // CLOUD ↔ LOCAL SYNC
  // =========================================================

  Future<CategoryBrandCloudSyncResult>
  syncCloud() async {
    final result =
    await _syncService.syncAll();

    await loadBrands();

    return result;
  }
}