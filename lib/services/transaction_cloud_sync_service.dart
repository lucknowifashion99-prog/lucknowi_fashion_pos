import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';
import 'cloud_master_service.dart';
import 'shop_context_service.dart';

class TransactionCloudSyncResult {
  final int uploaded;
  final int downloaded;
  final int failed;
  final List<String> errors;

  const TransactionCloudSyncResult({
    required this.uploaded,
    required this.downloaded,
    required this.failed,
    required this.errors,
  });
}

/// Replicates transaction history without running stock side effects a second
/// time. Inventory remains authoritative in the product/variant documents.
class TransactionCloudSyncService {
  TransactionCloudSyncService._();

  static final instance = TransactionCloudSyncService._();
  static final _uuid = Uuid();
  static const _headers = [
    'sales',
    'purchases',
    'sales_returns',
    'purchase_returns',
  ];

  final _dbHelper = DatabaseHelper.instance;
  final _cloud = CloudMasterService.instance;

  Future<TransactionCloudSyncResult> syncAll() async {
    final db = await _dbHelper.database;
    final shopId = ShopContextService.instance.requireShopId();
    var uploaded = 0;
    var downloaded = 0;
    var failed = 0;
    final errors = <String>[];

    // Parent transactions must have cloud IDs before their returns are sent.
    for (final collection in _headers) {
      final rows = await db.query(
        collection,
        where: 'shopId = ?',
        whereArgs: [shopId],
        orderBy: 'id ASC',
      );
      for (final row in rows) {
        try {
          final cloudId = await _ensureCloudId(db, collection, row, shopId);
          final payload = await _buildPayload(db, collection, row, cloudId, shopId);
          await _cloud.saveMasterRecord(
            collection: collection,
            cloudId: cloudId,
            data: {
              'cloudId': cloudId,
              'shopId': shopId,
              'payload': jsonEncode(payload),
              'syncedAt': DateTime.now().toUtc().toIso8601String(),
            },
          );
          uploaded++;
        } catch (error) {
          failed++;
          errors.add('$collection upload failed (local ID ${row['id']}): $error');
          debugPrint('$collection upload failed (local ID ${row['id']}): $error');
        }
      }
    }

    // Download in dependency order: sales and purchases before their returns.
    for (final collection in _headers) {
      try {
        final cloudRows = await _cloud.getMasterRecords(collection);
        for (final cloudRow in cloudRows) {
          try {
            final payloadValue = cloudRow['payload'];
            if (payloadValue is! String || payloadValue.isEmpty) {
              throw const FormatException('Transaction payload is missing.');
            }
            final payload = jsonDecode(payloadValue);
            if (payload is! Map<String, dynamic>) {
              throw const FormatException('Transaction payload is invalid.');
            }
            await _upsertTransaction(
              db,
              collection,
              cloudRow['cloudId']?.toString() ?? '',
              payload,
              shopId,
            );
            downloaded++;
          } catch (error) {
            failed++;
            errors.add('$collection download failed: $error');
            debugPrint('$collection download failed: $error');
          }
        }
      } catch (error) {
        failed++;
        errors.add('$collection cloud read failed: $error');
        debugPrint('$collection cloud read failed: $error');
      }
    }

    debugPrint(
      'Transaction sync: uploaded=$uploaded downloaded=$downloaded failed=$failed',
    );
    return TransactionCloudSyncResult(
      uploaded: uploaded,
      downloaded: downloaded,
      failed: failed,
      errors: errors,
    );
  }

  Future<String> _ensureCloudId(
    dynamic db,
    String table,
    Map<String, Object?> row,
    String shopId,
  ) async {
    final current = row['cloudId']?.toString().trim() ?? '';
    if (current.isNotEmpty) return current;
    final cloudId = _uuid.v4();
    await db.update(
      table,
      {'cloudId': cloudId},
      where: 'id = ? AND shopId = ?',
      whereArgs: [row['id'], shopId],
    );
    return cloudId;
  }

