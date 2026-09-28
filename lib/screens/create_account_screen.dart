import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

import '../services/staff_account_service.dart';

class CreateAccountScreen extends StatefulWidget {
  const CreateAccountScreen({
    super.key,
  });

  @override
  State<CreateAccountScreen> createState() =>
      _CreateAccountScreenState();
}

class _CreateAccountScreenState
    extends State<CreateAccountScreen> {
  final _formKey = GlobalKey<FormState>();

  final _phoneController =
  TextEditingController();

  final _otpController =
  TextEditingController();

  final _nameController =
  TextEditingController();

  final _shopNameController =
  TextEditingController();

  final _usernameController =
  TextEditingController();

  final _passwordController =
  TextEditingController();

  final _confirmPasswordController =
  TextEditingController();

  // =========================================================
  // MSG91 CONFIG
  // =========================================================

  // IMPORTANT:
  // Apne existing MSG91 Widget ID yahan rakho.
  static const String _widgetId =
      '36697a726132313137333439';

  // IMPORTANT:
  // Apna existing MSG91 Client-side token yahan rakho.
  // Is value ko kisi ke saath share mat karna.
  static const String _widgetAuthToken =
      '575534TlqJ6AfhH6ab80a03P1';

  // Local Firebase Functions emulator.
  //
  // Jab production Firebase Function deploy hoga,
  // is URL ko production URL se replace karenge.
  static const String _backendVerifyUrl =
      'http://127.0.0.1:5001/'
      'lucknowi-fashion-pos/'
      'asia-south1/'
      'verifyMsg91AccessToken';

  // =========================================================
  // STATE
  // =========================================================

  bool _otpSent = false;
  bool _otpVerified = false;
  bool _loading = false;
  bool _sdkReady = false;

  String? _reqId;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _initializeMsg91();
  }

  // =========================================================
  // MSG91 INITIALIZE
  // =========================================================

  void _initializeMsg91() {
    try {
      OTPWidget.initializeWidget(
        _widgetId,
        _widgetAuthToken,
      );

      _sdkReady = true;
    } catch (e) {
      debugPrint(
        'MSG91 initialization failed: $e',
      );
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    _nameController.dispose();
    _shopNameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // =========================================================
  // PHONE
  // =========================================================

  String _cleanPhone() {
    return _phoneController.text
        .replaceAll(RegExp(r'\D'), '')
        .trim();
  }

  bool _isValidPhone(String phone) {
    return RegExp(
      r'^[6-9]\d{9}$',
    ).hasMatch(phone);
  }

  // =========================================================
  // SEND OTP
  // =========================================================

  Future<void> _sendOtp() async {
    if (_loading) {
      return;
    }

    if (!_sdkReady) {
      _showMessage(
        'MSG91 widget initialize nahi hua.',
        isError: true,
      );
      return;
    }

    final phone = _cleanPhone();

    if (!_isValidPhone(phone)) {
      _showMessage(
        'Please enter a valid 10-digit Indian mobile number.',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
    });

    try {
      final response = await OTPWidget.sendOTP({
        'identifier': '91$phone',
      });

      debugPrint(
        'MSG91 sendOTP response: $response',
      );

      final Map<String, dynamic> data =
          response ?? <String, dynamic>{};

      if (data.isEmpty) {
        throw Exception(
          'MSG91 ne empty response diya.',
        );
      }

      final type =
      data['type']?.toString().toLowerCase();

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'OTP send failed.',
        );
      }

      // -----------------------------------------------------
      // Some MSG91 configurations may return token directly.
      // Normally we receive reqId/message here.
      // -----------------------------------------------------

      final immediateToken =
          data['access-token']
              ?.toString()
              .trim() ??
              '';

      if (immediateToken.isNotEmpty) {
        await _verifyAccessTokenWithBackend(
          immediateToken,
        );
        return;
      }

      final reqId =
          data['message']?.toString().trim() ?? '';

      if (reqId.isEmpty) {
        throw Exception(
          'MSG91 ne reqId return nahi kiya.',
        );
      }

      if (!mounted) return;

      setState(() {
        _reqId = reqId;
        _otpSent = true;
        _otpVerified = false;
      });

      _showMessage(
        'OTP sent successfully.',
      );
    } catch (e) {
      debugPrint(
        'MSG91 send OTP error: $e',
      );

      if (!mounted) return;

      _showMessage(
        'OTP send failed: $e',
        isError: true,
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
  // VERIFY OTP
  // =========================================================

  Future<void> _verifyOtp() async {
    if (_loading) {
      return;
    }

    final reqId = _reqId?.trim() ?? '';
    final otp = _otpController.text.trim();

    if (reqId.isEmpty) {
      _showMessage(
        'Pehle OTP send karo.',
        isError: true,
      );
      return;
    }

    if (otp.length != 4) {
      _showMessage(
        'Please enter the 4-digit OTP.',
        isError: true,
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      final response = await OTPWidget.verifyOTP({
        'reqId': reqId,
        'otp': otp,
      });

      debugPrint(
        'MSG91 verifyOTP response: $response',
      );

      final Map<String, dynamic> data =
          response ?? <String, dynamic>{};

      if (data.isEmpty) {
        throw Exception(
          'MSG91 ne empty verification response diya.',
        );
      }

      final type =
      data['type']?.toString().toLowerCase();

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'OTP verification failed.',
        );
      }

      // IMPORTANT:
      // sendotp_flutter_sdk successful verification
      // me JWT token "message" field me return kar raha hai.
      String accessToken =
          data['access-token']
              ?.toString()
              .trim() ??
              '';

      if (accessToken.isEmpty) {
        accessToken =
            data['message']
                ?.toString()
                .trim() ??
                '';
      }

      if (accessToken.isEmpty) {
        throw Exception(
          'OTP verified but access-token nahi mila.',
        );
      }

      debugPrint(
        'MSG91 OTP verified. '
            'Sending access token to backend.',
      );

      await _verifyAccessTokenWithBackend(
        accessToken,
      );
    } catch (e) {
      debugPrint(
        'MSG91 verify OTP error: $e',
      );

      if (!mounted) return;

      _showMessage(
        'OTP verification failed: $e',
        isError: true,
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
  // VERIFY MSG91 TOKEN WITH FIREBASE BACKEND
  // =========================================================

  Future<void> _verifyAccessTokenWithBackend(
      String accessToken) async {
    final token = accessToken.trim();

    if (token.isEmpty) {
      throw Exception(
        'MSG91 access token is empty.',
      );
    }

    final response = await http.post(
      Uri.parse(_backendVerifyUrl),
      headers: const {
        'Content-Type': 'application/json',
        'Accept': 'application/json',
      },
      body: jsonEncode({
        'accessToken': token,
      }),
    );

    debugPrint(
      'MSG91 backend verification: '
          '${response.statusCode}',
    );

    Map<String, dynamic>? data;

    try {
      final decoded =
      jsonDecode(response.body);

      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {
      data = null;
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        data?['verified'] != true) {
      throw Exception(
        data?['message']?.toString() ??
            'MSG91 backend verification failed.',
      );
    }

    if (!mounted) return;

    setState(() {
      _otpVerified = true;
      _otpSent = true;
    });

    _showMessage(
      'Mobile number verified successfully.',
    );
  }

  // =========================================================
  // CREATE OWNER ACCOUNT
  // =========================================================

  Future<void> _createAccount() async {
    if (_loading) {
      return;
    }

    if (!_otpVerified) {
      _showMessage(
        'Please verify your mobile number first.',
        isError: true,
      );
      return;
    }

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final password =
    _passwordController.text.trim();

    final confirmPassword =
    _confirmPasswordController.text.trim();

    if (password != confirmPassword) {
      _showMessage(
        'Passwords do not match.',
        isError: true,
      );
      return;
    }

    final phone = _cleanPhone();

    if (!_isValidPhone(phone)) {
      _showMessage(
        'Please enter a valid mobile number.',
        isError: true,
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
    });

    try {
      final result =
      await StaffAccountService.instance
          .createOwnerAccount(
        name: _nameController.text.trim(),
        shopName:
        _shopNameController.text.trim(),
        username:
        _usernameController.text.trim(),
        password: password,
        phoneNumber: '+91$phone',
      );

      if (!mounted) return;

      _showMessage(
        'Account created successfully.',
      );

      await Future.delayed(
        const Duration(milliseconds: 700),
      );

      if (!mounted) return;

      // Account creation ke baad Login screen par
      // wapas bhej do.
      Navigator.pop(context, result);
    } catch (e) {
      debugPrint(
        'Create Owner Account error: $e',
      );

      if (!mounted) return;

      _showMessage(
        'Account creation failed: $e',
        isError: true,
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
  // MESSAGE
  // =========================================================

  void _showMessage(
      String message, {
        bool isError = false,
      }) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
          isError ? Colors.red : null,
        ),
      );
  }

  // =========================================================
  // INPUT DECORATION
  // =========================================================

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon),
      suffixIcon: suffixIcon,
      border: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(12),
        borderSide: BorderSide(
          color:
          Theme.of(context)
              .colorScheme
              .primary,
          width: 2,
        ),
      ),
    );
  }

  // =========================================================
  // SECTION TITLE
  // =========================================================

  Widget _sectionTitle(
      String title,
      String subtitle,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 20,
            fontWeight:
            FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: TextStyle(
            color:
            Colors.grey.shade600,
            fontSize: 13,
          ),
        ),
      ],
    );
  }

  // =========================================================
  // BUILD
  // =========================================================

  @override
  Widget build(BuildContext context) {
    final theme =
    Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Create Account',
        ),
        centerTitle: true,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints:
          const BoxConstraints(
            maxWidth: 650,
          ),
          child:
          SingleChildScrollView(
            padding:
            const EdgeInsets.all(24),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  // =================================================
                  // HEADER
                  // =================================================

                  Center(
                    child: Column(
                      children: [
                        Container(
                          width: 80,
                          height: 80,
                          decoration:
                          BoxDecoration(
                            color: theme
                                .colorScheme
                                .primary
                                .withValues(
                              alpha: 0.1,
                            ),
                            borderRadius:
                            BorderRadius
                                .circular(
                              22,
                            ),
                          ),
                          child: Icon(
                            Icons
                                .storefront_rounded,
                            size: 42,
                            color: theme
                                .colorScheme
                                .primary,
                          ),
                        ),
                        const SizedBox(
                          height: 16,
                        ),
                        const Text(
                          'Create your shop account',
                          style:
                          TextStyle(
                            fontSize: 25,
                            fontWeight:
                            FontWeight
                                .bold,
                          ),
                        ),
                        const SizedBox(
                          height: 6,
                        ),
                        Text(
                          'Set up your Lucknowi Fashion POS account',
                          textAlign:
                          TextAlign
                              .center,
                          style: TextStyle(
                            color: Colors
                                .grey
                                .shade600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(
                    height: 32,
                  ),

                  // =================================================
                  // MOBILE VERIFICATION
                  // =================================================

                  _sectionTitle(
                    'Mobile Verification',
                    'Verify your mobile number with OTP',
                  ),

                  const SizedBox(
                    height: 16,
                  ),

                  Row(
                    crossAxisAlignment:
                    CrossAxisAlignment
                        .start,
                    children: [
                      Expanded(
                        child:
                        TextFormField(
                          controller:
                          _phoneController,
                          keyboardType:
                          TextInputType
                              .phone,
                          enabled:
                          !_otpVerified &&
                              !_loading,
                          maxLength: 10,
                          decoration:
                          _inputDecoration(
                            label:
                            'Mobile Number',
                            hint:
                            '9876543210',
                            icon:
                            Icons.phone,
                          ).copyWith(
                            counterText:
                            '',
                            prefixText:
                            '+91 ',
                          ),
                        ),
                      ),
                      const SizedBox(
                        width: 10,
                      ),
                      SizedBox(
                        height: 56,
                        child:
                        FilledButton(
                          onPressed:
                          _loading ||
                              _otpVerified
                              ? null
                              : _sendOtp,
                          child: Text(
                            _otpSent
                                ? 'Resend'
                                : 'Send OTP',
                          ),
                        ),
                      ),
                    ],
                  ),

                  if (_otpSent &&
                      !_otpVerified) ...[
                    const SizedBox(
                      height: 14,
                    ),
                    Row(
                      crossAxisAlignment:
                      CrossAxisAlignment
                          .start,
                      children: [
                        Expanded(
                          child:
                          TextFormField(
                            controller:
                            _otpController,
                            keyboardType:
                            TextInputType
                                .number,
                            enabled:
                            !_loading,
                            maxLength: 4,
                            decoration:
                            _inputDecoration(
                              label:
                              'Enter OTP',
                              hint:
                              '4 digit OTP',
                              icon: Icons
                                  .lock_outline,
                            ).copyWith(
                              counterText:
                              '',
                            ),
                          ),
                        ),
                        const SizedBox(
                          width: 10,
                        ),
                        SizedBox(
                          height: 56,
                          child:
                          FilledButton(
                            onPressed:
                            _loading
                                ? null
                                : _verifyOtp,
                            child:
                            const Text(
                              'Verify',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],

                  if (_otpVerified)
                    Container(
                      margin:
                      const EdgeInsets
                          .only(
                        top: 10,
                      ),
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration:
                      BoxDecoration(
                        borderRadius:
                        BorderRadius
                            .circular(
                          10,
                        ),
                        color: Colors.green
                            .withValues(
                          alpha: 0.10,
                        ),
                      ),
                      child:
                      const Row(
                        children: [
                          Icon(
                            Icons
                                .check_circle,
                            color: Colors
                                .green,
                          ),
                          SizedBox(
                            width: 8,
                          ),
                          Text(
                            'Mobile number verified',
                            style:
                            TextStyle(
                              color: Colors
                                  .green,
                              fontWeight:
                              FontWeight
                                  .w600,
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(
                    height: 32,
                  ),

                  // =================================================
                  // OWNER DETAILS
                  // =================================================

                  _sectionTitle(
                    'Owner Details',
                    'Enter the account owner information',
                  ),

                  const SizedBox(
                    height: 16,
                  ),

                  TextFormField(
                    controller:
                    _nameController,
                    enabled: !_loading,
                    decoration:
                    _inputDecoration(
                      label:
                      'Owner Name',
                      hint:
                      'Enter your full name',
                      icon: Icons
                          .person_outline,
                    ),
                    validator:
                        (value) {
                      if (value ==
                          null ||
                          value
                              .trim()
                              .isEmpty) {
                        return 'Enter owner name';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(
                    height: 14,
                  ),

                  TextFormField(
                    controller:
                    _shopNameController,
                    enabled: !_loading,
                    decoration:
                    _inputDecoration(
                      label:
                      'Shop Name',
                      hint:
                      'Enter your shop name',
                      icon: Icons
                          .store_outlined,
                    ),
                    validator:
                        (value) {
                      if (value ==
                          null ||
                          value
                              .trim()
                              .isEmpty) {
                        return 'Enter shop name';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(
                    height: 32,
                  ),

                  // =================================================
                  // LOGIN DETAILS
                  // =================================================

                  _sectionTitle(
                    'Login Details',
                    'Create your POS username and password',
                  ),

                  const SizedBox(
                    height: 16,
                  ),

                  TextFormField(
                    controller:
                    _usernameController,
                    enabled: !_loading,
                    decoration:
                    _inputDecoration(
                      label:
                      'Username',
                      hint:
                      'Create username',
                      icon: Icons
                          .person_pin_outlined,
                    ),
                    validator:
                        (value) {
                      final username =
                          value
                              ?.trim() ??
                              '';

                      if (username
                          .isEmpty) {
                        return 'Enter username';
                      }

                      if (username.length <
                          3) {
                        return 'Minimum 3 characters';
                      }

                      if (!RegExp(
                        r'^[a-zA-Z0-9._-]+$',
                      ).hasMatch(
                        username,
                      )) {
                        return 'Only letters, numbers, . _ - allowed';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(
                    height: 14,
                  ),

                  TextFormField(
                    controller:
                    _passwordController,
                    enabled: !_loading,
                    obscureText:
                    _obscurePassword,
                    decoration:
                    _inputDecoration(
                      label:
                      'Password',
                      hint:
                      'Create password',
                      icon: Icons
                          .lock_outline,
                      suffixIcon:
                      IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons
                              .visibility_outlined
                              : Icons
                              .visibility_off_outlined,
                        ),
                        onPressed:
                            () {
                          setState(() {
                            _obscurePassword =
                            !_obscurePassword;
                          });
                        },
                      ),
                    ),
                    validator:
                        (value) {
                      if (value ==
                          null ||
                          value.isEmpty) {
                        return 'Enter password';
                      }

                      if (value.length <
                          6) {
                        return 'Minimum 6 characters';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(
                    height: 14,
                  ),

                  TextFormField(
                    controller:
                    _confirmPasswordController,
                    enabled: !_loading,
                    obscureText:
                    _obscureConfirmPassword,
                    decoration:
                    _inputDecoration(
                      label:
                      'Confirm Password',
                      hint:
                      'Re-enter password',
                      icon: Icons
                          .lock_reset_outlined,
                      suffixIcon:
                      IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons
                              .visibility_outlined
                              : Icons
                              .visibility_off_outlined,
                        ),
                        onPressed:
                            () {
                          setState(() {
                            _obscureConfirmPassword =
                            !_obscureConfirmPassword;
                          });
                        },
                      ),
                    ),
                    validator:
                        (value) {
                      if (value ==
                          null ||
                          value.isEmpty) {
                        return 'Confirm password';
                      }

                      if (value !=
                          _passwordController
                              .text) {
                        return 'Passwords do not match';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(
                    height: 28,
                  ),

                  // =================================================
                  // CREATE ACCOUNT
                  // =================================================

                  SizedBox(
                    width:
                    double.infinity,
                    height: 54,
                    child:
                    FilledButton.icon(
                      onPressed:
                      _loading
                          ? null
                          : _createAccount,
                      icon: _loading
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child:
                        CircularProgressIndicator(
                          strokeWidth: 2,
                          color:
                          Colors
                              .white,
                        ),
                      )
                          : const Icon(
                        Icons
                            .person_add_alt_1,
                      ),
                      label: Text(
                        _loading
                            ? 'Please wait...'
                            : 'Create Account',
                        style:
                        const TextStyle(
                          fontSize: 16,
                          fontWeight:
                          FontWeight
                              .w600,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(
                    height: 20,
                  ),

                  Center(
                    child: Text(
                      'Your shop data will be securely separated from other shops.',
                      textAlign:
                      TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors
                            .grey
                            .shade600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}