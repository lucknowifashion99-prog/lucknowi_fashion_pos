import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import 'register_details_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() =>
      _RegisterScreenState();
}

class _RegisterScreenState
    extends State<RegisterScreen> {
  final _phoneController =
  TextEditingController();

  bool _loading = false;

  String _formatPhone(String value) {
    String phone = value.trim();

    phone = phone.replaceAll(
      RegExp(r'[\s\-\(\)]'),
      '',
    );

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

  bool _isValidPhone(String value) {
    final phone = _formatPhone(value);

    return RegExp(
      r'^\+91[6-9]\d{9}$',
    ).hasMatch(phone);
  }

  Future<void> _sendOtp() async {
    final phone =
    _formatPhone(
      _phoneController.text,
    );

    if (!_isValidPhone(phone)) {
      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'Please enter a valid 10-digit mobile number.',
          ),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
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
            _loading = false;
          });

          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  RegisterDetailsScreen(
                    verificationId:
                    verificationId,
                    phoneNumber: phone,
                  ),
            ),
          );
        },

        // =====================================================
        // ERROR
        // =====================================================

        onError: (message) {
          if (!mounted) {
            return;
          }

          setState(() {
            _loading = false;
          });

          ScaffoldMessenger.of(context)
              .showSnackBar(
            SnackBar(
              content: Text(message),
              backgroundColor: Colors.red,
            ),
          );
        },

        // =====================================================
        // AUTO VERIFICATION
        // =====================================================

        onAutoVerified: (
            PhoneAuthCredential credential,
            ) async {
          try {
            final userCredential =
            await FirebaseAuth.instance
                .signInWithCredential(
              credential,
            );

            final user =
                userCredential.user;

            if (user == null) {
              throw Exception(
                'Unable to create account.',
              );
            }

            if (!mounted) {
              return;
            }

            setState(() {
              _loading = false;
            });

            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    RegisterDetailsScreen(
                      verificationId: '',
                      phoneNumber: phone,
                      firebaseUser: user,
                    ),
              ),
            );
          } catch (e) {
            if (!mounted) {
              return;
            }

            setState(() {
              _loading = false;
            });

            ScaffoldMessenger.of(context)
                .showSnackBar(
              SnackBar(
                content: Text(
                  'Verification failed: $e',
                ),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        SnackBar(
          content: Text(
            'Failed: $e',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Create Account',
        ),
      ),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding:
            const EdgeInsets.all(24),

            child: ConstrainedBox(
              constraints:
              const BoxConstraints(
                maxWidth: 460,
              ),

              child: Card(
                elevation: 4,
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    22,
                  ),
                ),

                child: Padding(
                  padding:
                  const EdgeInsets.all(
                    26,
                  ),

                  child: Column(
                    children: [
                      // =================================================
                      // ICON
                      // =================================================

                      Container(
                        width: 76,
                        height: 76,
                        decoration:
                        BoxDecoration(
                          color:
                          const Color(
                            0xFFE9E7F5,
                          ),
                          shape:
                          BoxShape.circle,
                        ),
                        child:
                        const Icon(
                          Icons
                              .person_add_alt_1,
                          size: 40,
                          color:
                          Color(
                            0xFF555A9D,
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 20,
                      ),

                      const Text(
                        'Create Your Account',
                        style:
                        TextStyle(
                          fontSize: 24,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),

                      const SizedBox(
                        height: 8,
                      ),

                      const Text(
                        'Verify your mobile number to get started.',
                        textAlign:
                        TextAlign.center,
                        style:
                        TextStyle(
                          color:
                          Colors.grey,
                        ),
                      ),

                      const SizedBox(
                        height: 30,
                      ),

                      // =================================================
                      // MOBILE
                      // =================================================

                      TextField(
                        controller:
                        _phoneController,
                        keyboardType:
                        TextInputType.phone,
                        maxLength: 10,
                        decoration:
                        const InputDecoration(
                          labelText:
                          'Mobile Number',
                          hintText:
                          '9876543210',
                          prefixIcon:
                          Icon(
                            Icons.phone,
                          ),
                          prefixText:
                          '+91 ',
                          border:
                          OutlineInputBorder(),
                          counterText: '',
                        ),
                      ),

                      const SizedBox(
                        height: 20,
                      ),

                      // =================================================
                      // SEND OTP
                      // =================================================

                      SizedBox(
                        width:
                        double.infinity,
                        height: 52,
                        child:
                        ElevatedButton.icon(
                          onPressed:
                          _loading
                              ? null
                              : _sendOtp,
                          icon: _loading
                              ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                            CircularProgressIndicator(
                              strokeWidth:
                              2,
                              color:
                              Colors.white,
                            ),
                          )
                              : const Icon(
                            Icons
                                .sms,
                          ),
                          label: Text(
                            _loading
                                ? 'Sending OTP...'
                                : 'Send OTP',
                            style:
                            const TextStyle(
                              fontSize:
                              16,
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 20,
                      ),

                      const Text(
                        'Your mobile number will be used to secure your account.',
                        textAlign:
                        TextAlign.center,
                        style:
                        TextStyle(
                          fontSize: 12,
                          color:
                          Colors.grey,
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
  }
}