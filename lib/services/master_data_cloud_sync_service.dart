import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../database/database_helper.dart';
import 'cloud_master_service.dart';
import 'shop_context_service.dart';

class MasterDataCloudSyncResult {
  final int uploaded;
  final int downloaded;
  final int failed;
  final List<String> errors;

  const MasterDataCloudSyncResult({
    required this.uploaded,
    required this.downloaded,
    required this.failed,
    required this.errors,
  });
}

/// Syncs the master tables that were previously stored only in SQLite.
/// Each record gets a stable cloudId so device-local SQLite IDs never
/// overwrite another device's records.
class MasterDataCloudSyncService {
  MasterDataCloudSyncService._();

  static final instance = MasterDataCloudSyncService._();

  static final _uuid = Uuid();
  static const _tables = <String, List<String>>{
    'colors': ['name', 'code', 'createdAt'],
    'sizes': ['name', 'createdAt'],
    'suppliers': [
      'name', 'phone', 'email', 'address', 'gstNumber',
      'openingBalance', 'createdAt',
    ],
    'customers': [
      'name', 'phone', 'email', 'address', 'openingBalance', 'createdAt',
    ],
  };

  final _database = DatabaseHelper.instance;
  final _cloud = CloudMasterService.instance;

  Future<MasterDataCloudSyncResult> syncAll() async {
    ShopContextService.instance.requireShopId();
    final db = await _database.database;
    var uploaded = 0;
    var downloaded = 0;
    var failed = 0;
    final errors = <String>[];

    for (final entry in _tables.entries) {
      final table = entry.key;
      final fields = entry.value;

      try {
        // Pull IDs first so legacy records on a second device can adopt the
        // existing cloud identity before they are uploaded.
        final existingCloudRows = await _cloud.getMasterRecords(table);
        final rows = await db.query(
          table,
          where: 'shopId = ?',
          whereArgs: [ShopContextService.instance.requireShopId()],
        );
        for (final row in rows) {
          try {
            var cloudId = row['cloudId']?.toString().trim() ?? '';
            if (cloudId.isEmpty) {
              final matchingCloudRow = _findCloudMatch(
                table,
                row,
                existingCloudRows,
              );
              cloudId = matchingCloudRow?['cloudId']?.toString() ?? _uuid.v4();
              await db.update(
                table,
                {'cloudId': cloudId},
                where: 'id = ? AND shopId = ?',
                whereArgs: [row['id'], ShopContextService.instance.requireShopId()],
              );
            }
            final data = <String, dynamic>{
              'cloudId': cloudId,
              'shopId': ShopContextService.instance.requireShopId(),
              for (final field in fields) field: row[field],
              'syncedAt': DateTime.now().toUtc().toIso8601String(),
            };
            await _cloud.saveMasterRecord(
              collection: table,
              cloudId: cloudId,
              data: data,
            );
            uploaded++;
          } catch (error) {
            failed++;
            errors.add('$table upload failed (local ID ${row['id']}): $error');
            debugPrint('$table upload failed (${row['id']}): $error');
          }
        }
      } catch (error) {
        failed++;
        errors.add('$table local read failed: $error');
        debugPrint('$table local read failed: $error');
      }

      try {
        final cloudRows = await _cloud.getMasterRecords(table);
        for (final cloudRow in cloudRows) {
          try {
            final cloudId = cloudRow['cloudId']?.toString().trim() ?? '';
            final name = cloudRow['name']?.toString().trim() ?? '';
            if (cloudId.isEmpty || name.isEmpty) continue;

            final byCloudId = await db.query(
              table,
              where: 'cloudId = ? AND shopId = ?',
              whereArgs: [cloudId, ShopContextService.instance.requireShopId()],
              limit: 1,
            );

            // Adopt matching pre-sync records instead of creating duplicates.
            final byIdentity = byCloudId.isEmpty
                ? await _findExisting(db, table, cloudRow)
                : <Map<String, Object?>>[];
            final existing = byCloudId.isNotEmpty ? byCloudId : byIdentity;
            final values = <String, Object?>{
              'shopId': ShopContextService.instance.requireShopId(),
              'cloudId': cloudId,
              for (final field in fields)
                field: _coerceField(table, field, cloudRow[field]),
            };

            if (existing.isEmpty) {
              await db.insert(table, values);
            } else {
              await db.update(
                table,
                values,
                where: 'id = ? AND shopId = ?',
                whereArgs: [existing.first['id'], ShopContextService.instance.requireShopId()],
              );
            }
            downloaded++;
          } catch (error) {
            failed++;
            errors.add('$table download failed: $error');
            debugPrint('$table download failed: $error');
          }
        }
      } catch (error) {
        failed++;
        errors.add('$table cloud read failed: $error');
        debugPrint('$table cloud read failed: $error');
      }
    }

    debugPrint('Master data sync: uploaded=$uploaded downloaded=$downloaded failed=$failed');
    return MasterDataCloudSyncResult(
      uploaded: uploaded,
      downloaded: downloaded,
      failed: failed,
      errors: errors,
    );
  }

  Future<void> deleteLocalRecord({
    required String table,
    required int localId,
  }) async {
    if (!_tables.containsKey(table)) throw ArgumentError.value(table, 'table');
    final db = await _database.database;
    final shopId = ShopContextService.instance.requireShopId();
    final rows = await db.query(
      table,
      columns: ['cloudId'],
      where: 'id = ? AND shopId = ?',
      whereArgs: [localId, shopId],
      limit: 1,
    );
    final cloudId = rows.isEmpty ? null : rows.first['cloudId']?.toString();
    await db.delete(
      table,
      where: 'id = ? AND shopId = ?',
      whereArgs: [localId, shopId],
    );
    if (cloudId != null && cloudId.isNotEmpty) {
      await _cloud.deleteMasterRecord(collection: table, cloudId: cloudId);
    }
  }

  Future<List<Map<String, Object?>>> _findExisting(
    dynamic db,
    String table,
    Map<String, dynamic> row,
  ) async {
    final shopId = ShopContextService.instance.requireShopId();
    final phone = row['phone']?.toString().trim() ?? '';
    if ((table == 'customers' || table == 'suppliers') && phone.isNotEmpty) {
      return db.query(
        table,
        where: 'phone = ? AND shopId = ?',
        whereArgs: [phone, shopId],
        limit: 1,
      );
    }
    final name = row['name']?.toString().trim() ?? '';
    if (name.isEmpty) return [];
    return db.query(
      table,
      where: 'LOWER(name) = LOWER(?) AND shopId = ?',
      whereArgs: [name, shopId],
      limit: 1,
    );
  }

  Map<String, dynamic>? _findCloudMatch(
    String table,
    Map<String, Object?> localRow,
    List<Map<String, dynamic>> cloudRows,
  ) {
    final localPhone = localRow['phone']?.toString().trim() ?? '';
    final localName = localRow['name']?.toString().trim().toLowerCase() ?? '';
    for (final cloudRow in cloudRows) {
      if (table == 'customers' || table == 'suppliers') {
        final cloudPhone = cloudRow['phone']?.toString().trim() ?? '';
        if (localPhone.isNotEmpty && cloudPhone == localPhone) return cloudRow;
      } else if (cloudRow['name']?.toString().trim().toLowerCase() == localName) {
        return cloudRow;
      }
    }
    return null;
  }

  Object? _coerceField(String table, String field, dynamic value) {
    if (value == null) return null;
    if (field == 'openingBalance') {
      return value is num ? value.toDouble() : double.tryParse(value.toString()) ?? 0.0;
    }
    return value;
  }
}
