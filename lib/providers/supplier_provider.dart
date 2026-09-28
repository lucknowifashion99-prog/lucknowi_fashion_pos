import 'package:flutter/material.dart';

import '../models/supplier.dart';
import '../repositories/supplier_repository.dart';

class SupplierProvider extends ChangeNotifier {
  final SupplierRepository _repository =
  SupplierRepository();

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
  }

  // =========================================================
  // DELETE SUPPLIER
  // =========================================================

  Future<void> deleteSupplier(int id) async {
    await _repository.delete(id);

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
}