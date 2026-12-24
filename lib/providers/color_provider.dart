import 'dart:collection';

import 'package:flutter/material.dart';

import '../models/color_model.dart';
import '../repositories/color_repository.dart';
import '../services/master_data_cloud_sync_service.dart';

class ColorProvider extends ChangeNotifier {
  final ColorRepository _repository = ColorRepository();
  final _cloudSync = MasterDataCloudSyncService.instance;

  final List<ColorModel> _colors = [];

  // =========================================================
  // COLORS
  // =========================================================

  UnmodifiableListView<ColorModel> get colors =>
      UnmodifiableListView(_colors);

  // =========================================================
  // LOAD COLORS
  // =========================================================

  Future<void> loadColors() async {
    final result = await _repository.getAll();

    _colors
      ..clear()
      ..addAll(result);

    notifyListeners();
  }

  // =========================================================
  // GET COLOR BY ID
  // =========================================================

  ColorModel? getColorById(int id) {
    try {
      return _colors.firstWhere(
            (color) => color.id == id,
      );
    } catch (_) {
      return null;
    }
  }

  // =========================================================
  // ADD COLOR
  // =========================================================

  Future<void> addColor(ColorModel color) async {
    await _repository.insert(color);
    await loadColors();
    await _syncCloudSafely();
  }

  // =========================================================
  // UPDATE COLOR
  // =========================================================

  Future<void> updateColor(ColorModel color) async {
    if (color.id == null) {
      throw ArgumentError(
        'Color ID is required for update.',
      );
    }

    await _repository.update(color);
    await loadColors();
    await _syncCloudSafely();
  }

  // =========================================================
  // DELETE COLOR
  // =========================================================

  Future<void> deleteColor(int id) async {
    try {
      await _cloudSync.deleteLocalRecord(table: 'colors', localId: id);
    } catch (error) {
      debugPrint('Color cloud delete failed: $error');
    }
    await loadColors();
  }

  // =========================================================
  // MIGRATE LEGACY COLORS
  // =========================================================
  // IMPORTANT:
  // Use this only on the old device/data belonging to the
  // currently logged-in shop.
  // =========================================================

  Future<int> migrateLegacyColors() async {
    final migrated =
    await _repository.migrateLegacyColorsToCurrentShop();

    if (migrated > 0) {
      await loadColors();
    }

    return migrated;
  }

  Future<void> _syncCloudSafely() async {
    try {
      await _cloudSync.syncAll();
    } catch (error) {
      debugPrint('Color cloud sync failed: $error');
    }
  }
}