  Future<Map<String, dynamic>> _buildPayload(
    dynamic db,
    String table,
    Map<String, Object?> row,
    String cloudId,
    String shopId,
  ) async {
    final result = <String, dynamic>{
      for (final entry in row.entries)
        if (entry.key != 'id' && entry.key != 'shopId' && entry.key != 'cloudId')
          entry.key: entry.value,
      'cloudId': cloudId,
      'items': <Map<String, dynamic>>[],
    };

    if (table == 'sales') {
      result['customerPhone'] = await _relatedValue(
        db, 'customers', row['customerId'], 'phone', shopId,
      );
      result['staffUsername'] = await _relatedValue(
        db, 'staff', row['staffId'], 'username', shopId,
      );
      final items = await db.query(
        'sale_items',
        where: 'saleId = ? AND shopId = ?',
        whereArgs: [row['id'], shopId],
        orderBy: 'id ASC',
      );
      result['items'] = items.asMap().entries.map((entry) => {
        'lineIndex': entry.key,
        for (final field in [
          'productName', 'color', 'size', 'sku', 'barcode', 'quantity',
          'purchasePrice', 'sellingPrice', 'gst', 'discount', 'total',
        ]) field: entry.value.value[field],
      }).toList();
    } else if (table == 'purchases') {
      result['supplierPhone'] = await _relatedValue(
        db, 'suppliers', row['supplierId'], 'phone', shopId,
      );
      final items = await db.query(
        'purchase_items',
        where: 'purchaseId = ? AND shopId = ?',
        whereArgs: [row['id'], shopId],
        orderBy: 'id ASC',
      );
      result['items'] = items.asMap().entries.map((entry) => {
        'lineIndex': entry.key,
        for (final field in [
          'productName', 'color', 'size', 'sku', 'barcode', 'quantity',
          'purchasePrice', 'sellingPrice', 'gst', 'discount', 'total',
        ]) field: entry.value.value[field],
      }).toList();
    } else if (table == 'sales_returns') {
      final sale = await _getById(db, 'sales', row['saleId'], shopId);
      if (sale == null) throw StateError('Original sale is missing.');
      final parentCloudId = sale['cloudId']?.toString() ?? '';
      if (parentCloudId.isEmpty) throw StateError('Original sale has no cloud ID.');
      result['saleCloudId'] = parentCloudId;
      result['customerPhone'] = await _relatedValue(
        db, 'customers', row['customerId'], 'phone', shopId,
      );
      result['staffUsername'] = await _relatedValue(
        db, 'staff', row['staffId'], 'username', shopId,
      );
      final saleItems = await db.query(
        'sale_items',
        where: 'saleId = ? AND shopId = ?',
        whereArgs: [row['saleId'], shopId],
        orderBy: 'id ASC',
      );
      final saleItemIndex = <int, int>{
        for (var i = 0; i < saleItems.length; i++)
          (saleItems[i]['id'] as num).toInt(): i,
      };
      final items = await db.query(
        'sales_return_items',
        where: 'returnId = ? AND shopId = ?',
        whereArgs: [row['id'], shopId],
        orderBy: 'id ASC',
      );
      result['items'] = items.map((item) {
        final sourceIndex = saleItemIndex[(item['saleItemId'] as num).toInt()];
        if (sourceIndex == null) throw StateError('Returned sale item is missing.');
        return {
          'saleItemIndex': sourceIndex,
          for (final field in [
            'productName', 'color', 'size', 'sku', 'barcode', 'quantity',
            'sellingPrice', 'gst', 'discount', 'total',
          ]) field: item[field],
        };
      }).toList();
    } else if (table == 'purchase_returns') {
      final purchase = await _getById(db, 'purchases', row['purchaseId'], shopId);
      if (purchase == null) throw StateError('Original purchase is missing.');
      final parentCloudId = purchase['cloudId']?.toString() ?? '';
      if (parentCloudId.isEmpty) throw StateError('Original purchase has no cloud ID.');
      result['purchaseCloudId'] = parentCloudId;
      result['supplierPhone'] = await _relatedValue(
        db, 'suppliers', row['supplierId'], 'phone', shopId,
      );
      final purchaseItems = await db.query(
        'purchase_items',
        where: 'purchaseId = ? AND shopId = ?',
        whereArgs: [row['purchaseId'], shopId],
        orderBy: 'id ASC',
      );
      final itemIndexes = <int, int>{
        for (var i = 0; i < purchaseItems.length; i++)
          (purchaseItems[i]['id'] as num).toInt(): i,
      };
      final items = await db.query(
        'purchase_return_items',
        where: 'returnId = ? AND shopId = ?',
        whereArgs: [row['id'], shopId],
        orderBy: 'id ASC',
      );
      result['items'] = items.map((item) {
        final sourceIndex = itemIndexes[(item['purchaseItemId'] as num).toInt()];
        if (sourceIndex == null) throw StateError('Returned purchase item is missing.');
        return {
          'purchaseItemIndex': sourceIndex,
          for (final field in [
            'productName', 'color', 'size', 'sku', 'barcode', 'quantity',
            'purchasePrice', 'sellingPrice', 'gst', 'discount', 'total',
          ]) field: item[field],
        };
      }).toList();
    }

    return result;
  }

