import 'dart:collection';

import 'package:flutter/material.dart';

import '../models/size.dart';
import '../repositories/size_repository.dart';
import '../services/master_data_cloud_sync_service.dart';

class SizeProvider extends ChangeNotifier {
  final SizeRepository _repository = SizeRepository();
  final _cloudSync = MasterDataCloudSyncService.instance;

  final List<SizeModel> _sizes = [];

  // =========================================================
  // SIZES
  // =========================================================

  UnmodifiableListView<SizeModel> get sizes =>
      UnmodifiableListView(_sizes);

  // =========================================================
  // LOAD SIZES
  // =========================================================

  Future<void> loadSizes() async {
    final result = await _repository.getAll();

    _sizes
      ..clear()
      ..addAll(result);

    notifyListeners();
  }

  // =========================================================
  // GET SIZE BY ID
  // =========================================================

  SizeModel? getSizeById(int id) {
    try {
      return _sizes.firstWhere(
            (size) => size.id == id,
      );
    } catch (_) {
      return null;
    }
  }

  // =========================================================
  // ADD SIZE
  // =========================================================

  Future<void> addSize(SizeModel size) async {
    await _repository.insert(size);
    await loadSizes();
    await _syncCloudSafely();
  }

  // =========================================================
  // UPDATE SIZE
  // =========================================================

  Future<void> updateSize(SizeModel size) async {
    if (size.id == null) {
      throw ArgumentError(
        'Size ID is required for update.',
      );
    }

    await _repository.update(size);
    await loadSizes();
    await _syncCloudSafely();
  }

  // =========================================================
  // DELETE SIZE
  // =========================================================

  Future<void> deleteSize(int id) async {
    try {
      await _cloudSync.deleteLocalRecord(table: 'sizes', localId: id);
    } catch (error) {
      debugPrint('Size cloud delete failed: $error');
    }
    await loadSizes();
  }

  // =========================================================
  // MIGRATE LEGACY SIZES
  // =========================================================

  // IMPORTANT:
  // Use only on a device containing old sizes belonging
  // to the currently logged-in shop.

  Future<int> migrateLegacySizes() async {
    final migrated =
    await _repository.migrateLegacySizesToCurrentShop();

    if (migrated > 0) {
      await loadSizes();
    }

    return migrated;
  }

  Future<void> _syncCloudSafely() async {
    try {
      await _cloudSync.syncAll();
    } catch (error) {
      debugPrint('Size cloud sync failed: $error');
    }
  }
}
