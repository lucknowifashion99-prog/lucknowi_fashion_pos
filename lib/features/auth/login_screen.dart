import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/staff_provider.dart';
import '../../services/auth_service.dart';
import 'otp_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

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

  @override
  void dispose() {
    _usernameController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  // =========================================================
  // USERNAME / PASSWORD LOGIN
  // =========================================================

  Future<void> _login() async {
    if (_loading) {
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

// Login screen ko navigation stack se hata do.
// AppStartScreen automatically Dashboard dikhayega.
      Navigator.popUntil(
        context,
            (route) => route.isFirst,
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('Login failed: $e'),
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

    if (phone.startsWith('91') &&
        phone.length == 12) {
      return '+$phone';
    }

    if (phone.length == 10) {
      return '+91$phone';
    }

    return phone;
  }

  // =========================================================
  // SEND OTP
  // =========================================================

  Future<void> _sendOtp() async {
    if (_otpLoading) {
      return;
    }

    final phone =
    _formatPhoneNumber(_phoneController.text);

    if (!RegExp(r'^\+91[6-9]\d{9}$')
        .hasMatch(phone)) {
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

    await AuthService.instance.sendOtp(
      phoneNumber: phone,

      // =====================================================
      // OTP SENT
      // =====================================================

      onCodeSent: (verificationId) {
        if (!mounted) {
          return;
        }

        setState(() {
          _otpLoading = false;
        });

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => OtpScreen(
              verificationId: verificationId,
              phoneNumber: phone,
            ),
          ),
        );
      },

      // =====================================================
      // VERIFICATION ERROR
      // =====================================================

      onError: (message) {
        if (!mounted) {
          return;
        }

        setState(() {
          _otpLoading = false;
        });

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
            ),
          );
      },

      // =====================================================
      // ANDROID AUTO VERIFICATION
      // =====================================================

      onAutoVerified: (credential) async {
        try {
          final userCredential =
          await credentialToUserCredential(
            credential,
          );

          final user = userCredential.user;

          if (user == null) {
            throw Exception(
              'Firebase user could not be created.',
            );
          }

          if (!mounted) {
            return;
          }

          final success = await context
              .read<StaffProvider>()
              .loginWithFirebaseUser(user);

          if (!mounted) {
            return;
          }

          if (!success) {
            await AuthService.instance.signOut();

            setState(() {
              _otpLoading = false;
            });

            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                const SnackBar(
                  content: Text(
                    'Phone verified, but this number is not linked to a staff account.',
                  ),
                  backgroundColor: Colors.orange,
                ),
              );

            return;
          }

          setState(() {
            _otpLoading = false;
          });

          ScaffoldMessenger.of(context)
              .showSnackBar(
            const SnackBar(
              content: Text(
                'Phone verified. Login successful!',
              ),
            ),
          );
        } catch (e) {
          if (!mounted) {
            return;
          }

          setState(() {
            _otpLoading = false;
          });

          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  'Phone verification failed: $e',
                ),
                backgroundColor: Colors.red,
              ),
            );
        }
      },
    );
  }

  // =========================================================
  // CREATE USER CREDENTIAL FROM PHONE CREDENTIAL
  // =========================================================

  Future<UserCredential> credentialToUserCredential(
      dynamic credential,
      ) async {
    return await FirebaseAuth.instance
        .signInWithCredential(credential);
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 420,
              ),
              child: Card(
                elevation: 6,
                shape: RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(24),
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
                              .primary
                              .withValues(
                            alpha: 0.12,
                          ),
                          child: Icon(
                            Icons.store,
                            size: 46,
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
                            fontWeight:
                            FontWeight.bold,
                          ),
                        ),

                        const SizedBox(height: 5),

                        Text(
                          'POS Login',
                          style: TextStyle(
                            fontSize: 16,
                            color:
                            Colors.grey.shade600,
                          ),
                        ),

                        const SizedBox(height: 30),

                        // =================================================
                        // USERNAME
                        // =================================================

                        TextFormField(
                          controller:
                          _usernameController,
                          enabled: !_loading &&
                              !_otpLoading,
                          textInputAction:
                          TextInputAction.next,
                          autofillHints: const [
                            AutofillHints.username,
                          ],
                          decoration:
                          InputDecoration(
                            labelText: 'Username',
                            hintText:
                            'Enter username',
                            prefixIcon:
                            const Icon(
                              Icons.account_circle,
                            ),
                            border:
                            OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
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
                          controller:
                          _passwordController,
                          enabled: !_loading &&
                              !_otpLoading,
                          obscureText:
                          _obscurePassword,
                          textInputAction:
                          TextInputAction.done,
                          autofillHints: const [
                            AutofillHints.password,
                          ],
                          onFieldSubmitted: (_) {
                            _login();
                          },
                          decoration:
                          InputDecoration(
                            labelText: 'Password',
                            hintText:
                            'Enter password',
                            prefixIcon:
                            const Icon(
                              Icons.lock,
                            ),
                            suffixIcon:
                            IconButton(
                              onPressed:
                              _loading ||
                                  _otpLoading
                                  ? null
                                  : () {
                                setState(() {
                                  _obscurePassword =
                                  !_obscurePassword;
                                });
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons
                                    .visibility_off
                                    : Icons.visibility,
                              ),
                            ),
                            border:
                            OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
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
                          child:
                          ElevatedButton.icon(
                            onPressed:
                            _loading ||
                                _otpLoading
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
                              style:
                              const TextStyle(
                                fontSize: 16,
                                fontWeight:
                                FontWeight.bold,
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
                              child:
                              Divider(
                                color: Colors
                                    .grey
                                    .shade300,
                              ),
                            ),
                            Padding(
                              padding:
                              const EdgeInsets
                                  .symmetric(
                                horizontal: 12,
                              ),
                              child: Text(
                                'OR',
                                style: TextStyle(
                                  color: Colors
                                      .grey
                                      .shade600,
                                  fontWeight:
                                  FontWeight.bold,
                                ),
                              ),
                            ),
                            Expanded(
                              child:
                              Divider(
                                color: Colors
                                    .grey
                                    .shade300,
                              ),
                            ),
                          ],
                        ),

                        const SizedBox(height: 22),

                        // =================================================
                        // MOBILE NUMBER
                        // =================================================

                        TextField(
                          controller:
                          _phoneController,
                          enabled: !_loading &&
                              !_otpLoading,
                          keyboardType:
                          TextInputType.phone,
                          maxLength: 10,
                          decoration:
                          InputDecoration(
                            counterText: '',
                            labelText:
                            'Mobile Number',
                            hintText:
                            '9876543210',
                            prefixText: '+91 ',
                            prefixIcon:
                            const Icon(
                              Icons.phone,
                            ),
                            border:
                            OutlineInputBorder(
                              borderRadius:
                              BorderRadius.circular(
                                14,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 14),

                        // =================================================
                        // SEND OTP
                        // =================================================

                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child:
                          OutlinedButton.icon(
                            onPressed:
                            _loading ||
                                _otpLoading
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
                              Icons.sms,
                            ),
                            label: Text(
                              _otpLoading
                                  ? 'Sending OTP...'
                                  : 'LOGIN WITH OTP',
                              style:
                              const TextStyle(
                                fontSize: 15,
                                fontWeight:
                                FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                        const SizedBox(height: 18),

                        Text(
                          'Authorized staff only',
                          style: TextStyle(
                            fontSize: 12,
                            color:
                            Colors.grey.shade600,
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