  Future<void> _upsertTransaction(
    dynamic db,
    String table,
    String cloudId,
    Map<String, dynamic> payload,
    String shopId,
  ) async {
    if (cloudId.isEmpty) throw StateError('Cloud transaction ID is missing.');
    final headers = await db.query(
      table,
      where: 'cloudId = ? AND shopId = ?',
      whereArgs: [cloudId, shopId],
      limit: 1,
    );
    final naturalMatch = headers.isEmpty
        ? await _findHeaderByNumber(db, table, payload, shopId)
        : <Map<String, Object?>>[];
    final existing = headers.isNotEmpty ? headers : naturalMatch;

    if (table == 'sales') {
      final values = {
        'shopId': shopId,
        'cloudId': cloudId,
        'billNumber': payload['billNumber']?.toString() ?? '',
        'customerId': await _findRelatedId(
          db, 'customers', payload['customerPhone'], shopId,
        ),
        'staffId': await _findStaffId(db, payload['staffUsername'], shopId),
        'subtotal': _number(payload['subtotal']),
        'discount': _number(payload['discount']),
        'gst': _number(payload['gst']),
        'grandTotal': _number(payload['grandTotal']),
        'paymentMethod': payload['paymentMethod']?.toString() ?? 'Cash',
        'paymentStatus': payload['paymentStatus']?.toString() ?? 'Paid',
        'createdAt': payload['createdAt']?.toString() ?? '',
      };
      final saleId = await _writeHeader(db, table, existing, values);
      await _upsertSaleItems(db, saleId, payload['items'], shopId);
    } else if (table == 'purchases') {
      final values = {
        'shopId': shopId,
        'cloudId': cloudId,
        'purchaseNumber': payload['purchaseNumber']?.toString() ?? '',
        'supplierId': await _findRelatedId(
          db, 'suppliers', payload['supplierPhone'], shopId,
        ),
        'subtotal': _number(payload['subtotal']),
        'discount': _number(payload['discount']),
        'gst': _number(payload['gst']),
        'grandTotal': _number(payload['grandTotal']),
        'paymentMethod': payload['paymentMethod']?.toString() ?? 'Cash',
        'paymentStatus': payload['paymentStatus']?.toString() ?? 'Paid',
        'createdAt': payload['createdAt']?.toString() ?? '',
      };
      final purchaseId = await _writeHeader(db, table, existing, values);
      await _upsertPurchaseItems(db, purchaseId, payload['items'], shopId);
    } else if (table == 'sales_returns') {
      final parent = await _findHeaderByCloudId(
        db, 'sales', payload['saleCloudId']?.toString(), shopId,
      );
      if (parent == null) throw StateError('Original sale has not synced yet.');
      final values = {
        'shopId': shopId,
        'cloudId': cloudId,
        'returnNumber': payload['returnNumber']?.toString() ?? '',
        'saleId': parent['id'],
        'customerId': await _findRelatedId(
          db, 'customers', payload['customerPhone'], shopId,
        ),
        'staffId': await _findStaffId(db, payload['staffUsername'], shopId),
        'totalAmount': _number(payload['totalAmount']),
        'refundMethod': payload['refundMethod']?.toString() ?? 'Cash',
        'reason': payload['reason']?.toString(),
        'createdAt': payload['createdAt']?.toString() ?? '',
      };
      final returnId = await _writeHeader(db, table, existing, values);
      await _upsertSalesReturnItems(db, returnId, parent, payload['items'], shopId);
    } else {
      final parent = await _findHeaderByCloudId(
        db, 'purchases', payload['purchaseCloudId']?.toString(), shopId,
      );
      if (parent == null) throw StateError('Original purchase has not synced yet.');
      final values = {
        'shopId': shopId,
        'cloudId': cloudId,
        'returnNumber': payload['returnNumber']?.toString() ?? '',
        'purchaseId': parent['id'],
        'supplierId': await _findRelatedId(
          db, 'suppliers', payload['supplierPhone'], shopId,
        ),
        'totalAmount': _number(payload['totalAmount']),
        'refundMethod': payload['refundMethod']?.toString() ?? 'Cash',
        'reason': payload['reason']?.toString(),
        'createdAt': payload['createdAt']?.toString() ?? '',
      };
      final returnId = await _writeHeader(db, table, existing, values);
      await _upsertPurchaseReturnItems(db, returnId, parent, payload['items'], shopId);
    }
  }

