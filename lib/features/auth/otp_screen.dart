import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

import '../../providers/staff_provider.dart';

class OtpScreen extends StatefulWidget {
  final String phoneNumber;
  final String reqId;

  const OtpScreen({
    super.key,
    required this.phoneNumber,
    required this.reqId,
  });

  @override
  State<OtpScreen> createState() => _OtpScreenState();
}

class _OtpScreenState extends State<OtpScreen> {
  // =========================================================
  // MSG91 CONFIG
  // =========================================================

  static const String _widgetId =
      '36697a726132313137333439';

  static const String _widgetAuthToken =
      '575534TlqJ6AfhH6ab80a03P1';

  // =========================================================
  // PRODUCTION BACKEND
  // =========================================================

  static const String _backendVerifyUrl =
      'https://asia-south1-lucknowi-fashion-pos.cloudfunctions.net/'
      'verifyMsg91AccessToken';

  // =========================================================
  // CONTROLLER
  // =========================================================

  final TextEditingController _otpController =
  TextEditingController();

  // =========================================================
  // STATE
  // =========================================================

  late String _reqId;

  bool _loading = false;
  bool _sdkReady = false;

  String _status = 'Enter the OTP sent to your mobile';

  // =========================================================
  // INIT
  // =========================================================

  @override
  void initState() {
    super.initState();

    _reqId = widget.reqId;

    _initializeMsg91();
  }

  // =========================================================
  // MSG91 INITIALIZE
  // =========================================================

  Future<void> _initializeMsg91() async {
    try {
      OTPWidget.initializeWidget(
        _widgetId,
        _widgetAuthToken,
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _sdkReady = true;
        _status = 'Enter the OTP sent to your mobile';
      });
    } catch (e) {
      debugPrint(
        'MSG91 initialization error: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _status = 'MSG91 initialization failed';
      });

