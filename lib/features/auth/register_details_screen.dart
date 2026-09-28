import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../models/staff.dart';
import '../../providers/staff_provider.dart';
import '../../repositories/staff_repository.dart';
import '../../services/auth_service.dart';

class RegisterDetailsScreen extends StatefulWidget {
  final String verificationId;
  final String phoneNumber;
  final User? firebaseUser;

  const RegisterDetailsScreen({
    super.key,
    required this.verificationId,
    required this.phoneNumber,
    this.firebaseUser,
  });

  @override
  State<RegisterDetailsScreen> createState() =>
      _RegisterDetailsScreenState();
}

class _RegisterDetailsScreenState
    extends State<RegisterDetailsScreen> {
  final _formKey = GlobalKey<FormState>();

  final _otpController = TextEditingController();
  final _shopNameController = TextEditingController();
  final _usernameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  final StaffRepository _staffRepository = StaffRepository();

  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _loading = false;

  String _usernameEmail(String username) {
    final cleanUsername = username.trim().toLowerCase();
    return '$cleanUsername@lucknowifashion.app';
  }

  // --------------------------------------------------
  // VERIFY OTP
  // --------------------------------------------------

  Future<User?> _verifyOtp() async {
    if (widget.firebaseUser != null) {
      return widget.firebaseUser;
    }

    final otp = _otpController.text.trim();

    if (otp.length != 6) {
      throw Exception(
        'Please enter a valid 6-digit OTP.',
      );
    }

    final userCredential =
    await AuthService.instance.verifyOtp(
      otp: otp,
      verificationId: widget.verificationId,
    );

    return userCredential.user;
  }

  // --------------------------------------------------
  // ENSURE FIREBASE EMAIL/PASSWORD LOGIN
  //
  // Existing phone account:
  //   - If password provider exists -> update password
  //   - If password provider does not exist -> link it
  // --------------------------------------------------

  Future<User> _ensureFirebasePassword({
    required User user,
    required String username,
    required String password,
  }) async {
    final email = _usernameEmail(username);

    final hasPasswordProvider = user.providerData.any(
          (provider) => provider.providerId == 'password',
    );

    try {
      // ------------------------------------------------
      // PASSWORD PROVIDER ALREADY EXISTS
      // ------------------------------------------------

      if (hasPasswordProvider) {
        await user.updatePassword(password);

        // Refresh Firebase user information.
        await user.reload();

        return FirebaseAuth.instance.currentUser ?? user;
      }

      // ------------------------------------------------
      // PASSWORD PROVIDER DOES NOT EXIST
      // LINK EMAIL/PASSWORD
      // ------------------------------------------------

      final credential = EmailAuthProvider.credential(
        email: email,
        password: password,
      );

      final linkedUser =
      await user.linkWithCredential(credential);

      return linkedUser.user ?? user;
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') {
        throw Exception(
          'This username is already connected to another Firebase account.',
        );
      }

      if (e.code == 'provider-already-linked') {
        // Provider became linked during the operation.
        await user.reload();

        return FirebaseAuth.instance.currentUser ?? user;
      }

      if (e.code == 'requires-recent-login') {
        throw Exception(
          'Please verify your mobile number again and try once more.',
        );
      }

      throw Exception(
        e.message ?? 'Unable to setup Firebase password login.',
      );
    }
  }

  // --------------------------------------------------
  // CREATE LOCAL OWNER
  // --------------------------------------------------

  Future<void> _createLocalOwner({
    required User user,
    required String username,
    required String password,
    required String phoneNumber,
  }) async {
    final existingStaff =
    await _staffRepository.getByUsername(username);

    if (existingStaff != null) {
      // If local staff already exists but Firebase UID is
      // missing, link it.
      if (existingStaff.firebaseUid != user.uid ||
          existingStaff.phoneNumber != phoneNumber) {
        await _staffRepository.linkFirebaseAccount(
          staffId: existingStaff.id!,
          phoneNumber: phoneNumber,
          firebaseUid: user.uid,
        );
      }

      return;
    }

    final existingPhone =
    await _staffRepository.getByPhoneNumber(phoneNumber);

    if (existingPhone != null) {
      if (existingPhone.firebaseUid != user.uid) {
        await _staffRepository.linkFirebaseAccount(
          staffId: existingPhone.id!,
          phoneNumber: phoneNumber,
          firebaseUid: user.uid,
        );
      }

      return;
    }

    final now = DateTime.now().toIso8601String();

    final owner = Staff(
      name: _shopNameController.text.trim(),
      username: username,
      password: password,
      role: 'Admin',
      isActive: true,
      createdAt: now,
      phoneNumber: phoneNumber,
      firebaseUid: user.uid,
    );

    await _staffRepository.insert(owner);
  }

  // --------------------------------------------------
  // FINISH LOCAL LOGIN
  // --------------------------------------------------

  Future<void> _finishLogin(
      User user,
      String username,
      String password,
      ) async {
    final staffProvider =
    context.read<StaffProvider>();

    final localLogin =
    await staffProvider.login(
      username,
      password,
    );

    if (!localLogin) {
      throw Exception(
        'Account created, but local POS login could not be completed.',
      );
    }
  }

  // --------------------------------------------------
  // CREATE ACCOUNT
  // --------------------------------------------------

  Future<void> _createAccount() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_passwordController.text !=
        _confirmPasswordController.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Passwords do not match.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _loading = true;
    });

    try {
      // ------------------------------------------------
      // VERIFY MOBILE
      // ------------------------------------------------

      final verifiedUser = await _verifyOtp();

      if (verifiedUser == null) {
        throw Exception(
          'Unable to verify mobile number.',
        );
      }

      User user = verifiedUser;

      final username =
      _usernameController.text.trim().toLowerCase();

      final password =
          _passwordController.text;

      final shopName =
      _shopNameController.text.trim();

      final phoneNumber =
      widget.phoneNumber.trim();

      final firestore =
          FirebaseFirestore.instance;

      // --------------------------------------------------
      // CHECK EXISTING FIREBASE USER
      // --------------------------------------------------

      final existingUserSnapshot =
      await firestore
          .collection('users')
          .doc(user.uid)
          .get();

      if (existingUserSnapshot.exists) {
        // ----------------------------------------------
        // EXISTING ACCOUNT
        // ----------------------------------------------

        final existingData =
        existingUserSnapshot.data();

        if (existingData == null) {
          throw Exception(
            'Existing account data is incomplete.',
          );
        }

        final existingShopId =
            existingData['shopId']?.toString() ?? '';

        final existingUsername =
            existingData['username']?.toString() ?? '';

        if (existingShopId.isEmpty) {
          throw Exception(
            'Existing account does not have a shop linked.',
          );
        }

        if (existingUsername.isEmpty) {
          throw Exception(
            'Existing account does not have a username.',
          );
        }

        // ----------------------------------------------
        // USE EXISTING USERNAME
        // ----------------------------------------------

        final loginUsername =
        existingUsername.trim().toLowerCase();

        // ----------------------------------------------
        // IMPORTANT:
        // CREATE / UPDATE FIREBASE PASSWORD
        // ----------------------------------------------

        user = await _ensureFirebasePassword(
          user: user,
          username: loginUsername,
          password: password,
        );

        // ----------------------------------------------
        // CREATE / LINK LOCAL OWNER
        // ----------------------------------------------

        await _createLocalOwner(
          user: user,
          username: loginUsername,
          password: password,
          phoneNumber: phoneNumber,
        );

        // ----------------------------------------------
        // LOGIN LOCAL POS
        // ----------------------------------------------

        await _finishLogin(
          user,
          loginUsername,
          password,
        );

        if (!mounted) return;

        setState(() {
          _loading = false;
        });

        Navigator.popUntil(
          context,
              (route) => route.isFirst,
        );

        return;
      }

      // --------------------------------------------------
      // NEW ACCOUNT
      // --------------------------------------------------

      final email =
      _usernameEmail(username);

      // --------------------------------------------------
      // CHECK PASSWORD PROVIDER
      // --------------------------------------------------

      final hasPasswordProvider =
      user.providerData.any(
            (provider) =>
        provider.providerId == 'password',
      );

      // --------------------------------------------------
      // LINK EMAIL/PASSWORD
      // --------------------------------------------------

      if (!hasPasswordProvider) {
        try {
          final credential =
          EmailAuthProvider.credential(
            email: email,
            password: password,
          );

          final linkedUser =
          await user.linkWithCredential(
            credential,
          );

          user =
              linkedUser.user ?? user;
        } on FirebaseAuthException catch (e) {
          if (e.code ==
              'email-already-in-use') {
            throw Exception(
              'This username is already in use. Please choose another username.',
            );
          }

          if (e.code ==
              'provider-already-linked') {
            // Already linked. Continue.
          } else {
            rethrow;
          }
        }
      }

      // --------------------------------------------------
      // CREATE SHOP
      // --------------------------------------------------

      final shopDocument =
      firestore.collection('shops').doc();

      final shopId =
          shopDocument.id;

      final now =
      FieldValue.serverTimestamp();

      await shopDocument.set({
        'shopId': shopId,
        'shopName': shopName,
        'ownerUid': user.uid,
        'ownerPhone': phoneNumber,
        'createdAt': now,
        'updatedAt': now,
        'isActive': true,
      });

      // --------------------------------------------------
      // CREATE USER
      // --------------------------------------------------

      await firestore
          .collection('users')
          .doc(user.uid)
          .set({
        'uid': user.uid,
        'shopId': shopId,
        'username': username,
        'phoneNumber': phoneNumber,
        'role': 'Owner',
        'isActive': true,
        'createdAt': now,
        'updatedAt': now,
      });

      // --------------------------------------------------
      // CREATE GENERAL SETTINGS
      // --------------------------------------------------

      await firestore
          .collection('shops')
          .doc(shopId)
          .collection('settings')
          .doc('general')
          .set({
        'shopName': shopName,
        'shopMobile': phoneNumber,
        'createdAt': now,
        'updatedAt': now,
      });

      // --------------------------------------------------
      // CREATE LOCAL SQLITE OWNER
      // --------------------------------------------------

      await _createLocalOwner(
        user: user,
        username: username,
        password: password,
        phoneNumber: phoneNumber,
      );

      // --------------------------------------------------
      // LOGIN LOCAL OWNER
      // --------------------------------------------------

      await _finishLogin(
        user,
        username,
        password,
      );

      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      // --------------------------------------------------
      // ACCOUNT CREATED DIALOG
      // --------------------------------------------------

      await showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(
                  Icons.check_circle,
                  color: Colors.green,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Account Created'),
                ),
              ],
            ),
            content: const Text(
              'Your Lucknowi Fashion POS account has been created successfully.',
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('Continue'),
              ),
            ],
          );
        },
      );

      if (!mounted) return;

      Navigator.popUntil(
        context,
            (route) => route.isFirst,
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Account creation failed: $e',
          ),
          backgroundColor: Colors.red,
          duration:
          const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  void dispose() {
    _otpController.dispose();
    _shopNameController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isMobileVerified =
        widget.firebaseUser != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Complete Registration',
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
                maxWidth: 500,
              ),
              child: Card(
                elevation: 4,
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(22),
                ),
                child: Padding(
                  padding:
                  const EdgeInsets.all(26),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      children: [
                        Container(
                          width: 78,
                          height: 78,
                          decoration:
                          const BoxDecoration(
                            color:
                            Color(0xFFE9E7F5),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.storefront,
                            size: 42,
                            color:
                            Color(0xFF555A9D),
                          ),
                        ),

                        const SizedBox(
                          height: 18,
                        ),

                        const Text(
                          'Create Your Shop Account',
                          textAlign:
                          TextAlign.center,
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight:
                            FontWeight.bold,
                          ),
                        ),

                        const SizedBox(
                          height: 8,
                        ),

                        Text(
                          'Mobile: ${widget.phoneNumber}',
                          style:
                          const TextStyle(
                            color:
                            Colors.green,
                            fontWeight:
                            FontWeight.w600,
                          ),
                        ),

                        const SizedBox(
                          height: 24,
                        ),

                        if (!isMobileVerified)
                          TextFormField(
                            controller:
                            _otpController,
                            keyboardType:
                            TextInputType.number,
                            maxLength: 6,
                            decoration:
                            const InputDecoration(
                              labelText: 'OTP',
                              hintText:
                              'Enter 6-digit OTP',
                              prefixIcon:
                              Icon(
                                Icons.lock_clock,
                              ),
                              border:
                              OutlineInputBorder(),
                              counterText: '',
                            ),
                            validator:
                                (value) {
                              final otp =
                                  value?.trim() ??
                                      '';

                              if (otp.length !=
                                  6) {
                                return 'Enter valid 6-digit OTP';
                              }

                              return null;
                            },
                          )
                        else
                          Container(
                            width:
                            double.infinity,
                            padding:
                            const EdgeInsets.all(
                              13,
                            ),
                            decoration:
                            BoxDecoration(
                              color: Colors.green
                                  .withValues(
                                alpha: 0.10,
                              ),
                              borderRadius:
                              BorderRadius
                                  .circular(10),
                            ),
                            child: const Row(
                              children: [
                                Icon(
                                  Icons.verified,
                                  color:
                                  Colors.green,
                                ),
                                SizedBox(
                                  width: 8,
                                ),
                                Text(
                                  'Mobile Verified',
                                  style:
                                  TextStyle(
                                    color:
                                    Colors.green,
                                    fontWeight:
                                    FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),

                        const SizedBox(
                          height: 18,
                        ),

                        TextFormField(
                          controller:
                          _shopNameController,
                          textInputAction:
                          TextInputAction.next,
                          decoration:
                          const InputDecoration(
                            labelText:
                            'Shop Name',
                            hintText:
                            'Lucknowi Fashion',
                            prefixIcon:
                            Icon(Icons.store),
                            border:
                            OutlineInputBorder(),
                          ),
                          validator:
                              (value) {
                            if (value == null ||
                                value
                                    .trim()
                                    .isEmpty) {
                              return 'Please enter shop name';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(
                          height: 15,
                        ),

                        TextFormField(
                          controller:
                          _usernameController,
                          textInputAction:
                          TextInputAction.next,
                          decoration:
                          const InputDecoration(
                            labelText:
                            'Username',
                            hintText:
                            'yourshop',
                            prefixIcon:
                            Icon(
                              Icons.account_circle,
                            ),
                            border:
                            OutlineInputBorder(),
                          ),
                          validator:
                              (value) {
                            final username =
                                value?.trim() ??
                                    '';

                            if (username
                                .isEmpty) {
                              return 'Please enter username';
                            }

                            if (username.length <
                                4) {
                              return 'Username must be at least 4 characters';
                            }

                            if (!RegExp(
                              r'^[a-zA-Z0-9._]+$',
                            ).hasMatch(
                              username,
                            )) {
                              return 'Only letters, numbers, . and _ allowed';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(
                          height: 15,
                        ),

                        TextFormField(
                          controller:
                          _passwordController,
                          obscureText:
                          _obscurePassword,
                          decoration:
                          InputDecoration(
                            labelText:
                            'Password',
                            hintText:
                            'Minimum 6 characters',
                            prefixIcon:
                            const Icon(
                              Icons.lock,
                            ),
                            suffixIcon:
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _obscurePassword =
                                  !_obscurePassword;
                                });
                              },
                              icon: Icon(
                                _obscurePassword
                                    ? Icons
                                    .visibility_off
                                    : Icons
                                    .visibility,
                              ),
                            ),
                            border:
                            const OutlineInputBorder(),
                          ),
                          validator:
                              (value) {
                            if (value == null ||
                                value.isEmpty) {
                              return 'Please enter password';
                            }

                            if (value.length <
                                6) {
                              return 'Password must be at least 6 characters';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(
                          height: 15,
                        ),

                        TextFormField(
                          controller:
                          _confirmPasswordController,
                          obscureText:
                          _obscureConfirmPassword,
                          decoration:
                          InputDecoration(
                            labelText:
                            'Confirm Password',
                            prefixIcon:
                            const Icon(
                              Icons.lock_outline,
                            ),
                            suffixIcon:
                            IconButton(
                              onPressed: () {
                                setState(() {
                                  _obscureConfirmPassword =
                                  !_obscureConfirmPassword;
                                });
                              },
                              icon: Icon(
                                _obscureConfirmPassword
                                    ? Icons
                                    .visibility_off
                                    : Icons
                                    .visibility,
                              ),
                            ),
                            border:
                            const OutlineInputBorder(),
                          ),
                          validator:
                              (value) {
                            if (value == null ||
                                value.isEmpty) {
                              return 'Please confirm password';
                            }

                            return null;
                          },
                        ),

                        const SizedBox(
                          height: 26,
                        ),

                        SizedBox(
                          width:
                          double.infinity,
                          height: 52,
                          child:
                          ElevatedButton.icon(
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
                                strokeWidth:
                                2,
                                color:
                                Colors.white,
                              ),
                            )
                                : const Icon(
                              Icons
                                  .check_circle,
                            ),
                            label: Text(
                              _loading
                                  ? 'Creating Account...'
                                  : 'Create Account',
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
                          height: 16,
                        ),

                        const Text(
                          'Your shop account is securely connected with your mobile number.',
                          textAlign:
                          TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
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
      ),
    );
  }
}