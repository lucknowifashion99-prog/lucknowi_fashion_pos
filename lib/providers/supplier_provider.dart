import 'package:flutter/material.dart';

import '../models/supplier.dart';
import '../repositories/supplier_repository.dart';
import '../services/master_data_cloud_sync_service.dart';

class SupplierProvider extends ChangeNotifier {
  final SupplierRepository _repository =
  SupplierRepository();
  final _cloudSync = MasterDataCloudSyncService.instance;

  List<Supplier> _suppliers = [];

  List<Supplier> get suppliers =>
      List.unmodifiable(_suppliers);

  // =========================================================
  // LOAD SUPPLIERS
  // =========================================================

  Future<void> loadSuppliers() async {
    _suppliers = await _repository.getAll();
    notifyListeners();
  }

  // =========================================================
  // GET SUPPLIER BY ID
  // =========================================================

  Future<Supplier?> getSupplierById(int id) async {
    return await _repository.getById(id);
  }

  // =========================================================
  // GET SUPPLIER BY PHONE
  // =========================================================

  Future<Supplier?> getSupplierByPhone(
      String phone,
      ) async {
    return await _repository.getByPhone(phone);
  }

  // =========================================================
  // ADD SUPPLIER
  // =========================================================

  Future<int> addSupplier(
      Supplier supplier,
      ) async {
    final id =
    await _repository.insert(supplier);

    await loadSuppliers();
    await _syncCloudSafely();

    return id;
  }

  // =========================================================
  // UPDATE SUPPLIER
  // =========================================================

  Future<void> updateSupplier(
      Supplier supplier,
      ) async {
    await _repository.update(supplier);

    await loadSuppliers();
    await _syncCloudSafely();
  }

  // =========================================================
  // DELETE SUPPLIER
  // =========================================================

  Future<void> deleteSupplier(int id) async {
    try {
      await _cloudSync.deleteLocalRecord(table: 'suppliers', localId: id);
    } catch (error) {
      debugPrint('Supplier cloud delete failed: $error');
    }

    await loadSuppliers();
  }

  // =========================================================
  // LEGACY SUPPLIER MIGRATION
  // =========================================================
  //
  // Run only on the device containing old supplier data
  // belonging to the currently logged-in shop.
  // =========================================================

  Future<int> migrateLegacySuppliers() async {
    final migrated =
    await _repository
        .migrateLegacySuppliersToCurrentShop();

    await loadSuppliers();

    return migrated;
  }

  Future<void> _syncCloudSafely() async {
    try {
      await _cloudSync.syncAll();
    } catch (error) {
      debugPrint('Supplier cloud sync failed: $error');
    }
  }
}