  Future<int> _writeHeader(
    dynamic db,
    String table,
    List<Map<String, Object?>> matches,
    Map<String, Object?> values,
  ) async {
    if (matches.isNotEmpty) {
      final id = (matches.first['id'] as num).toInt();
      await db.update(table, values, where: 'id = ?', whereArgs: [id]);
      return id;
    }
    return db.insert(table, values);
  }

  Future<List<Map<String, Object?>>> _findHeaderByNumber(
    dynamic db,
    String table,
    Map<String, dynamic> payload,
    String shopId,
  ) async {
    final numberField = switch (table) {
      'sales' => 'billNumber',
      'purchases' => 'purchaseNumber',
      _ => 'returnNumber',
    };
    final number = payload[numberField]?.toString() ?? '';
    if (number.isEmpty) return [];
    return db.query(
      table,
      where: '$numberField = ? AND createdAt = ? AND shopId = ?',
      whereArgs: [number, payload['createdAt'], shopId],
      limit: 1,
    );
  }

  Future<void> _upsertSaleItems(
    dynamic db,
    int saleId,
    dynamic rawItems,
    String shopId,
  ) async {
    final items = _asMaps(rawItems);
    final old = await db.query(
      'sale_items', where: 'saleId = ? AND shopId = ?',
      whereArgs: [saleId, shopId], orderBy: 'id ASC',
    );
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final values = await _saleItemValues(db, item, saleId, shopId);
      if (i < old.length) {
        await db.update('sale_items', values, where: 'id = ?', whereArgs: [old[i]['id']]);
      } else {
        await db.insert('sale_items', values);
      }
    }
  }

  Future<Map<String, Object?>> _saleItemValues(
    dynamic db,
    Map<String, dynamic> item,
    int saleId,
    String shopId,
  ) async => {
    'shopId': shopId,
    'saleId': saleId,
    'variantId': await _findVariantId(db, item, shopId),
    'productName': item['productName']?.toString() ?? '',
    'color': item['color'], 'size': item['size'], 'sku': item['sku'],
    'barcode': item['barcode'], 'quantity': _integer(item['quantity']),
    'purchasePrice': _number(item['purchasePrice']),
    'sellingPrice': _number(item['sellingPrice']), 'gst': _number(item['gst']),
    'discount': _number(item['discount']), 'total': _number(item['total']),
  };

  Future<void> _upsertPurchaseItems(
    dynamic db,
    int purchaseId,
    dynamic rawItems,
    String shopId,
  ) async {
    final items = _asMaps(rawItems);
    final old = await db.query(
      'purchase_items', where: 'purchaseId = ? AND shopId = ?',
      whereArgs: [purchaseId, shopId], orderBy: 'id ASC',
    );
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final values = {
        'shopId': shopId, 'purchaseId': purchaseId,
        'variantId': await _findVariantId(db, item, shopId),
        'productName': item['productName']?.toString() ?? '',
        'color': item['color'], 'size': item['size'], 'sku': item['sku'],
        'barcode': item['barcode'], 'quantity': _integer(item['quantity']),
        'purchasePrice': _number(item['purchasePrice']),
        'sellingPrice': _number(item['sellingPrice']), 'gst': _number(item['gst']),
        'discount': _number(item['discount']), 'total': _number(item['total']),
      };
      if (i < old.length) {
        await db.update('purchase_items', values, where: 'id = ?', whereArgs: [old[i]['id']]);
      } else {
        await db.insert('purchase_items', values);
      }
    }
  }

  Future<void> _upsertSalesReturnItems(
    dynamic db,
    int returnId,
    Map<String, Object?> sale,
    dynamic rawItems,
    String shopId,
  ) async {
    final saleItems = await db.query(
      'sale_items', where: 'saleId = ? AND shopId = ?',
      whereArgs: [sale['id'], shopId], orderBy: 'id ASC',
    );
    final items = _asMaps(rawItems);
    final old = await db.query(
      'sales_return_items', where: 'returnId = ? AND shopId = ?',
      whereArgs: [returnId, shopId], orderBy: 'id ASC',
    );
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final sourceIndex = _integer(item['saleItemIndex']);
      if (sourceIndex < 0 || sourceIndex >= saleItems.length) {
        throw StateError('Original sale item index is missing.');
      }
      final values = {
        'shopId': shopId, 'returnId': returnId,
        'saleItemId': saleItems[sourceIndex]['id'],
        'variantId': await _findVariantId(db, item, shopId),
        'productName': item['productName']?.toString() ?? '',
        'color': item['color'], 'size': item['size'], 'sku': item['sku'],
        'barcode': item['barcode'], 'quantity': _integer(item['quantity']),
        'sellingPrice': _number(item['sellingPrice']), 'gst': _number(item['gst']),
        'discount': _number(item['discount']), 'total': _number(item['total']),
      };
      if (i < old.length) {
        await db.update('sales_return_items', values, where: 'id = ?', whereArgs: [old[i]['id']]);
      } else {
        await db.insert('sales_return_items', values);
      }
    }
  }

  Future<void> _upsertPurchaseReturnItems(
    dynamic db,
    int returnId,
    Map<String, Object?> purchase,
    dynamic rawItems,
    String shopId,
  ) async {
    final purchaseItems = await db.query(
      'purchase_items', where: 'purchaseId = ? AND shopId = ?',
      whereArgs: [purchase['id'], shopId], orderBy: 'id ASC',
    );
    final items = _asMaps(rawItems);
    final old = await db.query(
      'purchase_return_items', where: 'returnId = ? AND shopId = ?',
      whereArgs: [returnId, shopId], orderBy: 'id ASC',
    );
    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final sourceIndex = _integer(item['purchaseItemIndex']);
      if (sourceIndex < 0 || sourceIndex >= purchaseItems.length) {
        throw StateError('Original purchase item index is missing.');
      }
      final values = {
        'shopId': shopId, 'returnId': returnId,
        'purchaseItemId': purchaseItems[sourceIndex]['id'],
        'variantId': await _findVariantId(db, item, shopId),
        'productName': item['productName']?.toString() ?? '',
        'color': item['color'], 'size': item['size'], 'sku': item['sku'],
        'barcode': item['barcode'], 'quantity': _integer(item['quantity']),
        'purchasePrice': _number(item['purchasePrice']),
        'sellingPrice': _number(item['sellingPrice']), 'gst': _number(item['gst']),
        'discount': _number(item['discount']), 'total': _number(item['total']),
      };
      if (i < old.length) {
        await db.update('purchase_return_items', values, where: 'id = ?', whereArgs: [old[i]['id']]);
      } else {
        await db.insert('purchase_return_items', values);
      }
    }
  }

  Future<int> _findVariantId(
    dynamic db,
    Map<String, dynamic> item,
    String shopId,
  ) async {
    for (final field in ['barcode', 'sku']) {
      final key = item[field]?.toString().trim() ?? '';
      if (key.isEmpty) continue;
      final rows = await db.query(
        'product_variants', where: '$field = ? AND shopId = ?',
        whereArgs: [key, shopId], columns: ['id'], limit: 1,
      );
      if (rows.isNotEmpty) return (rows.first['id'] as num).toInt();
    }
    final name = item['productName']?.toString().trim() ?? '';
    final rows = await db.rawQuery(
      '''SELECT v.id FROM product_variants v
         JOIN products p ON p.id = v.productId AND p.shopId = v.shopId
         WHERE p.shopId = ? AND LOWER(p.name) = LOWER(?)
           AND COALESCE(v.color, '') = COALESCE(?, '')
           AND COALESCE(v.size, '') = COALESCE(?, '') LIMIT 1''',
      [shopId, name, item['color'], item['size']],
    );
    if (rows.isEmpty) throw StateError('Matching product variant not found for $name.');
    return (rows.first['id'] as num).toInt();
  }

  Future<Map<String, Object?>?> _getById(
    dynamic db, String table, dynamic id, String shopId,
  ) async {
    if (id == null) return null;
    final rows = await db.query(
      table, where: 'id = ? AND shopId = ?', whereArgs: [id, shopId], limit: 1,
    );
    return rows.isEmpty ? null : rows.first as Map<String, Object?>;
  }

  Future<Map<String, Object?>?> _findHeaderByCloudId(
    dynamic db, String table, String? cloudId, String shopId,
  ) async {
    if (cloudId == null || cloudId.isEmpty) return null;
    final rows = await db.query(
      table, where: 'cloudId = ? AND shopId = ?', whereArgs: [cloudId, shopId], limit: 1,
    );
    return rows.isEmpty ? null : rows.first as Map<String, Object?>;
  }

  Future<dynamic> _relatedValue(
    dynamic db, String table, dynamic id, String field, String shopId,
  ) async {
    final row = await _getById(db, table, id, shopId);
    return row?[field];
  }

  Future<dynamic> _findRelatedId(
    dynamic db, String table, dynamic phone, String shopId,
  ) async {
    final value = phone?.toString().trim() ?? '';
    if (value.isEmpty) return null;
    final rows = await db.query(
      table, columns: ['id'], where: 'phone = ? AND shopId = ?',
      whereArgs: [value, shopId], limit: 1,
    );
    return rows.isEmpty ? null : rows.first['id'];
  }

  Future<dynamic> _findStaffId(
    dynamic db, dynamic username, String shopId,
  ) async {
    final value = username?.toString().trim() ?? '';
    if (value.isEmpty) return null;
    final rows = await db.query(
      'staff', columns: ['id'], where: 'username = ? AND shopId = ?',
      whereArgs: [value, shopId], limit: 1,
    );
    return rows.isEmpty ? null : rows.first['id'];
  }

  List<Map<String, dynamic>> _asMaps(dynamic value) {
    if (value is! List) return [];
    return value.whereType<Map>().map((row) => Map<String, dynamic>.from(row)).toList();
  }

  double _number(dynamic value) => value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '') ?? 0;
  int _integer(dynamic value) => value is num ? value.toInt() : int.tryParse(value?.toString() ?? '') ?? 0;
}
