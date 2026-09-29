import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'features/auth/login_screen.dart';
import 'features/auth/welcome_screen.dart';
import 'features/dashboard/dashboard_screen.dart';
import 'providers/staff_provider.dart';
import 'theme/app_theme.dart';
import 'screens/msg91_otp_test_screen.dart';

class LucknowiFashionApp extends StatelessWidget {
  const LucknowiFashionApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,

      title: 'Lucknowi Fashion POS',

      theme: AppTheme.lightTheme,

      routes: {
        '/msg91-test': (context) =>
        const Msg91OtpTestScreen(),
      },

      home: const _AppStartScreen(),
    );
  }
}

// =============================================================
// APP START SCREEN
// =============================================================

class _AppStartScreen extends StatefulWidget {
  const _AppStartScreen();

  @override
  State<_AppStartScreen> createState() =>
      _AppStartScreenState();
}

class _AppStartScreenState
    extends State<_AppStartScreen> {

  bool _checkingSession = true;

  @override
  void initState() {
    super.initState();

    _restoreSession();
  }

  // ===========================================================
  // RESTORE SAVED LOGIN SESSION
  // ===========================================================

  Future<void> _restoreSession() async {
    try {
      final staffProvider =
      context.read<StaffProvider>();

      await staffProvider.restoreSession();
    } catch (e) {
      debugPrint(
        'App startup session restore failed: $e',
      );
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _checkingSession = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<StaffProvider>(
      builder: (
          context,
          staffProvider,
          child,
          ) {

        // =====================================================
        // CHECKING SAVED SESSION
        // =====================================================

        if (_checkingSession) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),

                  SizedBox(height: 18),

                  Text(
                    'Checking saved login...',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // =====================================================
        // SESSION FOUND
        // =====================================================

        if (staffProvider.isLoggedIn) {
          return const DashboardScreen();
        }

        // =====================================================
        // NO SESSION
        // =====================================================

        return const WelcomeScreen();
      },
    );
  }
}