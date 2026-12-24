import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'login_screen.dart';
import 'register_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../../providers/staff_provider.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (
          context,
          staffProvider,
          child,
          ) {
        // =====================================================
        // USER LOGGED IN
        // =====================================================

        if (staffProvider.isLoggedIn) {
          return const DashboardScreen();
        }

        // =====================================================
        // WELCOME SCREEN
        // =====================================================

        return Scaffold(
          backgroundColor: const Color(0xFFF8F7FC),
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 460,
                  ),
                  child: Card(
                    elevation: 4,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // =================================================
                          // APP ICON
                          // =================================================

                          Container(
                            width: 90,
                            height: 90,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE9E7F5),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.storefront,
                              size: 48,
                              color: Color(0xFF555A9D),
                            ),
                          ),

                          const SizedBox(height: 24),

                          // =================================================
                          // APP NAME
                          // =================================================

                          const Text(
                            'Lucknowi Fashion POS',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 8),

                          const Text(
                            'Smart billing & inventory management',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 15,
                              color: Colors.grey,
                            ),
                          ),

                          const SizedBox(height: 36),

                          // =================================================
                          // CREATE ACCOUNT
                          // =================================================

                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) {
                                      return const RegisterScreen();
                                    },
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.person_add,
                              ),
                              label: const Text(
                                'Create New Account',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // =================================================
                          // LOGIN
                          // =================================================

                          SizedBox(
                            width: double.infinity,
                            height: 52,
                            child: OutlinedButton.icon(
                              onPressed: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) {
                                      return const LoginScreen();
                                    },
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.login,
                              ),
                              label: const Text(
                                'I Already Have an Account',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),

                          const SizedBox(height: 28),

                          // =================================================
                          // FEATURES
                          // =================================================

                          const Row(
                            mainAxisAlignment:
                            MainAxisAlignment.center,
                            children: [
                              _FeatureItem(
                                icon: Icons.cloud_done,
                                text: 'Cloud Sync',
                              ),
                              SizedBox(width: 18),
                              _FeatureItem(
                                icon: Icons.devices,
                                text: 'Multi Device',
                              ),
                            ],
                          ),

                          const SizedBox(height: 10),

                          const Text(
                            'Your shop data stays connected across devices.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                          ),

                          const SizedBox(height: 18),

                          const Text(
                            'Secure • Cloud Connected • Multi Device',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================
// FEATURE ITEM
// =============================================================

class _FeatureItem extends StatelessWidget {
  final IconData icon;
  final String text;

  const _FeatureItem({
    required this.icon,
    required this.text,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 18,
          color: const Color(0xFF555A9D),
        ),
        const SizedBox(width: 5),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}