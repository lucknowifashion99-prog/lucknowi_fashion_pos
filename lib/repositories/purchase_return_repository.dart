import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';

class PurchaseReturnRepository {
  final DatabaseHelper _databaseHelper =
      DatabaseHelper.instance;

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
    final db = await _databaseHelper.database;

    // -------------------------------------------------------
    // BASIC VALIDATION
    // -------------------------------------------------------

    if (purchaseId <= 0) {
      throw Exception(
        'Invalid purchase.',
      );
    }

    if (items.isEmpty) {
      throw Exception(
        'Purchase return cannot be created without items.',
      );
    }

    if (totalAmount < 0) {
      throw Exception(
        'Invalid return amount.',
      );
    }

    return await db.transaction<int>(
          (txn) async {
        // ===================================================
        // CHECK PURCHASE EXISTS
        // ===================================================

        final purchaseResult = await txn.query(
          'purchases',
          columns: [
            'id',
            'supplierId',
            'invoiceNumber',
          ],
          where: 'id = ?',
          whereArgs: [
            purchaseId,
          ],
          limit: 1,
        );

        if (purchaseResult.isEmpty) {
          throw Exception(
            'Purchase not found.',
          );
        }

        final purchase =
            purchaseResult.first;

        final invoiceNumber =
            purchase['invoiceNumber']
                ?.toString() ??
                '-';

        final actualSupplierId =
            supplierId ??
                (purchase['supplierId'] as num?)
                    ?.toInt();

        // ===================================================
        // VALIDATE ALL RETURN ITEMS
        // ===================================================

        for (final item in items) {
          if (item.purchaseItemId <= 0) {
            throw Exception(
              'Invalid purchase item.',
            );
          }

          if (item.variantId <= 0) {
            throw Exception(
              'Invalid product variant for '
                  '${item.productName}.',
            );
          }

          if (item.quantity <= 0) {
            throw Exception(
              'Invalid return quantity for '
                  '${item.productName}.',
            );
          }

          if (item.purchasePrice <= 0) {
            throw Exception(
              'Invalid purchase price for '
                  '${item.productName}.',
            );
          }

          if (item.total < 0) {
            throw Exception(
              'Invalid return total for '
                  '${item.productName}.',
            );
          }

          // -------------------------------------------------
          // GET ORIGINAL PURCHASE ITEM
          // -------------------------------------------------

          final purchaseItemResult =
          await txn.query(
            'purchase_items',
            columns: [
              'id',
              'purchaseId',
              'variantId',
              'productName',
              'quantity',
              'purchasePrice',
              'gst',
              'discount',
              'total',
            ],
            where: 'id = ?',
            whereArgs: [
              item.purchaseItemId,
            ],
            limit: 1,
          );

          if (purchaseItemResult.isEmpty) {
            throw Exception(
              'Purchase item not found for '
                  '${item.productName}.',
            );
          }

          final purchaseItem =
              purchaseItemResult.first;

          // -------------------------------------------------
          // MAKE SURE ITEM BELONGS TO PURCHASE
          // -------------------------------------------------

          final originalPurchaseId =
              (purchaseItem['purchaseId']
              as num?)
                  ?.toInt() ??
                  0;

          if (originalPurchaseId !=
              purchaseId) {
            throw Exception(
              'Purchase item does not belong to '
                  'invoice $invoiceNumber.',
            );
          }

          // -------------------------------------------------
          // MAKE SURE VARIANT MATCHES
          // -------------------------------------------------

          final originalVariantId =
              (purchaseItem['variantId']
              as num?)
                  ?.toInt() ??
                  0;

          if (originalVariantId !=
              item.variantId) {
            throw Exception(
              'Product variant mismatch for '
                  '${item.productName}.',
            );
          }

          // -------------------------------------------------
          // ORIGINAL PURCHASE QUANTITY
          // -------------------------------------------------

          final purchasedQuantity =
              (purchaseItem['quantity']
              as num?)
                  ?.toInt() ??
                  0;

          if (purchasedQuantity <= 0) {
            throw Exception(
              'Invalid original quantity for '
                  '${item.productName}.',
            );
          }

          // -------------------------------------------------
          // ALREADY RETURNED QUANTITY
          // -------------------------------------------------

          final returnedResult =
          await txn.rawQuery(
            '''
            SELECT
              COALESCE(
                SUM(quantity),
                0
              ) AS returnedQuantity
            FROM purchase_return_items
            WHERE purchaseItemId = ?
            ''',
            [
              item.purchaseItemId,
            ],
          );

          final alreadyReturned =
              (returnedResult.first[
              'returnedQuantity']
              as num?)
                  ?.toInt() ??
                  0;

          // -------------------------------------------------
          // AVAILABLE RETURN QUANTITY
          // -------------------------------------------------

          final availableQuantity =
              purchasedQuantity -
                  alreadyReturned;

          if (availableQuantity <= 0) {
            throw Exception(
              '${item.productName} is already '
                  'fully returned.',
            );
          }

          if (item.quantity >
              availableQuantity) {
            throw Exception(
              'Cannot return ${item.quantity} '
                  'of ${item.productName}. '
                  'Available return quantity is '
                  '$availableQuantity.',
            );
          }

          // -------------------------------------------------
          // CHECK VARIANT
          // -------------------------------------------------

          final variantResult =
          await txn.query(
            'product_variants',
            columns: [
              'id',
              'stock',
              'isActive',
            ],
            where: 'id = ?',
            whereArgs: [
              item.variantId,
            ],
            limit: 1,
          );

          if (variantResult.isEmpty) {
            throw Exception(
              'Product variant not found for '
                  '${item.productName}.',
            );
          }

          final variant =
              variantResult.first;

          final isActive =
              (variant['isActive'] as num?)
                  ?.toInt() ??
                  1;

          if (isActive != 1) {
            throw Exception(
              'Product variant is inactive for '
                  '${item.productName}.',
            );
          }

          // -------------------------------------------------
          // CHECK CURRENT STOCK
          // -------------------------------------------------

          final currentStock =
              (variant['stock'] as num?)
                  ?.toInt() ??
                  0;

          if (currentStock <
              item.quantity) {
            throw Exception(
              'Cannot return ${item.quantity} '
                  'of ${item.productName}. '
                  'Current stock is $currentStock.',
            );
          }
        }

        // ===================================================
        // GENERATE RETURN NUMBER
        // ===================================================

        final returnNumber =
        await _generateReturnNumber(
          txn,
        );

        // ===================================================
        // CREATE RETURN HEADER
        // ===================================================

        final returnId =
        await txn.insert(
          'purchase_returns',
          {
            'returnNumber': returnNumber,
            'purchaseId': purchaseId,
            'supplierId': actualSupplierId,
            'staffId': staffId,
            'totalAmount': totalAmount,
            'refundMethod':
            refundMethod.trim().isEmpty
                ? 'Cash'
                : refundMethod.trim(),
            'reason':
            reason.trim().isEmpty
                ? null
                : reason.trim(),
            'createdAt': createdAt,
          },
          conflictAlgorithm:
          ConflictAlgorithm.abort,
        );

        // ===================================================
        // SAVE RETURN ITEMS + DECREASE STOCK
        // ===================================================

        for (final item in items) {
          // -------------------------------------------------
          // INSERT RETURN ITEM
          // -------------------------------------------------

          await txn.insert(
            'purchase_return_items',
            {
              'returnId': returnId,
              'purchaseItemId':
              item.purchaseItemId,
              'variantId': item.variantId,
              'productName':
              item.productName,
              'color': item.color,
              'size': item.size,
              'sku': item.sku,
              'barcode': item.barcode,
              'quantity': item.quantity,
              'purchasePrice':
              item.purchasePrice,
              'gst': item.gst,
              'discount': item.discount,
              'total': item.total,
            },
            conflictAlgorithm:
            ConflictAlgorithm.abort,
          );

          // -------------------------------------------------
          // DECREASE STOCK
          // -------------------------------------------------

          final updatedRows =
          await txn.rawUpdate(
            '''
            UPDATE product_variants
            SET stock = stock - ?
            WHERE id = ?
            AND stock >= ?
            AND isActive = 1
            ''',
            [
              item.quantity,
              item.variantId,
              item.quantity,
            ],
          );

          if (updatedRows != 1) {
            throw Exception(
              'Stock update failed for '
                  '${item.productName}.',
            );
          }
        }

        return returnId;
      },
    );
  }

  // =========================================================
  // GENERATE RETURN NUMBER
  // =========================================================

  Future<String> _generateReturnNumber(
      DatabaseExecutor txn,
      ) async {
    final now =
    DateTime.now();

    final prefix =
        'PR-${now.year}'
        '${now.month.toString().padLeft(2, '0')}'
        '${now.day.toString().padLeft(2, '0')}';

    final result =
    await txn.rawQuery(
      '''
      SELECT COUNT(*) AS count
      FROM purchase_returns
      WHERE returnNumber LIKE ?
      ''',
      [
        '$prefix-%',
      ],
    );

    final count =
        (result.first['count'] as num?)
            ?.toInt() ??
            0;

    final nextNumber =
        count + 1;

    return '$prefix-${nextNumber.toString().padLeft(4, '0')}';
  }

  // =========================================================
  // GET ALL PURCHASE RETURNS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getAllPurchaseReturns() async {
    final db =
    await _databaseHelper.database;

    return await db.query(
      'purchase_returns',
      orderBy: 'id DESC',
    );
  }

  // =========================================================
  // GET PURCHASE RETURN BY ID
  // =========================================================

  Future<Map<String, dynamic>?>
  getPurchaseReturnById(
      int returnId,
      ) async {
    final db =
    await _databaseHelper.database;

    final result =
    await db.query(
      'purchase_returns',
      where: 'id = ?',
      whereArgs: [
        returnId,
      ],
      limit: 1,
    );

    if (result.isEmpty) {
      return null;
    }

    return result.first;
  }

  // =========================================================
  // GET PURCHASE RETURN ITEMS
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getPurchaseReturnItems(
      int returnId,
      ) async {
    final db =
    await _databaseHelper.database;

    return await db.query(
      'purchase_return_items',
      where: 'returnId = ?',
      whereArgs: [
        returnId,
      ],
      orderBy: 'id ASC',
    );
  }

  // =========================================================
  // GET ALREADY RETURNED QUANTITY
  // =========================================================

  Future<int>
  getReturnedQuantityForPurchaseItem(
      int purchaseItemId,
      ) async {
    final db =
    await _databaseHelper.database;

    final result =
    await db.rawQuery(
      '''
      SELECT
        COALESCE(
          SUM(quantity),
          0
        ) AS returnedQuantity
      FROM purchase_return_items
      WHERE purchaseItemId = ?
      ''',
      [
        purchaseItemId,
      ],
    );

    return (result.first[
    'returnedQuantity']
    as num?)
        ?.toInt() ??
        0;
  }

  // =========================================================
  // GET AVAILABLE RETURN QUANTITY
  // =========================================================

  Future<int>
  getAvailableReturnQuantity(
      int purchaseItemId,
      ) async {
    final db =
    await _databaseHelper.database;

    final purchaseItem =
    await db.query(
      'purchase_items',
      columns: [
        'quantity',
      ],
      where: 'id = ?',
      whereArgs: [
        purchaseItemId,
      ],
      limit: 1,
    );

    if (purchaseItem.isEmpty) {
      return 0;
    }

    final purchasedQuantity =
        (purchaseItem.first[
        'quantity']
        as num?)
            ?.toInt() ??
            0;

    final returnedQuantity =
    await getReturnedQuantityForPurchaseItem(
      purchaseItemId,
    );

    final available =
        purchasedQuantity -
            returnedQuantity;

    return available < 0
        ? 0
        : available;
  }

  // =========================================================
  // GET PURCHASE ITEMS WITH RETURN INFO
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getPurchaseItemsWithReturnInfo(
      int purchaseId,
      ) async {
    final db =
    await _databaseHelper.database;

    return await db.rawQuery(
      '''
      SELECT
        pi.id,
        pi.purchaseId,
        pi.variantId,
        pi.productName,
        pi.color,
        pi.size,
        pi.sku,
        pi.barcode,
        pi.quantity,
        pi.purchasePrice,
        pi.gst,
        pi.discount,
        pi.total,

        COALESCE(
          (
            SELECT SUM(pri.quantity)
            FROM purchase_return_items pri
            WHERE pri.purchaseItemId = pi.id
          ),
          0
        ) AS returnedQuantity,

        (
          pi.quantity -
          COALESCE(
            (
              SELECT SUM(pri.quantity)
              FROM purchase_return_items pri
              WHERE pri.purchaseItemId = pi.id
            ),
            0
          )
        ) AS availableQuantity

      FROM purchase_items pi

      WHERE pi.purchaseId = ?

      ORDER BY pi.id ASC
      ''',
      [
        purchaseId,
      ],
    );
  }

  // =========================================================
  // GET PURCHASE RETURNS FOR PURCHASE
  // =========================================================

  Future<List<Map<String, dynamic>>>
  getReturnsForPurchase(
      int purchaseId,
      ) async {
    final db =
    await _databaseHelper.database;

    return await db.query(
      'purchase_returns',
      where: 'purchaseId = ?',
      whereArgs: [
        purchaseId,
      ],
      orderBy: 'id DESC',
    );
  }
}

// =============================================================
// PURCHASE RETURN ITEM DATA
// =============================================================

class PurchaseReturnItemData {
  final int purchaseItemId;
  final int variantId;

  final String productName;

  final String? color;
  final String? size;
  final String? sku;
  final String? barcode;

  final int quantity;

  final double purchasePrice;

  final double gst;
  final double discount;
  final double total;

  const PurchaseReturnItemData({
    required this.purchaseItemId,
    required this.variantId,
    required this.productName,
    this.color,
    this.size,
    this.sku,
    this.barcode,
    required this.quantity,
    required this.purchasePrice,
    required this.gst,
    required this.discount,
    required this.total,
  });
}