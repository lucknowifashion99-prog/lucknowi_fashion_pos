import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../database/database_helper.dart';
import 'shop_context_service.dart';

class DatabaseBackupService {
  DatabaseBackupService._();

  static final DatabaseBackupService instance =
  DatabaseBackupService._();

  static const String databaseFileName =
      'lucknowi_fashion.db';

  // =========================================================
  // GET LIVE DATABASE FILE
  // =========================================================

  Future<File> getDatabaseFile() async {
    final appDirectory =
    await getApplicationSupportDirectory();

    final databasePath = p.join(
      appDirectory.path,
      'databases',
      databaseFileName,
    );

    final file = File(databasePath);

    if (!await file.exists()) {
      throw Exception(
        'Database file nahi mila.',
      );
    }

    return file;
  }

  // =========================================================
  // GET BACKUP DIRECTORY
  // =========================================================

  Future<Directory> _getBackupDirectory() async {
    final documentsDirectory =
    await getApplicationDocumentsDirectory();

    final backupDirectory = Directory(
      p.join(
        documentsDirectory.path,
        'LucknowiFashion_Backups',
      ),
    );

    if (!await backupDirectory.exists()) {
      await backupDirectory.create(
        recursive: true,
      );
    }

    return backupDirectory;
  }

  // =========================================================
  // DATE
  // =========================================================

  String _dateString(DateTime now) {
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  // =========================================================
  // TIME
  // =========================================================

  String _timeString(DateTime now) {
    return '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}-'
        '${now.second.toString().padLeft(2, '0')}';
  }

  // =========================================================
  // BACKUP DATABASE
  // =========================================================

  Future<String> backupDatabase() async {
    final databaseFile =
    await getDatabaseFile();

    final backupDirectory =
    await _getBackupDirectory();

    final now = DateTime.now();

    final date =
    _dateString(now);

    final time =
    _timeString(now);

    final backupFile = File(
      p.join(
        backupDirectory.path,
        'lucknowi_fashion_backup_'
            '${date}_$time.db',
      ),
    );

    await databaseFile.copy(
      backupFile.path,
    );

    return backupFile.path;
  }

  // =========================================================
  // PICK BACKUP FILE
  // =========================================================

  Future<String?> pickBackupFile() async {
    final result =
    await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['db'],
      allowMultiple: false,
    );

    if (result == null ||
        result.files.single.path == null) {
      return null;
    }

    return result.files.single.path!;
  }

  // =========================================================
  // GET SHOP IDS FROM BACKUP
  // =========================================================

  Future<Set<String>> _getBackupShopIds(
      Database backupDatabase,
      ) async {
    final shopIds = <String>{};

    final tables = <String>[
      'categories',
      'brands',
      'colors',
      'sizes',
      'suppliers',
      'customers',
      'staff',
      'products',
      'product_variants',
      'sales',
      'sale_items',
      'sales_returns',
      'sales_return_items',
      'purchases',
      'purchase_items',
      'purchase_returns',
      'purchase_return_items',
    ];

    for (final table in tables) {
      try {
        final tableInfo =
        await backupDatabase.rawQuery(
          'PRAGMA table_info($table)',
        );

        final hasShopId =
        tableInfo.any(
              (column) =>
          column['name']?.toString() ==
              'shopId',
        );

        if (!hasShopId) {
          continue;
        }

        final rows =
        await backupDatabase.rawQuery(
          '''
          SELECT DISTINCT shopId
          FROM $table
          WHERE shopId IS NOT NULL
            AND TRIM(shopId) != ''
          ''',
        );

        for (final row in rows) {
          final shopId =
          row['shopId']?.toString().trim();

          if (shopId != null &&
              shopId.isNotEmpty) {
            shopIds.add(shopId);
          }
        }
      } catch (_) {
        // Table missing/invalid table ko simply skip karenge.
        continue;
      }
    }

    return shopIds;
  }

  // =========================================================
  // VALIDATE BACKUP
  // =========================================================

