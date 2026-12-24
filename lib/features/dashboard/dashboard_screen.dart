import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../auth/admin_guard.dart';

import '../../providers/staff_provider.dart';
import '../../models/staff_permission.dart';

import '../reports/report_screen.dart';
import '../purchase/purchase_screen.dart';
import '../purchase/purchase_return_screen.dart';
import '../master/product/product_screen.dart';
import '../master/master_screen.dart';
import '../billing/billing_screen.dart';
import '../sales/sales_history_screen.dart';
import '../staff/staff_screen.dart';
import '../settings/settings_screen.dart';

import '../../screens/printer_screen.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  // =========================================================
  // MENU CARD
  // =========================================================

  Widget menuCard(
      BuildContext context,
      String title,
      IconData icon,
      Color color,
      VoidCallback onTap,
      ) {
    return Card(
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: SizedBox(
          height: 140,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              CircleAvatar(
                radius: 30,
                backgroundColor: color.withValues(
                  alpha: 0.15,
                ),
                child: Icon(
                  icon,
                  color: color,
                  size: 32,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =========================================================
  // LOGOUT
  // =========================================================

  void _logout(BuildContext context) {
    context.read<StaffProvider>().logout();
  }

  // =========================================================
  // PERMISSION CHECK
  // =========================================================
  //
  // OWNER / ADMIN:
  // Full dashboard access.
  //
  // STAFF:
  // Uses the individual permission system.
  // =========================================================

  bool _can(
      StaffProvider provider,
      String permission,
      ) {
    if (provider.isAdmin) {
      return true;
    }

    return provider.hasPermission(permission);
  }

  // =========================================================
  // OPEN PAGE IF ALLOWED
  // =========================================================

  void _openIfAllowed(
      BuildContext context,
      StaffProvider provider,
      String permission,
      Widget page,
      ) {
    if (!_can(provider, permission)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'You do not have permission to access this section.',
          ),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => page,
      ),
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (
          context,
          staffProvider,
          child,
          ) {
        final staff = staffProvider.loggedInStaff;
        final isAdmin = staffProvider.isAdmin;

        return Scaffold(
          // =====================================================
          // APP BAR
          // =====================================================

          appBar: AppBar(
            title: const Text(
              'Lucknowi Fashion POS',
            ),
            centerTitle: true,
            actions: [

              // =================================================
              // STAFF PROFILE
              // =================================================

              PopupMenuButton<String>(
                tooltip: 'Account',
                icon: const Icon(
                  Icons.account_circle,
                ),
                onSelected: (value) {
                  if (value == 'logout') {
                    _showLogoutDialog(context);
                  }
                },
                itemBuilder: (context) {
                  return [
                    PopupMenuItem<String>(
                      enabled: false,
                      value: 'profile',
                      child: SizedBox(
                        width: 210,
                        child: Column(
                          crossAxisAlignment:
                          CrossAxisAlignment.start,
                          children: [
                            Text(
                              staff?.name ?? 'Staff',
                              style: const TextStyle(
                                fontWeight:
                                FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              staff?.username ?? '',
                              style: TextStyle(
                                color:
                                Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              staff?.role ?? 'Staff',
                              style: TextStyle(
                                color: isAdmin
                                    ? Colors.deepPurple
                                    : Colors.blue,
                                fontWeight:
                                FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const PopupMenuDivider(),
                    const PopupMenuItem<String>(
                      value: 'logout',
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.logout,
                          color: Colors.red,
                        ),
                        title: Text(
                          'Logout',
                          style: TextStyle(
                            color: Colors.red,
                            fontWeight:
                            FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ];
                },
              ),
            ],
          ),

          // =====================================================
          // BODY
          // =====================================================

          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                // =================================================
                // WELCOME CARD
                // =================================================

                Card(
                  elevation: 2,
                  shape: RoundedRectangleBorder(
                    borderRadius:
                    BorderRadius.circular(18),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 28,
                          backgroundColor: isAdmin
                              ? Colors.deepPurple
                              .withValues(
                            alpha: 0.12,
                          )
                              : Colors.blue.withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(
                            isAdmin
                                ? Icons.admin_panel_settings
                                : Icons.person,
                            color: isAdmin
                                ? Colors.deepPurple
                                : Colors.blue,
                            size: 30,
                          ),
                        ),

                        const SizedBox(width: 14),

                        Expanded(
                          child: Column(
                            crossAxisAlignment:
                            CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Welcome, '
                                    '${staff?.name ?? 'Staff'}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${staff?.role ?? 'Staff'}'
                                    ' • '
                                    '@${staff?.username ?? ''}',
                                style: TextStyle(
                                  color:
                                  Colors.grey.shade600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                // =================================================
                // MENU
                // =================================================

                Expanded(
                  child: GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 1.25,
                    children: [
                      // =============================================
                      // BILLING
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.billing,
                      ))
                        menuCard(
                          context,
                          'Billing',
                          Icons.point_of_sale,
                          Colors.green,
                              () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                const BillingScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // SALES HISTORY
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.salesHistory,
                      ))
                        menuCard(
                          context,
                          'Sales History',
                          Icons.receipt_long,
                          Colors.indigo,
                              () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                const SalesHistoryScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // PRODUCTS
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.products,
                      ))
                        menuCard(
                          context,
                          'Products',
                          Icons.inventory_2,
                          Colors.orange,
                              () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                const ProductScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // MASTER DATA
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.masterData,
                      ))
                        menuCard(
                          context,
                          'Master Data',
                          Icons.dashboard_customize,
                          Colors.blue,
                              () {
                            _openIfAllowed(
                              context,
                              staffProvider,
                              StaffPermissionType.masterData,
                              const AdminGuard(
                                child: MasterScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // PURCHASE
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.purchase,
                      ))
                        menuCard(
                          context,
                          'Purchase',
                          Icons.shopping_cart,
                          Colors.purple,
                              () {
                            _openIfAllowed(
                              context,
                              staffProvider,
                              StaffPermissionType.purchase,
                              const AdminGuard(
                                child: PurchaseScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // PURCHASE RETURN
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.purchaseReturn,
                      ))
                        menuCard(
                          context,
                          'Purchase Return',
                          Icons.assignment_return,
                          Colors.deepOrange,
                              () {
                            _openIfAllowed(
                              context,
                              staffProvider,
                              StaffPermissionType.purchaseReturn,
                              const AdminGuard(
                                child:
                                PurchaseReturnScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // REPORTS
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.reports,
                      ))
                        menuCard(
                          context,
                          'Reports',
                          Icons.bar_chart,
                          Colors.red,
                              () {
                            _openIfAllowed(
                              context,
                              staffProvider,
                              StaffPermissionType.reports,
                              const AdminGuard(
                                child: ReportScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // PRINTER
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.printer,
                      ))
                        menuCard(
                          context,
                          'Printer',
                          Icons.print,
                          Colors.teal,
                              () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                const PrinterScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // STAFF MANAGEMENT
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.staffManagement,
                      ))
                        menuCard(
                          context,
                          'Staff',
                          Icons.people,
                          Colors.deepPurple,
                              () {
                            _openIfAllowed(
                              context,
                              staffProvider,
                              StaffPermissionType
                                  .staffManagement,
                              const AdminGuard(
                                child: StaffScreen(),
                              ),
                            );
                          },
                        ),

                      // =============================================
                      // SETTINGS
                      // =============================================

                      if (_can(
                        staffProvider,
                        StaffPermissionType.settings,
                      ))
                        menuCard(
                          context,
                          'Settings',
                          Icons.settings,
                          Colors.blueGrey,
                              () {
                            _openIfAllowed(
                              context,
                              staffProvider,
                              StaffPermissionType.settings,
                              const AdminGuard(
                                child: SettingsScreen(),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // =========================================================
  // LOGOUT CONFIRMATION
  // =========================================================

  void _showLogoutDialog(BuildContext context) {
    showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Logout',
          ),
          content: const Text(
            'Are you sure you want to logout?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  false,
                );
              },
              child: const Text(
                'Cancel',
              ),
            ),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.pop(
                  dialogContext,
                  true,
                );

                _logout(context);
              },
              icon: const Icon(
                Icons.logout,
              ),
              label: const Text(
                'Logout',
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        );
      },
    );
  }
}