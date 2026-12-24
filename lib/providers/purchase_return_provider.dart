import 'package:flutter/material.dart';

import '../repositories/purchase_return_repository.dart';
import '../services/transaction_cloud_sync_service.dart';

class PurchaseReturnProvider extends ChangeNotifier {
  final PurchaseReturnRepository _repository =
  PurchaseReturnRepository();

  List<Map<String, dynamic>> _returns = [];

  bool _loading = false;

  List<Map<String, dynamic>> get returns => _returns;

  bool get loading => _loading;

  // =========================================================
  // LOAD PURCHASE RETURNS
  // =========================================================

  Future<void> loadPurchaseReturns() async {
    _loading = true;
    notifyListeners();

    try {
      _returns =
      await _repository.getAllPurchaseReturns();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // =========================================================
  // CREATE PURCHASE RETURN
  // =========================================================

  Future<int> createPurchaseReturn({
    required int purchaseId,
    required int? supplierId,
    required int? staffId,
    required double totalAmount,
    required String refundMethod,
    required String reason,
    required String createdAt,
    required List<PurchaseReturnItemData> items,
  }) async {
    final returnId =
    await _repository.createPurchaseReturn(
      purchaseId: purchaseId,
      supplierId: supplierId,
      staffId: staffId,
      totalAmount: totalAmount,
      refundMethod: refundMethod,
      reason: reason,
      createdAt: createdAt,
      items: items,
    );

    try {
      await TransactionCloudSyncService.instance.syncAll();
    } catch (error) {
      debugPrint('Purchase return cloud sync failed: $error');
    }

    await loadPurchaseReturns();

    return returnId;
  }

  // =========================================================
  // GET PURCHASE RETURN BY ID
  // =========================================================

  Future<Map<String, dynamic>?> getPurchaseReturnById(
      int returnId,
      ) async {
    return await _repository.getPurchaseReturnById(
      returnId,
    );
  }

  // =========================================================
  // GET PURCHASE RETURN ITEMS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getPurchaseReturnItems(
      int returnId,
      ) async {
    return await _repository.getPurchaseReturnItems(
      returnId,
    );
  }

  // =========================================================
  // GET PURCHASE ITEMS WITH RETURN INFO
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getPurchaseItemsWithReturnInfo(
      int purchaseId,
      ) async {
    return await _repository
        .getPurchaseItemsWithReturnInfo(
      purchaseId,
    );
  }

  // =========================================================
  // GET RETURNED QUANTITY
  // =========================================================

  Future<int> getReturnedQuantity(
      int purchaseItemId,
      ) async {
    return await _repository
        .getReturnedQuantityForPurchaseItem(
      purchaseItemId,
    );
  }

  // =========================================================
  // GET AVAILABLE RETURN QUANTITY
  // =========================================================

  Future<int> getAvailableReturnQuantity(
      int purchaseItemId,
      ) async {
    return await _repository
        .getAvailableReturnQuantity(
      purchaseItemId,
    );
  }

  // =========================================================
  // GET RETURNS FOR PURCHASE
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getReturnsForPurchase(
      int purchaseId,
      ) async {
    return await _repository
        .getReturnsForPurchase(
      purchaseId,
    );
  }
}
