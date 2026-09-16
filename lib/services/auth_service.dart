import 'package:firebase_auth/firebase_auth.dart';

class AuthService {
  AuthService._();

  static final AuthService instance = AuthService._();

  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? _verificationId;

  User? get currentUser => _auth.currentUser;

  bool get isLoggedIn => _auth.currentUser != null;

  Future<void> sendOtp({
    required String phoneNumber,
    required Function(String verificationId) onCodeSent,
    required Function(String message) onError,
    required Function(PhoneAuthCredential credential) onAutoVerified,
  }) async {
    try {
      await _auth.verifyPhoneNumber(
        phoneNumber: phoneNumber,

        verificationCompleted: (PhoneAuthCredential credential) async {
          onAutoVerified(credential);
        },

        verificationFailed: (FirebaseAuthException e) {
          onError(
            e.message ?? 'Phone verification failed.',
          );
        },

        codeSent: (String verificationId, int? resendToken) {
          _verificationId = verificationId;
          onCodeSent(verificationId);
        },

        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } catch (e) {
      onError(e.toString());
    }
  }

  Future<UserCredential> verifyOtp({
    required String otp,
    String? verificationId,
  }) async {
    final id = verificationId ?? _verificationId;

    if (id == null || id.isEmpty) {
      throw Exception('Verification session expired. Please send OTP again.');
    }

    final credential = PhoneAuthProvider.credential(
      verificationId: id,
      smsCode: otp,
    );

    return await _auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    await _auth.signOut();
  }
}