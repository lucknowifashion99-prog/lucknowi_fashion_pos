import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../models/staff.dart';
import '../repositories/staff_repository.dart';

class StaffProvider extends ChangeNotifier {
  final StaffRepository _repository =
  StaffRepository();

  final FirebaseAuth _firebaseAuth =
      FirebaseAuth.instance;

  List<Staff> _staff = [];

  Staff? _loggedInStaff;

  bool _loading = false;

  // =========================================================
  // GETTERS
  // =========================================================

  List<Staff> get staff =>
      List.unmodifiable(_staff);

  Staff? get loggedInStaff =>
      _loggedInStaff;

  bool get loading => _loading;

  bool get isLoggedIn =>
      _loggedInStaff != null;

  bool get isAdmin =>
      _loggedInStaff?.role == 'Admin';

  bool get isStaff =>
      _loggedInStaff?.role == 'Staff';

  // =========================================================
  // LOAD STAFF
  // =========================================================

  Future<void> loadStaff() async {
    _loading = true;
    notifyListeners();

    try {
      _staff =
      await _repository.getAll();
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // =========================================================
  // GET STAFF BY USERNAME
  // =========================================================

  Future<Staff?> getStaffByUsername(
      String username,
      ) async {
    final cleanUsername =
    username.trim();

    if (cleanUsername.isEmpty) {
      return null;
    }

    return await _repository
        .getByUsername(cleanUsername);
  }

  // =========================================================
  // GET STAFF BY PHONE
  // =========================================================

  Future<Staff?> getStaffByPhone(
      String phoneNumber,
      ) async {
    final cleanPhone =
    phoneNumber.trim();

    if (cleanPhone.isEmpty) {
      return null;
    }

    return await _repository
        .getByPhoneNumber(cleanPhone);
  }

  // =========================================================
  // GET STAFF BY FIREBASE UID
  // =========================================================

  Future<Staff?> getStaffByFirebaseUid(
      String firebaseUid,
      ) async {
    final cleanUid =
    firebaseUid.trim();

    if (cleanUid.isEmpty) {
      return null;
    }

    return await _repository
        .getByFirebaseUid(cleanUid);
  }

  // =========================================================
  // EXISTING USERNAME / PASSWORD LOGIN
  // =========================================================

  Future<bool> login(
      String username,
      String password,
      ) async {
    final cleanUsername =
    username.trim();

    final cleanPassword =
    password.trim();

    if (cleanUsername.isEmpty ||
        cleanPassword.isEmpty) {
      return false;
    }

    final staff =
    await _repository.login(
      cleanUsername,
      cleanPassword,
    );

    if (staff == null) {
      return false;
    }

    _loggedInStaff = staff;

    notifyListeners();

    return true;
  }

  // =========================================================
  // FIREBASE OTP LOGIN
  // =========================================================

  Future<bool> loginWithFirebaseUser(
      User firebaseUser,
      ) async {
    final uid = firebaseUser.uid;

    final phone =
    firebaseUser.phoneNumber?.trim();

    // -------------------------------------------------------
    // FIRST: TRY FIREBASE UID
    // -------------------------------------------------------

    Staff? staff =
    await _repository
        .getByFirebaseUid(uid);

    // -------------------------------------------------------
    // SECOND: TRY PHONE NUMBER
    // -------------------------------------------------------

    if (staff == null &&
        phone != null &&
        phone.isNotEmpty) {
      staff =
      await _repository
          .getByPhoneNumber(phone);
    }

    // -------------------------------------------------------
    // NO STAFF ACCOUNT FOUND
    // -------------------------------------------------------

    if (staff == null) {
      return false;
    }

    // -------------------------------------------------------
    // INACTIVE STAFF
    // -------------------------------------------------------

    if (!staff.isActive) {
      return false;
    }

    // -------------------------------------------------------
    // LINK FIREBASE ACCOUNT
    // -------------------------------------------------------

    if (staff.firebaseUid != uid ||
        staff.phoneNumber != phone) {
      await _repository.linkFirebaseAccount(
        staffId: staff.id!,
        phoneNumber: phone ?? '',
        firebaseUid: uid,
      );

      staff = staff.copyWith(
        phoneNumber: phone,
        firebaseUid: uid,
      );
    }

    // -------------------------------------------------------
    // LOGIN SUCCESS
    // -------------------------------------------------------

    _loggedInStaff = staff;

    notifyListeners();

    return true;
  }

  // =========================================================
  // CURRENT FIREBASE USER
  // =========================================================

  User? get firebaseUser =>
      _firebaseAuth.currentUser;

  // =========================================================
  // LOGOUT
  // =========================================================

  Future<void> logout() async {
    _loggedInStaff = null;

    try {
      await _firebaseAuth.signOut();
    } catch (_) {
      // Local logout should still work
      // even if Firebase sign-out fails.
    }

    notifyListeners();
  }

  // =========================================================
  // ADD STAFF
  // =========================================================

  Future<void> addStaff(
      Staff staff,
      ) async {
    await _repository.insert(staff);
    await loadStaff();
  }

  // =========================================================
  // UPDATE STAFF
  // =========================================================

  Future<void> updateStaff(
      Staff staff,
      ) async {
    await _repository.update(staff);

    if (_loggedInStaff?.id == staff.id) {
      _loggedInStaff = staff;
    }

    await loadStaff();
  }

  // =========================================================
  // DELETE STAFF
  // =========================================================

  Future<void> deleteStaff(
      int id,
      ) async {
    await _repository.delete(id);

    if (_loggedInStaff?.id == id) {
      _loggedInStaff = null;
    }

    await loadStaff();
  }

  // =========================================================
  // ACTIVE / INACTIVE
  // =========================================================

  Future<void> setStaffActive(
      int id,
      bool active,
      ) async {
    await _repository.setActive(
      id,
      active,
    );

    if (_loggedInStaff?.id == id &&
        !active) {
      _loggedInStaff = null;
    }

    await loadStaff();
  }
}