import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

import '../../providers/staff_provider.dart';
import 'otp_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();

  final TextEditingController _usernameController =
  TextEditingController();

  final TextEditingController _passwordController =
  TextEditingController();

  final TextEditingController _phoneController =
  TextEditingController();

  bool _obscurePassword = true;
  bool _loading = false;
  bool _otpLoading = false;

  // =========================================================
  // MSG91 CONFIG
  // =========================================================

  static const String _widgetId =
      '36697a726132313137333439';

  static const String _widgetAuthToken =
      '575534TlqJ6AfhH6ab80a03P1';

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();

    super.dispose();
  }

  // =========================================================
  // NORMAL USERNAME / PASSWORD LOGIN
  // =========================================================

  Future<void> _login() async {
    if (_loading || _otpLoading) {
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
    });

    try {
      final success = await context.read<StaffProvider>().login(
        _usernameController.text.trim(),
        _passwordController.text.trim(),
      );

      if (!mounted) {
        return;
      }

      if (!success) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Invalid username or password, or account is inactive.',
              ),
              backgroundColor: Colors.red,
            ),
          );

        return;
      }

      // =====================================================
      // LOGIN SUCCESS
      // =====================================================
      //
      // StaffProvider has already:
      //   _loggedInStaff = localStaff;
      //   notifyListeners();
      //
      // WelcomeScreen listens to StaffProvider and will
      // automatically change itself to DashboardScreen.
      //
      // We only remove LoginScreen from the navigation stack.
      // =====================================================

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'Login failed: $e',
            ),
            backgroundColor: Colors.red,
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // =========================================================
  // FORMAT INDIAN PHONE NUMBER
  // =========================================================

  String _formatPhoneNumber(String value) {
    String phone = value.trim();

    phone = phone.replaceAll(' ', '');
    phone = phone.replaceAll('-', '');

    if (phone.startsWith('+91')) {
      return phone;
    }

    if (phone.startsWith('91') && phone.length == 12) {
      return '+$phone';
    }

    if (phone.length == 10) {
      return '+91$phone';
    }

    return phone;
  }

  // =========================================================
  // SEND MSG91 OTP
  // =========================================================

  Future<void> _sendOtp() async {
    if (_otpLoading || _loading) {
      return;
    }

    final phone = _formatPhoneNumber(
      _phoneController.text,
    );

    // =======================================================
    // VALIDATE PHONE
    // =======================================================

    if (!RegExp(
      r'^\+91[6-9]\d{9}$',
    ).hasMatch(phone)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Please enter a valid 10-digit Indian mobile number.',
            ),
            backgroundColor: Colors.red,
          ),
        );

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _otpLoading = true;
    });

    try {
      // =====================================================
      // INITIALIZE MSG91
      // =====================================================

      OTPWidget.initializeWidget(
        _widgetId,
        _widgetAuthToken,
      );

      // =====================================================
      // REMOVE +91
      // =====================================================

      final cleanPhone = phone.replaceFirst(
        '+91',
        '',
      );

      // =====================================================
      // SEND OTP
      // =====================================================

      final response = await OTPWidget.sendOTP({
        'identifier': '91$cleanPhone',
      });

      debugPrint(
        'MSG91 sendOTP response received.',
      );

      final Map<String, dynamic> data =
          response ?? <String, dynamic>{};

      if (data.isEmpty) {
        throw Exception(
          'MSG91 returned an empty response.',
        );
      }

      // =====================================================
      // CHECK SUCCESS
      // =====================================================

      final type = data['type']
          ?.toString()
          .toLowerCase();

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'OTP could not be sent.',
        );
      }

      // =====================================================
      // GET REQUEST ID
      // =====================================================

      final reqId = data['message']
          ?.toString()
          .trim();

      if (reqId == null || reqId.isEmpty) {
        throw Exception(
          'MSG91 request ID was not returned.',
        );
      }

      debugPrint(
        'MSG91 OTP request created.',
      );

      // =====================================================
      // OPEN OTP SCREEN
      // =====================================================

      if (!mounted) {
        return;
      }

      setState(() {
        _otpLoading = false;
      });

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => OtpScreen(
            phoneNumber: phone,
            reqId: reqId,
          ),
        ),
      );
    } catch (e) {
      debugPrint(
        'MSG91 send OTP error: $e',
      );

      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              'OTP send failed: $e',
            ),
            backgroundColor: Colors.red,
            duration: const Duration(
              seconds: 5,
            ),
          ),
        );
    } finally {
      if (mounted) {
        setState(() {
          _otpLoading = false;
        });
      }
    }
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () {
            Navigator.of(context).pop();
          },
        ),
        title: const Text('Login'),
        centerTitle: true,
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 430,
              ),
              child: Card(
                elevation: 6,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // =================================================
                        // LOGO
                        // =================================================

                        CircleAvatar(
                          radius: 42,
                          backgroundColor:
                          Theme.of(context)
                              .colorScheme
                              .primaryContainer,
                          child: Icon(
                            Icons.storefront,
                            size: 45,
                            color: Theme.of(context)
                                .colorScheme
                                .primary,
                          ),
                        ),

                        const SizedBox(height: 18),

                        const Text(
                          'Lucknowi Fashion',
                          style: TextStyle(
                            fontSize: 27,
                            fontWeight: FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Text(
                          'POS Login',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.grey.shade600,
                          ),
                        ),

                        const SizedBox(height: 30),

                        // =================================================
                        // USERNAME
                        // =================================================

                        TextFormField(
                          controller: _usernameController,
                          enabled: !_loading && !_otpLoading,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [
                            AutofillHints.username,
                          ],
                          decoration: InputDecoration(
                            labelText: 'Username',
                            hintText: 'Enter username',
                            prefixIcon: const Icon(
                              Icons.account_circle,
                            ),
                            border: OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(14),
                            ),
                          ),
                          validator: (value) {
                            if (value == null ||
                                value.trim().isEmpty) {
                              return 'Please enter username';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 16),

                        // =================================================
                        // PASSWORD
                        // =================================================

                        TextFormField(
                          controller: _passwordController,
                          enabled: !_loading && !_otpLoading,
                          obscureText: _obscurePassword,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [
                            AutofillHints.password,
                          ],
                          onFieldSubmitted: (_) {
                            if (!_loading && !_otpLoading) {
                              _login();
                            }
                          },
                          decoration: InputDecoration(
                            labelText: 'Password',
                            hintText: 'Enter password',
                            prefixIcon: const Icon(
                              Icons.lock,
                            ),
                            suffixIcon: IconButton(
                              onPressed:
                              _loading || _otpLoading
                                  ? null
                                  : () {
                                setState(() {
                                  _obscurePassword =
                                  !_obscurePassword;
                                });
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                            border: OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(14),
                            ),
                          ),
                          validator: (value) {
                            if (value == null ||
                                value.trim().isEmpty) {
                              return 'Please enter password';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(height: 24),

                        // =================================================
                        // NORMAL LOGIN
                        // =================================================

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed:
                            _loading || _otpLoading
                                ? null
                                : _login,
                            icon: _loading
                                ? const SizedBox(
                              width: 20,
                              height: 20,
                              child:
                              CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                                : const Icon(
                              Icons.login,
                            ),
                            label: Text(
                              _loading
                                  ? 'Signing in...'
                                  : 'LOGIN',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // =================================================
                        // DIVIDER
                        // =================================================

                        Row(
                          children: [
                            Expanded(
                              child: Divider(
                                color: Colors.grey.shade300,
                              ),
                            ),
                            Padding(
                              padding:
                              const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                              child: Text(
                                'OR',
                                style: TextStyle(
                                  color:
                                  Colors.grey.shade600,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            Expanded(
                              child: Divider(
                                color: Colors.grey.shade300,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 24),

                        // =================================================
                        // MOBILE NUMBER
                        // =================================================

                        TextFormField(
                          controller: _phoneController,
                          enabled: !_loading && !_otpLoading,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.done,
                          decoration: InputDecoration(
                            labelText: 'Mobile Number',
                            hintText:
                            'Enter 10-digit mobile number',
                            prefixIcon: const Icon(
                              Icons.phone_android,
                            ),
                            prefixText: '+91 ',
                            border: OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(14),
                            ),
                          ),
                        ),

                        const SizedBox(height: 16),

                        // =================================================
                        // OTP LOGIN BUTTON
                        // =================================================

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: OutlinedButton.icon(
                            onPressed:
                            _loading || _otpLoading
                                ? null
                                : _sendOtp,
                            icon: _otpLoading
                                ? const SizedBox(
                              width: 20,
                              height: 20,
                              child:
                              CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                                : const Icon(
                              Icons.sms_outlined,
                            ),
                            label: Text(
                              _otpLoading
                                  ? 'SENDING OTP...'
                                  : 'LOGIN WITH OTP',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 12),

                        Text(
                          'OTP verification is secured by MSG91',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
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
      ),
    );
  }
}