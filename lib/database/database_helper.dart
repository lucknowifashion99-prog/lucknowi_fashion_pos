import 'dart:io';

import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  DatabaseHelper._internal();

  static final DatabaseHelper instance =
  DatabaseHelper._internal();

  static Database? _database;

  // =========================================================
  // DATABASE GETTER
  // =========================================================

  Future<Database> get database async {
    if (_database != null) {
      return _database!;
    }

    _database = await _initDatabase();
    return _database!;
  }

  // =========================================================
  // RESET DATABASE INSTANCE
  // =========================================================

  static void resetDatabaseInstance() {
    _database = null;
  }

  // =========================================================
  // INIT DATABASE
  // =========================================================

  Future<Database> _initDatabase() async {
    final appDirectory =
    await getApplicationSupportDirectory();

    final databaseDirectory = Directory(
      join(
        appDirectory.path,
        'databases',
      ),
    );

    if (!await databaseDirectory.exists()) {
      await databaseDirectory.create(
        recursive: true,
      );
    }

    final path = join(
      databaseDirectory.path,
      'lucknowi_fashion.db',
    );

    print(
      'PERMANENT DATABASE PATH: $path',
    );

    return await openDatabase(
      path,

      // =====================================================
      // DATABASE VERSION
      // =====================================================

      version: 28,

      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // =========================================================
  // CONFIGURE
  // =========================================================

  Future<void> _onConfigure(
      Database db,
      ) async {
    await db.execute(
      'PRAGMA foreign_keys = ON',
    );
  }

  // =========================================================
  // CREATE DATABASE
  // =========================================================

  Future<void> _onCreate(
      Database db,
      int version,
      ) async {
    await _createCategoriesTable(db);
    await _createBrandsTable(db);
    await _createColorsTable(db);
    await _createSizesTable(db);

    await _createSuppliersTable(db);
    await _createCustomersTable(db);
    await _createStaffTable(db);
    await _createStaffPermissionsTable(db);

    await _createProductsTable(db);
    await _createProductVariantsTable(db);

    await _createSalesTable(db);
    await _createSaleItemsTable(db);

    await _createSalesReturnsTable(db);
    await _createSalesReturnItemsTable(db);

    await _createPurchasesTable(db);
    await _createPurchaseItemsTable(db);

    await _createPurchaseReturnsTable(db);
    await _createPurchaseReturnItemsTable(db);
  }

  // =========================================================
  // DATABASE UPGRADE
  // =========================================================

  Future<void> _onUpgrade(
      Database db,
      int oldVersion,
      int newVersion,
      ) async {
    print(
      'DATABASE MIGRATION: $oldVersion -> $newVersion',
    );

    // =======================================================
    // IMPORTANT
    // =======================================================

    await db.execute(
      'PRAGMA defer_foreign_keys = ON',
    );

    // =======================================================
    // VERSION 5
    // SALES
    // =======================================================

    if (oldVersion < 5) {
      await _createSalesTable(db);
      await _createSaleItemsTable(db);
    }

    // =======================================================
    // VERSION 6
    // PURCHASE
    // =======================================================

    if (oldVersion < 6) {
      await _createPurchasesTable(db);
      await _createPurchaseItemsTable(db);
    }

    // =======================================================
    // VERSION 7
    // STAFF-WISE SALES
    // =======================================================

    if (oldVersion < 7) {
      final columns = await db.rawQuery(
        'PRAGMA table_info(sales)',
      );

      final hasStaffId = columns.any(
            (column) =>
        column['name']?.toString() == 'staffId',
      );

      if (!hasStaffId) {
        await db.execute('''
          ALTER TABLE sales
          ADD COLUMN staffId INTEGER
        ''');
      }
    }

    // =======================================================
    // VERSION 8
    // ENSURE STAFF ID EXISTS
    // =======================================================

    if (oldVersion < 8) {
      final columns = await db.rawQuery(
        'PRAGMA table_info(sales)',
      );

      final hasStaffId = columns.any(
            (column) =>
        column['name']?.toString() == 'staffId',
      );

      if (!hasStaffId) {
        await db.execute('''
          ALTER TABLE sales
          ADD COLUMN staffId INTEGER
        ''');
      }
    }

    // =======================================================
    // VERSION 9
    // SALES RETURNS
    // =======================================================

    if (oldVersion < 9) {
      await _createSalesReturnsTable(db);
      await _createSalesReturnItemsTable(db);
    }

    // =======================================================
    // VERSION 10
    // PURCHASE RETURNS
    // =======================================================

    if (oldVersion < 10) {
      await _createPurchaseReturnsTable(db);
      await _createPurchaseReturnItemsTable(db);
    }

    // =======================================================
    // VERSION 11
    // FIREBASE STAFF AUTH
    // =======================================================

    if (oldVersion < 11) {
      final columns = await db.rawQuery(
        'PRAGMA table_info(staff)',
      );

      final hasPhoneNumber = columns.any(
            (column) =>
        column['name']?.toString() ==
            'phoneNumber',
      );

      final hasFirebaseUid = columns.any(
            (column) =>
        column['name']?.toString() ==
            'firebaseUid',
      );

      if (!hasPhoneNumber) {
        await db.execute('''
          ALTER TABLE staff
          ADD COLUMN phoneNumber TEXT
        ''');
      }

      if (!hasFirebaseUid) {
        await db.execute('''
          ALTER TABLE staff
          ADD COLUMN firebaseUid TEXT
        ''');
      }
    }

    // =======================================================
    // VERSION 12
    // FIREBASE CLOUD IDs
    // =======================================================

    if (oldVersion < 12) {
      final categoryColumns = await db.rawQuery(
        'PRAGMA table_info(categories)',
      );

      final hasCategoryCloudId =
      categoryColumns.any(
            (column) =>
        column['name']?.toString() ==
            'cloudId',
      );

      if (!hasCategoryCloudId) {
        await db.execute('''
          ALTER TABLE categories
          ADD COLUMN cloudId TEXT
        ''');
      }

      final brandColumns = await db.rawQuery(
        'PRAGMA table_info(brands)',
      );

      final hasBrandCloudId =
      brandColumns.any(
            (column) =>
        column['name']?.toString() ==
            'cloudId',
      );

      if (!hasBrandCloudId) {
        await db.execute('''
          ALTER TABLE brands
          ADD COLUMN cloudId TEXT
        ''');
      }

      final productColumns = await db.rawQuery(
        'PRAGMA table_info(products)',
      );

      final hasProductCloudId =
      productColumns.any(
            (column) =>
        column['name']?.toString() ==
            'cloudId',
      );

      if (!hasProductCloudId) {
        await db.execute('''
          ALTER TABLE products
          ADD COLUMN cloudId TEXT
        ''');
      }

      final variantColumns = await db.rawQuery(
        'PRAGMA table_info(product_variants)',
      );

      final hasVariantCloudId =
      variantColumns.any(
            (column) =>
        column['name']?.toString() ==
            'cloudId',
      );

      if (!hasVariantCloudId) {
        await db.execute('''
          ALTER TABLE product_variants
          ADD COLUMN cloudId TEXT
        ''');
      }
    }

    // =======================================================
    // VERSION 13
    // PRODUCT SHOP ISOLATION
    // =======================================================

    if (oldVersion < 13) {
      final productColumns = await db.rawQuery(
        'PRAGMA table_info(products)',
      );

      final hasProductShopId =
      productColumns.any(
            (column) =>
        column['name']?.toString() ==
            'shopId',
      );

      if (!hasProductShopId) {
        await db.execute('''
          ALTER TABLE products
          ADD COLUMN shopId TEXT
        ''');
      }

      final variantColumns = await db.rawQuery(
        'PRAGMA table_info(product_variants)',
      );

      final hasVariantShopId =
      variantColumns.any(
            (column) =>
        column['name']?.toString() ==
            'shopId',
      );

      if (!hasVariantShopId) {
        await db.execute('''
          ALTER TABLE product_variants
          ADD COLUMN shopId TEXT
        ''');
      }
    }

    // =======================================================
    // VERSION 14
    // CUSTOMER SHOP ISOLATION
    // =======================================================

    if (oldVersion < 14) {
      final customerColumns = await db.rawQuery(
        'PRAGMA table_info(customers)',
      );

      final hasCustomerShopId =
      customerColumns.any(
            (column) =>
        column['name']?.toString() ==
            'shopId',
      );

      if (!hasCustomerShopId) {
        await db.execute('''
          ALTER TABLE customers
          ADD COLUMN shopId TEXT
        ''');
      }
    }

    // =======================================================
    // VERSION 15
    // SUPPLIER SHOP ISOLATION
    // =======================================================

    if (oldVersion < 15) {
      final supplierColumns = await db.rawQuery(
        'PRAGMA table_info(suppliers)',
      );

      final hasSupplierShopId =
      supplierColumns.any(
            (column) =>
        column['name']?.toString() ==
            'shopId',
      );

      if (!hasSupplierShopId) {
        await db.execute('''
          ALTER TABLE suppliers
          ADD COLUMN shopId TEXT
        ''');
      }
    }

    // =======================================================
    // VERSION 16
    // CATEGORY SHOP ISOLATION
    // =======================================================

    if (oldVersion < 16) {
      await _rebuildCategoriesTable(db);
    }

    // =======================================================
    // VERSION 17
    // BRAND SHOP ISOLATION
    // =======================================================

    if (oldVersion < 17) {
      await _rebuildBrandsTable(db);
    }

    // =======================================================
    // VERSION 18
    // COLOR SHOP ISOLATION
    // =======================================================

    if (oldVersion < 18) {
      await _rebuildColorsTable(db);
    }

    // =======================================================
    // VERSION 19
    // SIZE SHOP ISOLATION
    // =======================================================

    if (oldVersion < 19) {
      await _rebuildSizesTable(db);
    }

    // =======================================================
    // VERSION 20
    // STAFF SHOP ISOLATION
    // =======================================================

    if (oldVersion < 20) {
      await _rebuildStaffTable(db);
    }

    // =======================================================
    // VERSION 21
    // MIGRATION REPAIR / VALIDATION
    // =======================================================

    if (oldVersion < 21) {
      print(
        'DATABASE VERSION 21: FK migration repair check',
      );
    }

    // =======================================================
    // VERSION 22
    // TRANSACTION SHOP ISOLATION
    // =======================================================

    if (oldVersion < 22) {
      print(
        'DATABASE VERSION 22: Transaction shop isolation migration',
      );

      await _addShopIdToTransactionTables(db);

      print(
        'DATABASE VERSION 22: Transaction shop isolation complete',
      );
    }

    // =======================================================
    // VERSION 23
    // STAFF PERMISSIONS
    // =======================================================

    if (oldVersion < 23) {
      print(
        'DATABASE VERSION 23: Creating staff permissions table',
      );

      await _createStaffPermissionsTable(db);

      print(
        'DATABASE VERSION 23: Staff permissions table created',
      );
    }

    // =======================================================
    // VERSION 24
    // PRODUCT DETAIL FIELDS
    // =======================================================

    if (oldVersion < 24) {
      print(
        'DATABASE VERSION 24: Adding product detail columns',
      );

      final productColumns = await db.rawQuery(
        'PRAGMA table_info(products)',
      );

      final existingColumns = productColumns
          .map(
            (column) =>
            column['name']?.toString(),
      )
          .whereType<String>()
          .toSet();

      if (!existingColumns.contains('department')) {
        await db.execute('''
          ALTER TABLE products
          ADD COLUMN department TEXT
        ''');

        print(
          'DATABASE V24: Added department',
        );
      }

      if (!existingColumns.contains('hsn')) {
        await db.execute('''
          ALTER TABLE products
          ADD COLUMN hsn TEXT
        ''');

        print(
          'DATABASE V24: Added hsn',
        );
      }

      if (!existingColumns.contains('gst')) {
        await db.execute('''
          ALTER TABLE products
          ADD COLUMN gst REAL NOT NULL DEFAULT 0
        ''');

        print(
          'DATABASE V24: Added gst',
        );
      }

      if (!existingColumns.contains('description')) {
        await db.execute('''
          ALTER TABLE products
          ADD COLUMN description TEXT
        ''');

        print(
          'DATABASE V24: Added description',
        );
      }

      if (!existingColumns.contains('updatedAt')) {
        await db.execute('''
          ALTER TABLE products
          ADD COLUMN updatedAt TEXT
        ''');

        print(
          'DATABASE V24: Added updatedAt',
        );
      }

      print(
        'DATABASE VERSION 24: Product detail migration complete',
      );
    }

    // =======================================================
// VERSION 25
// PRODUCT VARIANT DETAIL COLUMNS
// =======================================================

    if (oldVersion < 25) {
      print(
        'DATABASE VERSION 25: Adding product variant detail columns',
      );

      final variantColumns = await db.rawQuery(
        'PRAGMA table_info(product_variants)',
      );

      final existingColumns = variantColumns
          .map(
            (column) => column['name']?.toString(),
      )
          .whereType<String>()
          .toSet();

      if (!existingColumns.contains('image')) {
        await db.execute('''
      ALTER TABLE product_variants
      ADD COLUMN image TEXT
    ''');

        print(
          'DATABASE V25: Added image',
        );
      }

      if (!existingColumns.contains('isActive')) {
        await db.execute('''
      ALTER TABLE product_variants
      ADD COLUMN isActive INTEGER NOT NULL DEFAULT 1
    ''');

        print(
          'DATABASE V25: Added isActive',
        );
      }

      print(
        'DATABASE VERSION 25: Product variant migration complete',
      );
    }

    // =======================================================
// VERSION 26
// PRODUCT VARIANT CREATED AT
// =======================================================

    if (oldVersion < 26) {
      print(
        'DATABASE VERSION 26: Checking product_variants.createdAt',
      );

      final variantColumns = await db.rawQuery(
        'PRAGMA table_info(product_variants)',
      );

      final hasCreatedAt = variantColumns.any(
            (column) =>
        column['name']?.toString() == 'createdAt',
      );

      if (!hasCreatedAt) {
        await db.execute('''
      ALTER TABLE product_variants
      ADD COLUMN createdAt TEXT
    ''');

        print(
          'DATABASE V26: Added createdAt to product_variants',
        );
      } else {
        print(
          'DATABASE V26: product_variants.createdAt already exists',
        );
      }

      print(
        'DATABASE VERSION 26: Product variant createdAt migration complete',
      );
    }

    if (oldVersion < 27) {
      for (final table in [
        'colors',
        'sizes',
        'suppliers',
        'customers',
      ]) {
        final columns = await db.rawQuery(
          'PRAGMA table_info($table)',
        );
        if (!columns.any((column) => column['name'] == 'cloudId')) {
          await db.execute('ALTER TABLE $table ADD COLUMN cloudId TEXT');
        }
      }
    }

    if (oldVersion < 28) {
      for (final table in [
        'sales',
        'purchases',
        'sales_returns',
        'purchase_returns',
      ]) {
        final columns = await db.rawQuery('PRAGMA table_info($table)');
        if (!columns.any((column) => column['name'] == 'cloudId')) {
          await db.execute('ALTER TABLE $table ADD COLUMN cloudId TEXT');
        }
      }
    }

    // =======================================================
    // FOREIGN KEY CHECK
    // =======================================================

    final foreignKeyErrors =
    await db.rawQuery(
      'PRAGMA foreign_key_check',
    );

    if (foreignKeyErrors.isEmpty) {
      print(
        'DATABASE MIGRATION: Foreign key check PASSED',
      );
    } else {
      print(
        'DATABASE MIGRATION: Foreign key issues found:',
      );

      for (final error in foreignKeyErrors) {
        print(
          'FOREIGN KEY ERROR: $error',
        );
      }
    }

    // =======================================================
    // RESET DEFERRED FK BOOKKEEPING
    // =======================================================

    await db.execute(
      'PRAGMA defer_foreign_keys = OFF',
    );

    print(
      'DATABASE MIGRATION FINISHED',
    );
  }

  // =========================================================
  // VERSION 22
  // ADD SHOP ID TO TRANSACTION TABLES
  // =========================================================

  Future<void> _addShopIdToTransactionTables(
      Database db,
      ) async {
    final tables = [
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
      final columns = await db.rawQuery(
        'PRAGMA table_info($table)',
      );

      final hasShopId = columns.any(
            (column) =>
        column['name']?.toString() ==
            'shopId',
      );

      if (!hasShopId) {
        await db.execute('''
          ALTER TABLE $table
          ADD COLUMN shopId TEXT
        ''');

        print(
          'DATABASE V22: Added shopId to $table',
        );
      } else {
        print(
          'DATABASE V22: shopId already exists in $table',
        );
      }
    }
  }

  // =========================================================
  // REBUILD CATEGORIES
  // =========================================================

  Future<void> _rebuildCategoriesTable(
      Database db,
      ) async {
    print(
      'Migrating categories table...',
    );

    await db.execute('''
      CREATE TABLE categories_new(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        image TEXT,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');

    await db.execute('''
      INSERT INTO categories_new
      (
        id,
        shopId,
        name,
        image,
        createdAt,
        cloudId
      )
      SELECT
        id,
        NULL,
        name,
        image,
        createdAt,
        cloudId
      FROM categories
    ''');

    await db.execute(
      'DROP TABLE categories',
    );

    await db.execute(
      'ALTER TABLE categories_new '
          'RENAME TO categories',
    );

    await db.execute('''
      CREATE UNIQUE INDEX
      IF NOT EXISTS idx_categories_shop_name
      ON categories(shopId, name)
    ''');

    print(
      'Categories migration complete',
    );
  }

  // =========================================================
  // REBUILD BRANDS
  // =========================================================

  Future<void> _rebuildBrandsTable(
      Database db,
      ) async {
    print(
      'Migrating brands table...',
    );

    await db.execute('''
      CREATE TABLE brands_new(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');

    await db.execute('''
      INSERT INTO brands_new
      (
        id,
        shopId,
        name,
        createdAt,
        cloudId
      )
      SELECT
        id,
        NULL,
        name,
        createdAt,
        cloudId
      FROM brands
    ''');

    await db.execute(
      'DROP TABLE brands',
    );

    await db.execute(
      'ALTER TABLE brands_new '
          'RENAME TO brands',
    );

    await db.execute('''
      CREATE UNIQUE INDEX
      IF NOT EXISTS idx_brands_shop_name
      ON brands(shopId, name)
    ''');

    print(
      'Brands migration complete',
    );
  }

  // =========================================================
  // REBUILD COLORS
  // =========================================================

  Future<void> _rebuildColorsTable(
      Database db,
      ) async {
    print(
      'Migrating colors table...',
    );

    await db.execute('''
      CREATE TABLE colors_new(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        code TEXT,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      INSERT INTO colors_new
      (
        id,
        shopId,
        name,
        code,
        createdAt
      )
      SELECT
        id,
        NULL,
        name,
        code,
        createdAt
      FROM colors
    ''');

    await db.execute(
      'DROP TABLE colors',
    );

    await db.execute(
      'ALTER TABLE colors_new '
          'RENAME TO colors',
    );

    await db.execute('''
      CREATE UNIQUE INDEX
      IF NOT EXISTS idx_colors_shop_name
      ON colors(shopId, name)
    ''');

    print(
      'Colors migration complete',
    );
  }

  // =========================================================
  // REBUILD SIZES
  // =========================================================

  Future<void> _rebuildSizesTable(
      Database db,
      ) async {
    print(
      'Migrating sizes table...',
    );

    await db.execute('''
      CREATE TABLE sizes_new(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        createdAt TEXT NOT NULL
      )
    ''');

    await db.execute('''
      INSERT INTO sizes_new
      (
        id,
        shopId,
        name,
        createdAt
      )
      SELECT
        id,
        NULL,
        name,
        createdAt
      FROM sizes
    ''');

    await db.execute(
      'DROP TABLE sizes',
    );

    await db.execute(
      'ALTER TABLE sizes_new '
          'RENAME TO sizes',
    );

    await db.execute('''
      CREATE UNIQUE INDEX
      IF NOT EXISTS idx_sizes_shop_name
      ON sizes(shopId, name)
    ''');

    print(
      'Sizes migration complete',
    );
  }

  // =========================================================
  // REBUILD STAFF
  // =========================================================

  Future<void> _rebuildStaffTable(
      Database db,
      ) async {
    print(
      'Migrating staff table...',
    );

    await db.execute('''
      CREATE TABLE staff_new(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        username TEXT NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'Staff',
        isActive INTEGER NOT NULL DEFAULT 1,
        createdAt TEXT NOT NULL,
        phoneNumber TEXT,
        firebaseUid TEXT
      )
    ''');

    await db.execute('''
      INSERT INTO staff_new
      (
        id,
        shopId,
        name,
        username,
        password,
        role,
        isActive,
        createdAt,
        phoneNumber,
        firebaseUid
      )
      SELECT
        id,
        NULL,
        name,
        username,
        password,
        role,
        isActive,
        createdAt,
        phoneNumber,
        firebaseUid
      FROM staff
    ''');

    await db.execute(
      'DROP TABLE staff',
    );

    await db.execute(
      'ALTER TABLE staff_new '
          'RENAME TO staff',
    );

    await db.execute('''
      CREATE UNIQUE INDEX
      IF NOT EXISTS idx_staff_shop_username
      ON staff(shopId, username)
    ''');

    print(
      'Staff migration complete',
    );
  }

  // =========================================================
  // CREATE CATEGORIES TABLE
  // =========================================================

  Future<void> _createCategoriesTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS categories(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        image TEXT,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_categories_shop_name
      ON categories(shopId, name)
    ''');
  }

  // =========================================================
  // CREATE BRANDS TABLE
  // =========================================================

  Future<void> _createBrandsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS brands(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_brands_shop_name
      ON brands(shopId, name)
    ''');
  }

  // =========================================================
  // CREATE COLORS TABLE
  // =========================================================

  Future<void> _createColorsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS colors(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        code TEXT,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_colors_shop_name
      ON colors(shopId, name)
    ''');
  }

  // =========================================================
  // CREATE SIZES TABLE
  // =========================================================

  Future<void> _createSizesTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sizes(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_sizes_shop_name
      ON sizes(shopId, name)
    ''');
  }

  // =========================================================
  // CREATE SUPPLIERS TABLE
  // =========================================================

  Future<void> _createSuppliersTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS suppliers(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        address TEXT,
        gstNumber TEXT,
        openingBalance REAL NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');
  }

  // =========================================================
  // CREATE CUSTOMERS TABLE
  // =========================================================

  Future<void> _createCustomersTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS customers(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        phone TEXT,
        email TEXT,
        address TEXT,
        openingBalance REAL NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL,
        cloudId TEXT
      )
    ''');
  }

  // =========================================================
  // CREATE STAFF TABLE
  // =========================================================

  Future<void> _createStaffTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS staff(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        name TEXT NOT NULL,
        username TEXT NOT NULL,
        password TEXT NOT NULL,
        role TEXT NOT NULL DEFAULT 'Staff',
        isActive INTEGER NOT NULL DEFAULT 1,
        createdAt TEXT NOT NULL,
        phoneNumber TEXT,
        firebaseUid TEXT
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_staff_shop_username
      ON staff(shopId, username)
    ''');
  }

  // =========================================================
  // CREATE PRODUCTS TABLE
  // =========================================================

  Future<void> _createProductsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS products(
        id INTEGER PRIMARY KEY AUTOINCREMENT,

        shopId TEXT,

        name TEXT NOT NULL,

        categoryId INTEGER,

        brandId INTEGER,

        department TEXT,

        hsn TEXT,

        gst REAL NOT NULL DEFAULT 0,

        description TEXT,

        purchasePrice REAL NOT NULL DEFAULT 0,

        sellingPrice REAL NOT NULL DEFAULT 0,

        stock INTEGER NOT NULL DEFAULT 0,

        barcode TEXT,

        createdAt TEXT NOT NULL,

        updatedAt TEXT,

        cloudId TEXT,

        FOREIGN KEY(categoryId)
          REFERENCES categories(id)
          ON DELETE SET NULL,

        FOREIGN KEY(brandId)
          REFERENCES brands(id)
          ON DELETE SET NULL
      )
    ''');
  }

  // =========================================================
  // CREATE PRODUCT VARIANTS TABLE
  // =========================================================

  Future<void> _createProductVariantsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS product_variants(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        productId INTEGER NOT NULL,
        color TEXT,
        size TEXT,
        sku TEXT,
        barcode TEXT,
        purchasePrice REAL NOT NULL DEFAULT 0,
        sellingPrice REAL NOT NULL DEFAULT 0,
        stock INTEGER NOT NULL DEFAULT 0,
        image TEXT,
        isActive INTEGER NOT NULL DEFAULT 1,
        createdAt TEXT NOT NULL,
        cloudId TEXT,
        FOREIGN KEY(productId)
          REFERENCES products(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_variants_sku
      ON product_variants(sku)
      WHERE sku IS NOT NULL
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_variants_barcode
      ON product_variants(barcode)
      WHERE barcode IS NOT NULL
    ''');
  }

  // =========================================================
  // CREATE SALES TABLE
  // =========================================================

  Future<void> _createSalesTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sales(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        billNumber TEXT NOT NULL,
        customerId INTEGER,
        staffId INTEGER,
        subtotal REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        gst REAL NOT NULL DEFAULT 0,
        grandTotal REAL NOT NULL DEFAULT 0,
        paymentMethod TEXT NOT NULL,
        paymentStatus TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        cloudId TEXT,

        FOREIGN KEY(customerId)
          REFERENCES customers(id)
          ON DELETE SET NULL,

        FOREIGN KEY(staffId)
          REFERENCES staff(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sales_shop
      ON sales(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sales_shop_created
      ON sales(shopId, createdAt)
    ''');
  }

  // =========================================================
  // CREATE SALE ITEMS TABLE
  // =========================================================

  Future<void> _createSaleItemsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sale_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        saleId INTEGER NOT NULL,
        variantId INTEGER NOT NULL,
        productName TEXT NOT NULL,
        color TEXT,
        size TEXT,
        sku TEXT,
        barcode TEXT,
        quantity INTEGER NOT NULL DEFAULT 1,
        purchasePrice REAL NOT NULL DEFAULT 0,
        sellingPrice REAL NOT NULL DEFAULT 0,
        gst REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,

        FOREIGN KEY(saleId)
          REFERENCES sales(id)
          ON DELETE CASCADE,

        FOREIGN KEY(variantId)
          REFERENCES product_variants(id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sale_items_shop
      ON sale_items(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sale_items_sale
      ON sale_items(saleId)
    ''');
  }

  // =========================================================
  // CREATE SALES RETURNS TABLE
  // =========================================================

  Future<void> _createSalesReturnsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sales_returns(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        returnNumber TEXT NOT NULL,
        saleId INTEGER NOT NULL,
        customerId INTEGER,
        staffId INTEGER,
        totalAmount REAL NOT NULL DEFAULT 0,
        refundMethod TEXT NOT NULL,
        reason TEXT,
        createdAt TEXT NOT NULL,
        cloudId TEXT,

        FOREIGN KEY(saleId)
          REFERENCES sales(id)
          ON DELETE CASCADE,

        FOREIGN KEY(customerId)
          REFERENCES customers(id)
          ON DELETE SET NULL,

        FOREIGN KEY(staffId)
          REFERENCES staff(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sales_returns_shop
      ON sales_returns(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sales_returns_sale
      ON sales_returns(saleId)
    ''');
  }

  // =========================================================
  // CREATE SALES RETURN ITEMS TABLE
  // =========================================================

  Future<void> _createSalesReturnItemsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sales_return_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        returnId INTEGER NOT NULL,
        saleItemId INTEGER NOT NULL,
        variantId INTEGER NOT NULL,
        productName TEXT NOT NULL,
        color TEXT,
        size TEXT,
        sku TEXT,
        barcode TEXT,
        quantity INTEGER NOT NULL DEFAULT 1,
        sellingPrice REAL NOT NULL DEFAULT 0,
        gst REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,

        FOREIGN KEY(returnId)
          REFERENCES sales_returns(id)
          ON DELETE CASCADE,

        FOREIGN KEY(saleItemId)
          REFERENCES sale_items(id)
          ON DELETE RESTRICT,

        FOREIGN KEY(variantId)
          REFERENCES product_variants(id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sales_return_items_shop
      ON sales_return_items(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_sales_return_items_return
      ON sales_return_items(returnId)
    ''');
  }

  // =========================================================
  // CREATE PURCHASES TABLE
  // =========================================================

  Future<void> _createPurchasesTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchases(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        purchaseNumber TEXT NOT NULL,
        supplierId INTEGER,
        subtotal REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        gst REAL NOT NULL DEFAULT 0,
        grandTotal REAL NOT NULL DEFAULT 0,
        paymentMethod TEXT NOT NULL,
        paymentStatus TEXT NOT NULL,
        createdAt TEXT NOT NULL,
        cloudId TEXT,

        FOREIGN KEY(supplierId)
          REFERENCES suppliers(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchases_shop
      ON purchases(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchases_shop_created
      ON purchases(shopId, createdAt)
    ''');
  }

  // =========================================================
  // CREATE PURCHASE ITEMS TABLE
  // =========================================================

  Future<void> _createPurchaseItemsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        purchaseId INTEGER NOT NULL,
        variantId INTEGER NOT NULL,
        productName TEXT NOT NULL,
        color TEXT,
        size TEXT,
        sku TEXT,
        barcode TEXT,
        quantity INTEGER NOT NULL DEFAULT 1,
        purchasePrice REAL NOT NULL DEFAULT 0,
        sellingPrice REAL NOT NULL DEFAULT 0,
        gst REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,

        FOREIGN KEY(purchaseId)
          REFERENCES purchases(id)
          ON DELETE CASCADE,

        FOREIGN KEY(variantId)
          REFERENCES product_variants(id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchase_items_shop
      ON purchase_items(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchase_items_purchase
      ON purchase_items(purchaseId)
    ''');
  }

  // =========================================================
  // CREATE PURCHASE RETURNS TABLE
  // =========================================================

  Future<void> _createPurchaseReturnsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_returns(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        returnNumber TEXT NOT NULL,
        purchaseId INTEGER NOT NULL,
        supplierId INTEGER,
        totalAmount REAL NOT NULL DEFAULT 0,
        refundMethod TEXT NOT NULL,
        reason TEXT,
        createdAt TEXT NOT NULL,
        cloudId TEXT,

        FOREIGN KEY(purchaseId)
          REFERENCES purchases(id)
          ON DELETE CASCADE,

        FOREIGN KEY(supplierId)
          REFERENCES suppliers(id)
          ON DELETE SET NULL
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchase_returns_shop
      ON purchase_returns(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchase_returns_purchase
      ON purchase_returns(purchaseId)
    ''');
  }

  // =========================================================
  // CREATE PURCHASE RETURN ITEMS TABLE
  // =========================================================

  Future<void> _createPurchaseReturnItemsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS purchase_return_items(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT,
        returnId INTEGER NOT NULL,
        purchaseItemId INTEGER NOT NULL,
        variantId INTEGER NOT NULL,
        productName TEXT NOT NULL,
        color TEXT,
        size TEXT,
        sku TEXT,
        barcode TEXT,
        quantity INTEGER NOT NULL DEFAULT 1,
        purchasePrice REAL NOT NULL DEFAULT 0,
        sellingPrice REAL NOT NULL DEFAULT 0,
        gst REAL NOT NULL DEFAULT 0,
        discount REAL NOT NULL DEFAULT 0,
        total REAL NOT NULL DEFAULT 0,

        FOREIGN KEY(returnId)
          REFERENCES purchase_returns(id)
          ON DELETE CASCADE,

        FOREIGN KEY(purchaseItemId)
          REFERENCES purchase_items(id)
          ON DELETE RESTRICT,

        FOREIGN KEY(variantId)
          REFERENCES product_variants(id)
          ON DELETE RESTRICT
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchase_return_items_shop
      ON purchase_return_items(shopId)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_purchase_return_items_return
      ON purchase_return_items(returnId)
    ''');
  }

  // =========================================================
  // CREATE STAFF PERMISSIONS TABLE
  // =========================================================

  Future<void> _createStaffPermissionsTable(
      Database db,
      ) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS staff_permissions(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        shopId TEXT NOT NULL,
        staffId INTEGER NOT NULL,
        permission TEXT NOT NULL,
        allowed INTEGER NOT NULL DEFAULT 0,

        FOREIGN KEY(staffId)
          REFERENCES staff(id)
          ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE UNIQUE INDEX IF NOT EXISTS
      idx_staff_permissions_unique
      ON staff_permissions(
        shopId,
        staffId,
        permission
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS
      idx_staff_permissions_shop_staff
      ON staff_permissions(
        shopId,
        staffId
      )
    ''');
  }
}
