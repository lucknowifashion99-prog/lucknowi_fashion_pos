import 'package:flutter/material.dart';

import '../models/customer.dart';
import '../repositories/customer_repository.dart';

class CustomerProvider extends ChangeNotifier {
  final CustomerRepository _repository =
  CustomerRepository();

  List<Customer> _customers = [];

  List<Customer> get customers =>
      List.unmodifiable(_customers);

  // =========================================================
  // LOAD CUSTOMERS
  // =========================================================

  Future<void> loadCustomers() async {
    _customers = await _repository.getAll();
    notifyListeners();
  }

  // =========================================================
  // GET CUSTOMER BY ID
  // =========================================================

  Future<Customer?> getCustomerById(int id) async {
    return await _repository.getById(id);
  }

  // =========================================================
  // GET CUSTOMER BY PHONE
  // =========================================================

  Future<Customer?> getCustomerByPhone(
      String phone,
      ) async {
    return await _repository.getByPhone(phone);
  }

  // =========================================================
  // ADD CUSTOMER
  // =========================================================

  Future<int> addCustomer(
      Customer customer,
      ) async {
    final id =
    await _repository.insert(customer);

    await loadCustomers();

    return id;
  }

  // =========================================================
  // UPDATE CUSTOMER
  // =========================================================

  Future<void> updateCustomer(
      Customer customer,
      ) async {
    await _repository.update(customer);

    await loadCustomers();
  }

  // =========================================================
  // DELETE CUSTOMER
  // =========================================================

  Future<void> deleteCustomer(int id) async {
    await _repository.delete(id);

    await loadCustomers();
  }

  // =========================================================
  // LEGACY CUSTOMER MIGRATION
  // =========================================================
  //
  // IMPORTANT:
  // Run only on the device containing old customer data
  // belonging to the currently logged-in shop.
  // =========================================================

  Future<int> migrateLegacyCustomers() async {
    final migrated =
    await _repository
        .migrateLegacyCustomersToCurrentShop();

    await loadCustomers();

    return migrated;
  }
}