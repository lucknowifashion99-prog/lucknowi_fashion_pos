import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../database/database_helper.dart';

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
  // BACKUP DATABASE
  // =========================================================

  Future<String> backupDatabase() async {
    final databaseFile =
    await getDatabaseFile();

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

    final now = DateTime.now();

    final date =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';

    final time =
        '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}-'
        '${now.second.toString().padLeft(2, '0')}';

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
  // RESTORE DATABASE
  // =========================================================

  Future<void> restoreDatabase(
      String selectedBackupPath,
      ) async {
    final selectedFile =
    File(selectedBackupPath);

    if (!await selectedFile.exists()) {
      throw Exception(
        'Selected backup file nahi mila.',
      );
    }

    final fileSize =
    await selectedFile.length();

    if (fileSize <= 0) {
      throw Exception(
        'Backup file empty hai.',
      );
    }

    // -------------------------------------------------------
    // STEP 1: Get current database
    // -------------------------------------------------------

    final liveDatabase =
    await getDatabaseFile();

    // -------------------------------------------------------
    // STEP 2: Close current database
    // -------------------------------------------------------

    final db =
    await DatabaseHelper.instance.database;

    if (db.isOpen) {
      await db.close();
    }

    // -------------------------------------------------------
    // STEP 3: Clear cached database instance
    // -------------------------------------------------------

    DatabaseHelper.resetDatabaseInstance();

    // -------------------------------------------------------
    // STEP 4: Safety backup BEFORE restore
    // -------------------------------------------------------

    final documentsDirectory =
    await getApplicationDocumentsDirectory();

    final safetyDirectory = Directory(
      p.join(
        documentsDirectory.path,
        'LucknowiFashion_Backups',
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
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';

    final time =
        '${now.hour.toString().padLeft(2, '0')}-'
        '${now.minute.toString().padLeft(2, '0')}-'
        '${now.second.toString().padLeft(2, '0')}';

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
    // STEP 5: Restore selected database
    // -------------------------------------------------------

    await selectedFile.copy(
      liveDatabase.path,
    );

    // -------------------------------------------------------
    // STEP 6: Reopen database
    // -------------------------------------------------------

    await DatabaseHelper.instance.database;
  }
}