  Future<void> _validateBackupForCurrentShop(
      String selectedBackupPath,
      ) async {
    final currentShopId =
    ShopContextService.instance.requireShopId();

    Database? backupDatabase;

    try {
      // -----------------------------------------------------
      // Open backup as READ ONLY
      // -----------------------------------------------------

      backupDatabase =
      await openDatabase(
        selectedBackupPath,
        readOnly: true,
      );

      // -----------------------------------------------------
      // Check SQLite integrity
      // -----------------------------------------------------

      final integrityResult =
      await backupDatabase.rawQuery(
        'PRAGMA integrity_check',
      );

      if (integrityResult.isEmpty ||
          integrityResult.first.values.first
              ?.toString()
              .toLowerCase() !=
              'ok') {
        throw Exception(
          'Backup database corrupt hai. Restore cancel kar diya gaya.',
        );
      }

      // -----------------------------------------------------
      // Check required schema
      // -----------------------------------------------------

      final tables =
      await backupDatabase.rawQuery(
        '''
        SELECT name
        FROM sqlite_master
        WHERE type = 'table'
        ''',
      );

      final tableNames = tables
          .map(
            (row) => row['name']?.toString(),
      )
          .whereType<String>()
          .toSet();

      if (!tableNames.contains('products') ||
          !tableNames.contains('staff')) {
        throw Exception(
          'Backup valid Lucknowi Fashion database nahi hai.',
        );
      }

      // -----------------------------------------------------
      // Find shop IDs
      // -----------------------------------------------------

      final backupShopIds =
      await _getBackupShopIds(
        backupDatabase,
      );

      // -----------------------------------------------------
      // No shop ID = cannot safely identify owner
      // -----------------------------------------------------

      if (backupShopIds.isEmpty) {
        throw Exception(
          'Backup ka Shop ID identify nahi ho saka. '
              'Security ke liye restore blocked hai.',
        );
      }

      // -----------------------------------------------------
      // Multiple shops in one backup = unsafe
      // -----------------------------------------------------

      if (backupShopIds.length > 1) {
        throw Exception(
          'Backup mein multiple Shop IDs mile. '
              'Security ke liye restore blocked hai.',
        );
      }

      final backupShopId =
          backupShopIds.first;

      // -----------------------------------------------------
      // Compare current shop and backup shop
      // -----------------------------------------------------

      if (backupShopId != currentShopId) {
        throw Exception(
          'Wrong shop backup detected.\n\n'
              'Current Shop: $currentShopId\n'
              'Backup Shop: $backupShopId\n\n'
              'Is backup ko restore nahi kiya ja sakta.',
        );
      }
    } finally {
      if (backupDatabase != null &&
          backupDatabase.isOpen) {
        await backupDatabase.close();
      }
    }
  }

  // =========================================================
  // RESTORE DATABASE
  // =========================================================

  Future<void> restoreDatabase(
      String selectedBackupPath,
      ) async {
    final selectedFile =
    File(selectedBackupPath);

    // -------------------------------------------------------
    // STEP 1: Check backup exists
    // -------------------------------------------------------

    if (!await selectedFile.exists()) {
      throw Exception(
        'Selected backup file nahi mila.',
      );
    }

    // -------------------------------------------------------
    // STEP 2: Check backup size
    // -------------------------------------------------------

    final fileSize =
    await selectedFile.length();

    if (fileSize <= 0) {
      throw Exception(
        'Backup file empty hai.',
      );
    }

    // -------------------------------------------------------
    // STEP 3: Validate backup BEFORE touching live DB
    // -------------------------------------------------------

    await _validateBackupForCurrentShop(
      selectedBackupPath,
    );

    // -------------------------------------------------------
    // STEP 4: Get live database
    // -------------------------------------------------------

    final liveDatabase =
    await getDatabaseFile();

    // -------------------------------------------------------
    // STEP 5: Close current database
    // -------------------------------------------------------

    final db =
    await DatabaseHelper.instance.database;

    if (db.isOpen) {
      await db.close();
    }

    DatabaseHelper.resetDatabaseInstance();

    // -------------------------------------------------------
    // STEP 6: Safety backup BEFORE restore
    // -------------------------------------------------------

    final backupDirectory =
    await _getBackupDirectory();

    final safetyDirectory =
    Directory(
      p.join(
        backupDirectory.path,
        'BeforeRestore',
      ),
    );

    if (!await safetyDirectory.exists()) {
      await safetyDirectory.create(
        recursive: true,
      );
    }

    final now = DateTime.now();

    final date =
    _dateString(now);

    final time =
    _timeString(now);

    final safetyFile = File(
      p.join(
        safetyDirectory.path,
        'before_restore_'
            '${date}_$time.db',
      ),
    );

    if (await liveDatabase.exists()) {
      await liveDatabase.copy(
        safetyFile.path,
      );
    }

    // -------------------------------------------------------
    // STEP 7: Restore selected backup
    // -------------------------------------------------------

    try {
      await selectedFile.copy(
        liveDatabase.path,
      );
    } catch (e) {
      // -----------------------------------------------------
      // Restore failed → try to recover safety backup
      // -----------------------------------------------------

      if (await safetyFile.exists()) {
        await safetyFile.copy(
          liveDatabase.path,
        );
      }

      await DatabaseHelper.instance.database;

      throw Exception(
        'Database restore failed: $e',
      );
    }

    // -------------------------------------------------------
    // STEP 8: Reopen database
    // -------------------------------------------------------

    await DatabaseHelper.instance.database;
  }
}