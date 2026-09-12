import 'package:flutter/material.dart';

import '../../screens/printer_screen.dart';
import '../../services/database_backup_service.dart';

import 'shop_settings_screen.dart';
import 'bill_settings_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() =>
      _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final DatabaseBackupService _backupService =
      DatabaseBackupService.instance;

  bool _processing = false;

  // =========================================================
  // BACKUP DATABASE
  // =========================================================

  Future<void> _backupDatabase() async {
    if (_processing) return;

    setState(() {
      _processing = true;
    });

    try {
      final path =
      await _backupService.backupDatabase();

      if (!mounted) return;

      await showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Row(
            children: [
              Icon(
                Icons.check_circle,
                color: Colors.green,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Backup Successful',
                ),
              ),
            ],
          ),
          content: Text(
            'Database ka backup successfully create ho gaya.\n\n'
                'Location:\n$path',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('OK'),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      _showError(
        'Backup failed:\n$e',
      );
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  // =========================================================
  // RESTORE DATABASE
  // =========================================================

  Future<void> _restoreDatabase() async {
    if (_processing) return;

    String? backupPath;

    // -------------------------------------------------------
    // SELECT BACKUP FILE
    // -------------------------------------------------------

    try {
      backupPath =
      await _backupService.pickBackupFile();
    } catch (e) {
      if (!mounted) return;

      _showError(
        'Backup file select nahi ho payi:\n$e',
      );

      return;
    }

    if (backupPath == null) {
      return;
    }

    if (!mounted) return;

    // -------------------------------------------------------
    // CONFIRM RESTORE
    // -------------------------------------------------------

    final confirmed =
    await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: Colors.orange,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Restore Database?',
              ),
            ),
          ],
        ),
        content: const Text(
          'Restore karne par current database ko '
              'selected backup se replace kiya jayega.\n\n'
              'Restore se pehle current database ka '
              'automatic safety backup banega.\n\n'
              'Kya aap continue karna chahte hain?',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(
                context,
                false,
              );
            },
            child: const Text(
              'Cancel',
            ),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(
                context,
                true,
              );
            },
            child: const Text(
              'Restore',
            ),
          ),
        ],
      ),
    );

    if (confirmed != true) {
      return;
    }

    // -------------------------------------------------------
    // RESTORE
    // -------------------------------------------------------

    setState(() {
      _processing = true;
    });

    try {
      await _backupService.restoreDatabase(
        backupPath,
      );

      if (!mounted) return;

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Row(
            children: [
              Icon(
                Icons.check_circle,
                color: Colors.green,
              ),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Restore Successful',
                ),
              ),
            ],
          ),
          content: const Text(
            'Database successfully restore ho gaya.\n\n'
                'App ko completely close karke dobara '
                'open karein taaki Products, Stock, Sales, '
                'Purchases aur Reports fresh database se load ho.',
          ),
          actions: [
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text(
                'OK',
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;

      _showError(
        'Restore failed:\n$e',
      );
    } finally {
      if (mounted) {
        setState(() {
          _processing = false;
        });
      }
    }
  }

  // =========================================================
  // ERROR DIALOG
  // =========================================================

  void _showError(String message) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Row(
          children: [
            Icon(
              Icons.error,
              color: Colors.red,
            ),
            SizedBox(width: 10),
            Text(
              'Error',
            ),
          ],
        ),
        content: Text(
          message,
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
            },
            child: const Text(
              'OK',
            ),
          ),
        ],
      ),
    );
  }

  // =========================================================
  // COMING SOON
  // =========================================================

  void _showComingSoon(
      String title,
      ) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            '$title - jaldi add karenge.',
          ),
        ),
      );
  }

  // =========================================================
  // SHOP SETTINGS
  // =========================================================

  Widget _shopSettingsCard() {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 6,
        ),
        leading: const CircleAvatar(
          child: Icon(
            Icons.store,
          ),
        ),
        title: const Text(
          'Shop Settings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: const Text(
          'Shop name, mobile number and address',
        ),
        trailing: const Icon(
          Icons.chevron_right,
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
              const ShopSettingsScreen(),
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // PRINTER SETTINGS
  // =========================================================

  Widget _printerSettingsCard() {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 6,
        ),
        leading: const CircleAvatar(
          child: Icon(
            Icons.print,
          ),
        ),
        title: const Text(
          'Printer Settings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: const Text(
          'Bluetooth thermal printer',
        ),
        trailing: const Icon(
          Icons.chevron_right,
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
              const PrinterScreen(),
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // BILL SETTINGS
  // =========================================================

  Widget _billSettingsCard() {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 6,
        ),
        leading: const CircleAvatar(
          child: Icon(
            Icons.receipt_long,
          ),
        ),
        title: const Text(
          'Bill Settings',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: const Text(
          'Receipt and billing options',
        ),
        trailing: const Icon(
          Icons.chevron_right,
        ),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => const BillSettingsScreen(),
            ),
          );
        },
      ),
    );
  }

  // =========================================================
  // DATABASE SETTINGS
  // =========================================================

  Widget _databaseCard() {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            // -------------------------------------------------
            // HEADER
            // -------------------------------------------------

            const Row(
              children: [
                CircleAvatar(
                  child: Icon(
                    Icons.storage,
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Database',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              'Shop ke Products, Stock, Sales, '
                  'Purchases, Returns aur Reports ka '
                  'database manage karein.',
              style: TextStyle(
                color: Colors.grey.shade600,
              ),
            ),

            const SizedBox(height: 18),

            // -------------------------------------------------
            // BACKUP
            // -------------------------------------------------

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _processing
                    ? null
                    : _backupDatabase,
                icon: const Icon(
                  Icons.backup,
                ),
                label: const Padding(
                  padding:
                  EdgeInsets.symmetric(
                    vertical: 11,
                  ),
                  child: Text(
                    'Backup Database',
                    style: TextStyle(
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 10),

            // -------------------------------------------------
            // RESTORE
            // -------------------------------------------------

            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _processing
                    ? null
                    : _restoreDatabase,
                icon: const Icon(
                  Icons.restore,
                ),
                label: const Padding(
                  padding:
                  EdgeInsets.symmetric(
                    vertical: 11,
                  ),
                  child: Text(
                    'Restore Database',
                    style: TextStyle(
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),

            // -------------------------------------------------
            // PROGRESS
            // -------------------------------------------------

            if (_processing) ...[
              const SizedBox(height: 16),
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
              const Center(
                child: Text(
                  'Please wait...',
                  style: TextStyle(
                    color: Colors.grey,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 14),

            // -------------------------------------------------
            // SAFETY INFO
            // -------------------------------------------------

            Container(
              width: double.infinity,
              padding:
              const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color:
                Colors.orange.withValues(
                  alpha: 0.10,
                ),
                borderRadius:
                BorderRadius.circular(8),
              ),
              child: const Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Restore se pehle current '
                          'database ka automatic safety '
                          'backup banaya jayega.',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // ABOUT
  // =========================================================

  Widget _aboutCard() {
    return Card(
      elevation: 2,
      margin: const EdgeInsets.symmetric(
        horizontal: 16,
        vertical: 6,
      ),
      child: ListTile(
        contentPadding:
        const EdgeInsets.symmetric(
          horizontal: 18,
          vertical: 6,
        ),
        leading: const CircleAvatar(
          child: Icon(
            Icons.info_outline,
          ),
        ),
        title: const Text(
          'About',
          style: TextStyle(
            fontWeight: FontWeight.bold,
          ),
        ),
        subtitle: const Text(
          'Lucknowi Fashion POS',
        ),
        trailing: const Icon(
          Icons.chevron_right,
        ),
        onTap: () {
          showAboutDialog(
            context: context,
            applicationName:
            'Lucknowi Fashion POS',
            applicationVersion:
            '1.0.0',
            applicationIcon:
            const Icon(
              Icons.store,
              size: 40,
            ),
            children: const [
              Text(
                'Professional billing and '
                    'inventory management system '
                    'for Lucknowi Fashion.',
              ),
            ],
          );
        },
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Settings',
        ),
        centerTitle: true,
      ),

      body: ListView(
        padding:
        const EdgeInsets.symmetric(
          vertical: 12,
        ),
        children: [
          // SHOP
          _shopSettingsCard(),

          // PRINTER
          _printerSettingsCard(),

          // BILL
          _billSettingsCard(),

          // DATABASE
          _databaseCard(),

          // ABOUT
          _aboutCard(),

          const SizedBox(
            height: 20,
          ),
        ],
      ),
    );
  }
}