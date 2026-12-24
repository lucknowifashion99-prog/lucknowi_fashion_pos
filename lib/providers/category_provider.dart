import 'dart:collection';

import 'package:flutter/material.dart';

import '../models/category.dart';
import '../repositories/category_repository.dart';
import '../services/category_brand_cloud_sync_service.dart';
import '../services/cloud_master_service.dart';
import '../services/master_data_cloud_sync_service.dart';

class CategoryProvider extends ChangeNotifier {
  final CategoryRepository _repository =
  CategoryRepository();

  final CloudMasterService _cloudService =
      CloudMasterService.instance;

  final CategoryBrandCloudSyncService _syncService =
      CategoryBrandCloudSyncService.instance;

  List<Category> _categories = [];

  // =========================================================
  // GETTERS
  // =========================================================

  UnmodifiableListView<Category> get categories =>
      UnmodifiableListView(_categories);

  // =========================================================
  // LOAD CATEGORIES
  // =========================================================

  Future<void> loadCategories() async {
    _categories = await _repository.getAll();

    notifyListeners();
  }

  // =========================================================
  // GET CATEGORY BY ID
  // =========================================================

  Category? getCategoryById(int id) {
    for (final category in _categories) {
      if (category.id == id) {
        return category;
      }
    }

    return null;
  }

  // =========================================================
  // ADD CATEGORY
  // =========================================================

  Future<void> addCategory(
      Category category,
      ) async {
    final int newCategoryId =
    await _repository.insert(category);

    await loadCategories();

    final savedCategory =
    getCategoryById(newCategoryId);

    if (savedCategory == null) {
      return;
    }

    // -------------------------------------------------------
    // LOCAL SAVE SUCCESSFUL
    // Cloud failure should not break local operation.
    // -------------------------------------------------------

    try {
      await _cloudService.saveCategory(
        localId: newCategoryId,
        data: savedCategory.toMap(),
      );
    } catch (_) {
      // Local save remains successful.
    }
  }

  // =========================================================
  // UPDATE CATEGORY
  // =========================================================

  Future<void> updateCategory(
      Category category,
      ) async {
    if (category.id == null) {
      throw ArgumentError(
        'Category ID is required for update.',
      );
    }

    await _repository.update(category);

    await loadCategories();

    final updatedCategory =
    getCategoryById(category.id!);

    if (updatedCategory == null) {
      return;
    }

    try {
      await _cloudService.saveCategory(
        localId: updatedCategory.id!,
        data: updatedCategory.toMap(),
      );
    } catch (_) {
      // Local update remains successful.
    }
  }

  // =========================================================
  // DELETE CATEGORY
  // =========================================================

  Future<void> deleteCategory(
      int id,
      ) async {
    await _repository.delete(id);

    await loadCategories();

    try {
      await _cloudService.deleteCategory(id);
    } catch (_) {
      // Local delete remains successful.
    }
  }

  // =========================================================
  // LEGACY CATEGORY MIGRATION
  // =========================================================

  Future<int> migrateLegacyCategories() async {
    final migrated =
    await _repository
        .migrateLegacyCategoriesToCurrentShop();

    await loadCategories();

    return migrated;
  }

  // =========================================================
  // CLOUD ↔ LOCAL SYNC
  // =========================================================

  Future<CategoryBrandCloudSyncResult>
  syncCloud() async {
    final result =
    await _syncService.syncAll();

    final masterDataResult =
        await MasterDataCloudSyncService.instance.syncAll();

    await loadCategories();

    return CategoryBrandCloudSyncResult(
      categoriesUploaded: result.categoriesUploaded,
      brandsUploaded: result.brandsUploaded,
      categoriesDownloaded: result.categoriesDownloaded,
      brandsDownloaded: result.brandsDownloaded,
      uploadFailed: result.uploadFailed,
      downloadFailed: result.downloadFailed,
      masterDataUploaded: masterDataResult.uploaded,
      masterDataDownloaded: masterDataResult.downloaded,
      masterDataFailed: masterDataResult.failed,
      errors: [
        ...result.errors,
        ...masterDataResult.errors,
      ],
    );
  }
}
