import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:sendotp_flutter_sdk/sendotp_flutter_sdk.dart';

class Msg91OtpTestScreen extends StatefulWidget {
  const Msg91OtpTestScreen({
    super.key,
  });

  @override
  State<Msg91OtpTestScreen> createState() =>
      _Msg91OtpTestScreenState();
}

class _Msg91OtpTestScreenState
    extends State<Msg91OtpTestScreen> {
  // =========================================================
  // MSG91 CONFIG
  // =========================================================

  static const String _widgetId =
      '36697a726132313137333439';

  static const String _widgetAuthToken =
      '575534TlqJ6AfhH6ab80a03P1';

  // Local Firebase Functions emulator.
  static const String _backendVerifyUrl =
      'http://127.0.0.1:5001/'
      'lucknowi-fashion-pos/'
      'asia-south1/'
      'verifyMsg91AccessToken';

  final TextEditingController _phoneController =
      TextEditingController();

  final TextEditingController _otpController =
      TextEditingController();

  String? _reqId;

  bool _sdkReady = false;
  bool _otpSent = false;
  bool _verified = false;
  bool _loading = false;

  String _status = 'Ready';

  @override
  void initState() {
    super.initState();
    _initializeMsg91();
  }

  Future<void> _initializeMsg91() async {
    if (_widgetId.startsWith('PASTE_') ||
        _widgetAuthToken.startsWith('PASTE_')) {
      setState(() {
        _status =
            'MSG91 Widget ID / Client Token set karo.';
      });
      return;
    }

    try {
      OTPWidget.initializeWidget(
        _widgetId,
        _widgetAuthToken,
      );

      if (!mounted) return;

      setState(() {
        _sdkReady = true;
        _status = 'MSG91 ready';
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _status = 'MSG91 initialization failed.';
      });

      _showMessage(
        'MSG91 initialization failed: $e',
        isError: true,
      );
    }
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  String _cleanPhone() {
    return _phoneController.text
        .replaceAll(RegExp(r'\D'), '')
        .trim();
  }

  Future<void> _sendOtp() async {
    if (!_sdkReady) {
      _showMessage(
        'MSG91 Widget pehle configure karo.',
        isError: true,
      );
      return;
    }

    final phone = _cleanPhone();

    if (phone.length != 10) {
      _showMessage(
        '10 digit mobile number enter karo.',
        isError: true,
      );
      return;
    }

    setState(() {
      _loading = true;
      _status = 'Sending OTP...';
    });

    try {
      final response = await OTPWidget.sendOTP({
        'identifier': '91$phone',
      });

      debugPrint('MSG91 sendOTP response: $response');

      // IMPORTANT:
      // MSG91 SDK returns Map<String, dynamic>?.
      // Convert null to an empty map before using [].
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

      // Some MSG91 configurations can return an
      // access-token immediately.
      final accessToken =
          data['access-token']?.toString().trim();

      if (accessToken != null &&
          accessToken.isNotEmpty) {
        await _verifyAccessTokenWithBackend(
          accessToken,
        );
        return;
      }

      final reqId =
          data['message']?.toString().trim();

      if (reqId == null || reqId.isEmpty) {
        throw Exception(
          'MSG91 ne reqId return nahi kiya.',
        );
      }

      if (!mounted) return;

      setState(() {
        _reqId = reqId;
        _otpSent = true;
        _verified = false;
        _status = 'OTP sent successfully';
      });

      _showMessage('OTP sent successfully.');
    } catch (e) {
      debugPrint('MSG91 send OTP error: $e');

      if (!mounted) return;

      setState(() {
        _status = 'OTP send failed';
      });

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

  Future<void> _verifyOtp() async {
    final reqId = _reqId?.trim();
    final otp = _otpController.text.trim();

    if (reqId == null || reqId.isEmpty) {
      _showMessage(
        'Pehle OTP send karo.',
        isError: true,
      );
      return;
    }

    if (otp.length != 4) {
      _showMessage(
        '4 digit OTP enter karo.',
        isError: true,
      );
      return;
    }

    setState(() {
      _loading = true;
      _status = 'Verifying OTP...';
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
          'MSG91 ne empty verify response diya.',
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

      // =====================================================
      // IMPORTANT:
      // MSG91 Flutter SDK is returning the JWT access token
      // inside the "message" field after successful OTP verify.
      // =====================================================

      String accessToken =
          data['access-token']?.toString().trim() ?? '';

      if (accessToken.isEmpty) {
        accessToken =
            data['message']?.toString().trim() ?? '';
      }

      if (accessToken.isEmpty) {
        throw Exception(
          'OTP verified but access-token nahi mila.',
        );
      }

      debugPrint(
        'MSG91 access token received successfully.',
      );

      await _verifyAccessTokenWithBackend(
        accessToken,
      );
    } catch (e) {
      debugPrint(
        'MSG91 verify OTP error: $e',
      );

      if (!mounted) return;

      setState(() {
        _status = 'OTP verification failed';
      });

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

  Future<void> _verifyAccessTokenWithBackend(
      String accessToken) async {
    setState(() {
      _status = 'Checking token with backend...';
    });

    final response = await http.post(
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
      'Backend token verification: '
      '${response.statusCode} ${response.body}',
    );

    Map<String, dynamic>? data;

    try {
      final decoded = jsonDecode(response.body);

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
            'Backend token verification failed.',
      );
    }

    if (!mounted) return;

    setState(() {
      _verified = true;
      _otpSent = true;
      _status = 'Mobile verified successfully';
    });

    _showMessage(
      'MSG91 OTP + Backend verification successful.',
    );
  }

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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('MSG91 OTP Test'),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: 500,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _verified
                      ? Icons.verified
                      : Icons.shield,
                  size: 70,
                  color: _verified
                      ? Colors.green
                      : Colors.deepPurple,
                ),
                const SizedBox(height: 18),
                Text(
                  _verified
                      ? 'Mobile Verified ✓'
                      : 'Mobile Verification',
                  style: const TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _status,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _verified
                        ? Colors.green
                        : Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 28),
                TextField(
                  controller: _phoneController,
                  enabled:
                      !_loading && !_verified,
                  keyboardType: TextInputType.phone,
                  maxLength: 10,
                  decoration: const InputDecoration(
                    labelText: 'Mobile Number',
                    hintText: '9876543210',
                    prefixText: '+91 ',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed:
                        (_loading || _verified)
                            ? null
                            : _sendOtp,
                    child: _loading
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child:
                                CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : Text(
                            _otpSent
                                ? 'RESEND OTP'
                                : 'SEND OTP',
                          ),
                  ),
                ),
                if (_otpSent &&
                    !_verified) ...[
                  const SizedBox(height: 22),
                  TextField(
                    controller: _otpController,
                    enabled: !_loading,
                    keyboardType:
                        TextInputType.number,
                    maxLength: 4,
                    decoration:
                        const InputDecoration(
                      labelText: 'OTP',
                      hintText: 'Enter 4 digit OTP',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: ElevatedButton(
                      onPressed:
                          _loading ? null : _verifyOtp,
                      child:
                          const Text('VERIFY OTP'),
                    ),
                  ),
                ],
                if (_verified) ...[
                  const SizedBox(height: 20),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      borderRadius:
                          BorderRadius.circular(14),
                      border: Border.all(
                        color: Colors.green,
                      ),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: Colors.green,
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'MSG91 verification and '
                            'Firebase backend token '
                            'verification passed.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}