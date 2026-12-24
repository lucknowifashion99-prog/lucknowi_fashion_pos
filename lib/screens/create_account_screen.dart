import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:http/http.dart' as http;
import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

import '../providers/staff_provider.dart';
import '../features/dashboard/dashboard_screen.dart';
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
  final _formKey =
  GlobalKey<FormState>();

  final TextEditingController
  _phoneController =
  TextEditingController();

  final TextEditingController
  _otpController =
  TextEditingController();

  final TextEditingController
  _nameController =
  TextEditingController();

  final TextEditingController
  _shopNameController =
  TextEditingController();

  final TextEditingController
  _usernameController =
  TextEditingController();

  final TextEditingController
  _passwordController =
  TextEditingController();

  final TextEditingController
  _confirmPasswordController =
  TextEditingController();

  static const String _widgetId =
      '36697a726132313137333439';

  static const String _widgetAuthToken =
      '575534TlqJ6AfhH6ab80a03P1';

  static const String
  _registrationVerifyUrl =
      'https://asia-south1-lucknowi-fashion-pos.cloudfunctions.net/'
      'verifyMsg91RegistrationAccessToken';

  bool _otpSent = false;
  bool _otpVerified = false;
  bool _loading = false;
  bool _sdkReady = false;

  String? _reqId;

  // IMPORTANT:
  // This is MSG91 access token.
  // It is NOT Firebase custom token.
  String? _registrationAccessToken;

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  @override
  void initState() {
    super.initState();
    _initializeMsg91();
  }

  void _initializeMsg91() {
    try {
      OTPWidget.initializeWidget(
        _widgetId,
        _widgetAuthToken,
      );

      _sdkReady = true;

      debugPrint(
        'MSG91 initialized successfully.',
      );
    } catch (e) {
      _sdkReady = false;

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

  String _cleanPhone() {
    return _phoneController.text
        .replaceAll(RegExp(r'\D'), '')
        .trim();
  }

  bool _isValidPhone(
      String phone,
      ) {
    return RegExp(
      r'^[6-9]\d{9}$',
    ).hasMatch(phone);
  }

  // =========================================================
  // SEND OTP
  // =========================================================

  Future<void> _sendOtp() async {
    if (_loading) return;

    if (!_sdkReady) {
      _showMessage(
        'MSG91 widget initialize nahi hua.',
        isError: true,
      );
      return;
    }

    final phone =
    _cleanPhone();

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
      _otpVerified = false;
      _registrationAccessToken = null;
    });

    try {
      final response =
      await OTPWidget.sendOTP({
        'identifier': '91$phone',
      });

      debugPrint(
        'MSG91 sendOTP response: $response',
      );

      final data =
          response ??
              <String, dynamic>{};

      final type =
          data['type']
              ?.toString()
              .toLowerCase() ??
              '';

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'OTP send failed.',
        );
      }

      String token =
          data['access-token']
              ?.toString()
              .trim() ??
              '';

      if (token.isEmpty) {
        token =
            data['accessToken']
                ?.toString()
                .trim() ??
                '';
      }

      if (token.isNotEmpty) {
        await _verifyAccessTokenWithBackend(
          token,
        );
        return;
      }

      final reqId =
          data['message']
              ?.toString()
              .trim() ??
              '';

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
        _registrationAccessToken = null;
        _otpController.clear();
      });

      _showMessage(
        'OTP sent successfully.',
      );
    } catch (e) {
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
    if (_loading) return;

    final reqId =
        _reqId?.trim() ?? '';

    final otp =
    _otpController.text.trim();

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
      final response =
      await OTPWidget.verifyOTP({
        'reqId': reqId,
        'otp': otp,
      });

      debugPrint(
        'MSG91 verifyOTP response: $response',
      );

      final data =
          response ??
              <String, dynamic>{};

      final type =
          data['type']
              ?.toString()
              .toLowerCase() ??
              '';

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'OTP verification failed.',
        );
      }

      String accessToken =
          data['access-token']
              ?.toString()
              .trim() ??
              '';

      if (accessToken.isEmpty) {
        accessToken =
            data['accessToken']
                ?.toString()
                .trim() ??
                '';
      }

      if (accessToken.isEmpty) {
        final message =
            data['message']
                ?.toString()
                .trim() ??
                '';

        if (message.split('.').length == 3) {
          accessToken = message;
        }
      }

      if (accessToken.isEmpty) {
        throw Exception(
          'OTP verified but MSG91 access-token nahi mila.',
        );
      }

      await _verifyAccessTokenWithBackend(
        accessToken,
      );
    } catch (e) {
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
  // VERIFY REGISTRATION TOKEN
  // =========================================================

  Future<void>
  _verifyAccessTokenWithBackend(
      String accessToken,
      ) async {
    final token =
    accessToken.trim();

    if (token.isEmpty) {
      throw Exception(
        'MSG91 access token is empty.',
      );
    }

    final response =
    await http
        .post(
      Uri.parse(
        _registrationVerifyUrl,
      ),
      headers: const {
        'Content-Type':
        'application/json',
        'Accept':
        'application/json',
      },
      body: jsonEncode({
        'accessToken': token,
      }),
    )
        .timeout(
      const Duration(
        seconds: 20,
      ),
    );

    debugPrint(
      'Registration verification status: '
          '${response.statusCode}',
    );

    debugPrint(
      'Registration verification response: '
          '${response.body}',
    );

    Map<String, dynamic>? data;

    try {
      final decoded =
      jsonDecode(response.body);

      if (decoded
      is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {}

    if (response.statusCode == 409) {
      throw Exception(
        data?['message']?.toString() ??
            'This mobile number is already registered.',
      );
    }

    if (response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        data?['message']?.toString() ??
            'Registration verification failed.',
      );
    }

    if (data?['verified'] != true) {
      throw Exception(
        data?['message']?.toString() ??
            'Mobile verification failed.',
      );
    }

    if (data?['canRegister'] != true) {
      throw Exception(
        data?['message']?.toString() ??
            'This mobile number cannot be used for registration.',
      );
    }

    if (data?['alreadyRegistered'] ==
        true) {
      throw Exception(
        data?['message']?.toString() ??
            'This mobile number is already registered.',
      );
    }

    // IMPORTANT:
    // Save MSG91 token, NOT Firebase custom token.
    if (!mounted) return;

    setState(() {
      _registrationAccessToken =
          token;
      _otpVerified = true;
      _otpSent = true;
    });

    _showMessage(
      'Mobile number verified. You can now create your account.',
    );
  }

  // =========================================================
  // CREATE ACCOUNT
  // =========================================================
  Future<void> _createAccount() async {
    if (_loading) {
      return;
    }

    if (!_otpVerified || _registrationAccessToken == null) {
      _showMessage(
        'Please verify your mobile number first.',
        isError: true,
      );
      return;
    }

    final name = _nameController.text.trim();
    final shopName = _shopNameController.text.trim();
    final username = _usernameController.text.trim();
    final password = _passwordController.text;
    final rawPhone = _phoneController.text.trim();

    final phoneDigits =
    rawPhone.replaceAll(RegExp(r'\D'), '');

    final phone = phoneDigits.length == 10
        ? '+91$phoneDigits'
        : rawPhone;

    if (name.isEmpty ||
        shopName.isEmpty ||
        username.isEmpty ||
        password.isEmpty ||
        phone.isEmpty) {
      _showMessage(
        'Please fill all required fields.',
        isError: true,
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      debugPrint('======================================');
      debugPrint('CREATE OWNER ACCOUNT START');
      debugPrint('Username: $username');
      debugPrint('======================================');

      // =========================================================
      // CREATE OWNER ACCOUNT
      // =========================================================

      final result =
      await StaffAccountService.instance.createOwnerAccount(
        name: name,
        shopName: shopName,
        username: username,
        password: password,
        phoneNumber: phone,
        registrationAccessToken:
        _registrationAccessToken!,
      );

      debugPrint('Owner account created.');
      debugPrint('UID: ${result.uid}');
      debugPrint('Username: ${result.username}');
      debugPrint('Shop ID: ${result.shopId}');

      if (!mounted) {
        return;
      }

      // =========================================================
      // IMPORTANT:
      // Firebase account was created and authenticated by
      // StaffAccountService.
      //
      // Now connect that Firebase session to StaffProvider.
      // This sets _loggedInStaff and makes isLoggedIn = true.
      // =========================================================
      final staffProvider =
      context.read<StaffProvider>();

// Login through the same platform-specific login system
// already used by the POS.
//
// Windows -> Firebase REST login
// Android -> Firebase Auth login
      final loggedIn = await staffProvider.login(
        username,
        password,
      );

      if (!loggedIn) {
        throw Exception(
          'Account was created, but automatic login failed.',
        );
      }

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const DashboardScreen(),
        ),
            (route) => false,
      );

      debugPrint('======================================');
      debugPrint('OWNER AUTO LOGIN SUCCESS');
      debugPrint(
        'StaffProvider isLoggedIn: ${staffProvider.isLoggedIn}',
      );
      debugPrint(
        'Logged-in Staff: ${staffProvider.loggedInStaff?.name}',
      );
      debugPrint(
        'Role: ${staffProvider.loggedInStaff?.role}',
      );
      debugPrint('======================================');

      debugPrint('======================================');
      debugPrint('OWNER CREATE ACCOUNT LOGIN SUCCESS');
      debugPrint('StaffProvider isLoggedIn: '
          '${staffProvider.isLoggedIn}');
      debugPrint('======================================');

      if (!mounted) {
        return;
      }

      _showMessage(
        'Account created successfully.',
      );

      // =========================================================
      // DO NOT Navigator.pop()
      //
      // AppStartScreen is already listening to StaffProvider.
      // Once isLoggedIn becomes true, it automatically shows
      // DashboardScreen.
      // =========================================================

    } catch (e) {
      debugPrint(
        'Create Owner Account error: $e',
      );

      if (!mounted) {
        return;
      }

      _showMessage(
        e.toString().replaceFirst('Exception: ', ''),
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
  // RESEND OTP
  // =========================================================

  Future<void> _resendOtp() async {
    if (_loading) return;

    final phone =
    _cleanPhone();

    if (!_isValidPhone(phone)) {
      _showMessage(
        'Please enter a valid mobile number.',
        isError: true,
      );
      return;
    }

    setState(() {
      _loading = true;
      _otpVerified = false;
      _registrationAccessToken =
      null;
    });

    try {
      final response =
      await OTPWidget.sendOTP({
        'identifier': '91$phone',
      });

      final data =
          response ??
              <String, dynamic>{};

      final type =
          data['type']
              ?.toString()
              .toLowerCase() ??
              '';

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'Resend OTP failed.',
        );
      }

      String token =
          data['access-token']
              ?.toString()
              .trim() ??
              '';

      if (token.isEmpty) {
        token =
            data['accessToken']
                ?.toString()
                .trim() ??
                '';
      }

      if (token.isNotEmpty) {
        await _verifyAccessTokenWithBackend(
          token,
        );
        return;
      }

      final newReqId =
          data['message']
              ?.toString()
              .trim() ??
              '';

      if (newReqId.isEmpty) {
        throw Exception(
          'MSG91 ne new reqId return nahi kiya.',
        );
      }

      if (!mounted) return;

      setState(() {
        _reqId = newReqId;
        _otpSent = true;
        _otpVerified = false;
        _registrationAccessToken =
        null;
        _otpController.clear();
      });

      _showMessage(
        'OTP resent successfully.',
      );
    } catch (e) {
      if (!mounted) return;

      _showMessage(
        'Resend OTP failed: $e',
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
          isError
              ? Colors.red
              : null,
          behavior:
          SnackBarBehavior.floating,
        ),
      );
  }

  // =========================================================
  // INPUT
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
      prefixIcon:
      Icon(icon),
      suffixIcon:
      suffixIcon,
      border:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
          12,
        ),
      ),
      enabledBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
          12,
        ),
      ),
      focusedBorder:
      OutlineInputBorder(
        borderRadius:
        BorderRadius.circular(
          12,
        ),
        borderSide:
        BorderSide(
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
  // SECTION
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
          style:
          const TextStyle(
            fontSize: 20,
            fontWeight:
            FontWeight.bold,
          ),
        ),
        const SizedBox(
          height: 4,
        ),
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
  Widget build(
      BuildContext context,
      ) {
    final theme =
    Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title:
        const Text(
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
            const EdgeInsets.all(
              24,
            ),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment
                    .start,
                children: [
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
                          style:
                          TextStyle(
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
                              : (_otpSent
                              ? _resendOtp
                              : _sendOtp),
                          child:
                          Text(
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
                              icon:
                              Icons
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
                        color: Colors
                            .green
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
                            color:
                            Colors.green,
                          ),
                          SizedBox(
                            width: 8,
                          ),
                          Expanded(
                            child: Text(
                              'Mobile number verified and available for registration',
                              style:
                              TextStyle(
                                color:
                                Colors
                                    .green,
                                fontWeight:
                                FontWeight
                                    .w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(
                    height: 32,
                  ),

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
                    enabled:
                    !_loading,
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
                    enabled:
                    !_loading,
                    decoration:
                    _inputDecoration(
                      label:
                      'Shop Name',
                      hint:
                      'Enter your shop name',
                      icon:
                      Icons.store_outlined,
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
                    enabled:
                    !_loading,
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
                    enabled:
                    !_loading,
                    obscureText:
                    _obscurePassword,
                    decoration:
                    _inputDecoration(
                      label:
                      'Password',
                      hint:
                      'Create password',
                      icon:
                      Icons.lock_outline,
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
                    enabled:
                    !_loading,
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
                      icon:
                      _loading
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
                            .person_add_alt_1,
                      ),
                      label:
                      Text(
                        _loading
                            ? 'Please wait...'
                            : 'Create Account',
                        style:
                        const TextStyle(
                          fontSize: 16,
                          fontWeight:
                          FontWeight.w600,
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