      _showMessage(
        'MSG91 initialization failed: $e',
        isError: true,
      );
    }
  }

  // =========================================================
  // DISPOSE
  // =========================================================

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  // =========================================================
  // VERIFY OTP
  // =========================================================

  Future<void> _verifyOtp() async {
    if (_loading) {
      return;
    }

    if (!_sdkReady) {
      _showMessage(
        'MSG91 is still loading. Please wait.',
        isError: true,
      );

      return;
    }

    final otp = _otpController.text.trim();

    if (otp.length != 4 ||
        !RegExp(r'^\d{4}$').hasMatch(otp)) {
      _showMessage(
        'Please enter the 4-digit OTP.',
        isError: true,
      );

      return;
    }

    if (_reqId.trim().isEmpty) {
      _showMessage(
        'OTP session expired. Please request a new OTP.',
        isError: true,
      );

      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _loading = true;
      _status = 'Verifying OTP...';
    });

    try {
      // =======================================================
      // MSG91 VERIFY OTP
      // =======================================================

      final response = await OTPWidget.verifyOTP({
        'reqId': _reqId,
        'otp': otp,
      });

      debugPrint(
        'MSG91 verifyOTP response received.',
      );

      final Map<String, dynamic> data =
          response ?? <String, dynamic>{};

      if (data.isEmpty) {
        throw Exception(
          'MSG91 returned an empty response.',
        );
      }

      // =======================================================
      // CHECK SUCCESS
      // =======================================================

      final type =
      data['type']?.toString().toLowerCase();

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'OTP verification failed.',
        );
      }

      // =======================================================
      // GET ACCESS TOKEN
      // =======================================================

      String accessToken =
          data['access-token']?.toString().trim() ?? '';

      // Some MSG91 SDK responses return the JWT
      // inside the "message" field.
      if (accessToken.isEmpty) {
        accessToken =
            data['message']?.toString().trim() ?? '';
      }

      if (accessToken.isEmpty) {
        throw Exception(
          'OTP verified but MSG91 access-token was not returned.',
        );
      }

      debugPrint(
        'MSG91 OTP verified. Access token received.',
      );

      // =======================================================
      // SEND ACCESS TOKEN TO PRODUCTION BACKEND
      // =======================================================

      if (!mounted) {
        return;
      }

      setState(() {
        _status = 'Checking your account...';
      });

      final backendResponse = await http.post(
        Uri.parse(_backendVerifyUrl),
        headers: const {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'accessToken': accessToken,
        }),
      );

      debugPrint(
        'Backend status: ${backendResponse.statusCode}',
      );

      debugPrint(
        'Backend response received.',
      );

      Map<String, dynamic> backendData =
      <String, dynamic>{};

      try {
        final decoded =
        jsonDecode(backendResponse.body);

        if (decoded is Map<String, dynamic>) {
          backendData = decoded;
        }
      } catch (_) {
        backendData = <String, dynamic>{};
      }

      // =======================================================
      // BACKEND FAILURE
      // =======================================================

      if (backendResponse.statusCode < 200 ||
          backendResponse.statusCode >= 300) {
        throw Exception(
          backendData['message']?.toString() ??
              'Server authentication failed.',
        );
      }

      if (backendData['success'] != true) {
        throw Exception(
          backendData['message']?.toString() ??
              'Account verification failed.',
        );
      }

      // =======================================================
      // GET FIREBASE CUSTOM TOKEN
      // =======================================================

      final customToken =
      backendData['customToken']
          ?.toString()
          .trim();

      if (customToken == null ||
          customToken.isEmpty) {
        throw Exception(
          'Server did not return Firebase custom token.',
        );
      }

      // =======================================================
      // FIREBASE CUSTOM TOKEN LOGIN
      // =======================================================

      if (!mounted) {
        return;
      }

      setState(() {
        _status = 'Signing you in...';
      });

      final userCredential =
      await FirebaseAuth.instance
          .signInWithCustomToken(
        customToken,
      );

      final user = userCredential.user;

      if (user == null) {
        throw Exception(
          'Firebase user could not be created.',
        );
      }

      debugPrint(
        'Firebase custom-token login successful.',
      );

      debugPrint(
        'Firebase UID: ${user.uid}',
      );

      // =======================================================
      // EXISTING STAFF LOGIN FLOW
      // =======================================================

      if (!mounted) {
        return;
      }

      setState(() {
        _status = 'Loading your account...';
      });

      final staffProvider =
      context.read<StaffProvider>();

      final success =
      await staffProvider.loginWithFirebaseUser(
        user,
      );

      if (!mounted) {
        return;
      }

      if (!success) {
        await FirebaseAuth.instance.signOut();

        throw Exception(
          'This mobile number is not linked to an active staff account.',
        );
      }

      // =======================================================
      // SUCCESS
      // =======================================================

      setState(() {
        _status = 'Login successful ✓';
      });

      _showMessage(
        'OTP verified. Login successful!',
      );

      await Future.delayed(
        const Duration(milliseconds: 400),
      );

      if (!mounted) {
        return;
      }

      // Return to app root.
      // Existing app startup/provider flow will show Dashboard.
      Navigator.of(context).popUntil(
            (route) => route.isFirst,
      );
    } on FirebaseAuthException catch (e) {
      debugPrint(
        'Firebase custom-token error: ${e.code}',
      );

      if (!mounted) {
        return;
      }

      String message;

      switch (e.code) {
        case 'invalid-custom-token':
          message =
          'Firebase authentication token is invalid.';
          break;

        case 'custom-token-mismatch':
          message =
          'Firebase project configuration mismatch.';
          break;

        case 'network-request-failed':
          message =
          'Internet connection failed. Please try again.';
          break;

        case 'too-many-requests':
          message =
          'Too many attempts. Please try again later.';
          break;

        default:
          message =
          'Firebase login failed: '
              '${e.message ?? e.code}';
      }

      setState(() {
        _status = 'Login failed';
      });

      _showMessage(
        message,
        isError: true,
      );
    } catch (e) {
      debugPrint(
        'MSG91/Firebase login error: $e',
      );

      if (!mounted) {
        return;
      }

      setState(() {
        _status = 'Login failed';
      });

      final message =
      e.toString().replaceFirst(
        'Exception: ',
        '',
      );

      _showMessage(
        message,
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
    if (_loading) {
      return;
    }

    if (!_sdkReady) {
      _showMessage(
        'MSG91 is not ready yet.',
        isError: true,
      );

      return;
    }

    if (_reqId.trim().isEmpty) {
      _showMessage(
        'OTP session expired. Please go back and request OTP again.',
        isError: true,
      );

      return;
    }

    setState(() {
      _loading = true;
      _status = 'Resending OTP...';
    });

    try {
      final response =
      await OTPWidget.retryOTP({
        'reqId': _reqId,
      });

      debugPrint(
        'MSG91 retryOTP response received.',
      );

      final Map<String, dynamic> data =
          response ?? <String, dynamic>{};

      final type =
      data['type']?.toString().toLowerCase();

      if (type != 'success') {
        throw Exception(
          data['message']?.toString() ??
              'Could not resend OTP.',
        );
      }

      if (!mounted) {
        return;
      }

      setState(() {
        _otpController.clear();
        _status = 'New OTP sent';
      });

      _showMessage(
        'OTP resent successfully.',
      );
    } catch (e) {
      if (!mounted) {
        return;
      }

      _showMessage(
        'Resend failed: $e',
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
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor:
          isError ? Colors.red : null,
          duration:
          const Duration(seconds: 4),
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
          'Verify Mobile',
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding:
            const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints:
              const BoxConstraints(
                maxWidth: 430,
              ),
              child: Card(
                elevation: 6,
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(24),
                ),
                child: Padding(
                  padding:
                  const EdgeInsets.all(28),
                  child: Column(
                    children: [
                      // =================================================
                      // ICON
                      // =================================================

                      CircleAvatar(
                        radius: 40,
                        backgroundColor:
                        Theme.of(context)
                            .colorScheme
                            .primaryContainer,
                        child: Icon(
                          Icons.sms_outlined,
                          size: 42,
                          color:
                          Theme.of(context)
                              .colorScheme
                              .primary,
                        ),
                      ),

                      const SizedBox(
                        height: 18,
                      ),

                      const Text(
                        'Verify OTP',
                        style: TextStyle(
                          fontSize: 26,
                          fontWeight:
                          FontWeight.bold,
                        ),
                      ),

                      const SizedBox(
                        height: 8,
                      ),

                      Text(
                        'OTP sent to',
                        style: TextStyle(
                          color:
                          Colors.grey.shade600,
                        ),
                      ),

                      const SizedBox(
                        height: 4,
                      ),

                      Text(
                        widget.phoneNumber,
                        style:
                        const TextStyle(
                          fontWeight:
                          FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),

                      const SizedBox(
                        height: 14,
                      ),

                      Text(
                        _status,
                        textAlign:
                        TextAlign.center,
                        style:
                        TextStyle(
                          color:
                          _status ==
                              'Login successful ✓'
                              ? Colors.green
                              : Colors.grey.shade700,
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),

                      const SizedBox(
                        height: 26,
                      ),

                      // =================================================
                      // OTP
                      // =================================================

                      TextField(
                        controller:
                        _otpController,
                        enabled:
                        !_loading,
                        keyboardType:
                        TextInputType.number,
                        maxLength: 4,
                        textAlign:
                        TextAlign.center,
                        autofocus: true,
                        style:
                        const TextStyle(
                          fontSize: 25,
                          letterSpacing: 8,
                          fontWeight:
                          FontWeight.bold,
                        ),
                        decoration:
                        InputDecoration(
                          labelText:
                          'Enter 4-digit OTP',
                          hintText:
                          '••••',
                          counterText: '',
                          prefixIcon:
                          const Icon(
                            Icons.lock_outline,
                          ),
                          border:
                          OutlineInputBorder(
                            borderRadius:
                            BorderRadius.circular(
                              14,
                            ),
                          ),
                        ),
                        onSubmitted: (_) {
                          _verifyOtp();
                        },
                      ),

                      const SizedBox(
                        height: 18,
                      ),

                      // =================================================
                      // VERIFY BUTTON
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
                              : _verifyOtp,
                          icon: _loading
                              ? const SizedBox(
                            width: 20,
                            height: 20,
                            child:
                            CircularProgressIndicator(
                              strokeWidth:
                              2,
                            ),
                          )
                              : const Icon(
                            Icons
                                .verified_user_outlined,
                          ),
                          label: Text(
                            _loading
                                ? 'VERIFYING...'
                                : 'VERIFY OTP',
                            style:
                            const TextStyle(
                              fontSize: 16,
                              fontWeight:
                              FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(
                        height: 12,
                      ),

                      // =================================================
                      // RESEND
                      // =================================================

                      TextButton.icon(
                        onPressed:
                        _loading
                            ? null
                            : _resendOtp,
                        icon:
                        const Icon(
                          Icons.refresh,
                        ),
                        label:
                        const Text(
                          'RESEND OTP',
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