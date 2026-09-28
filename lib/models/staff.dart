class Staff {
  final int? id;
  final String? shopId;

  final String name;
  final String username;
  final String password;
  final String role;
  final bool isActive;
  final String createdAt;

  // Firebase / OTP fields
  final String? phoneNumber;
  final String? firebaseUid;

  Staff({
    this.id,
    this.shopId,
    required this.name,
    required this.username,
    required this.password,
    required this.role,
    this.isActive = true,
    required this.createdAt,
    this.phoneNumber,
    this.firebaseUid,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'username': username,
      'password': password,
      'role': role,
      'isActive': isActive ? 1 : 0,
      'createdAt': createdAt,
      'phoneNumber': phoneNumber,
      'firebaseUid': firebaseUid,
    };
  }

  factory Staff.fromMap(Map<String, dynamic> map) {
    return Staff(
      id: map['id'] is num
          ? (map['id'] as num).toInt()
          : int.tryParse(
        map['id']?.toString() ?? '',
      ),
      shopId: map['shopId']?.toString(),
      name: map['name']?.toString() ?? '',
      username: map['username']?.toString() ?? '',
      password: map['password']?.toString() ?? '',
      role: map['role']?.toString() ?? 'Staff',
      isActive: map['isActive'] == 1 ||
          map['isActive'] == true,
      createdAt: map['createdAt']?.toString() ?? '',
      phoneNumber: map['phoneNumber']?.toString(),
      firebaseUid: map['firebaseUid']?.toString(),
    );
  }

  Staff copyWith({
    int? id,
    String? shopId,
    String? name,
    String? username,
    String? password,
    String? role,
    bool? isActive,
    String? createdAt,
    String? phoneNumber,
    String? firebaseUid,
  }) {
    return Staff(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      username: username ?? this.username,
      password: password ?? this.password,
      role: role ?? this.role,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      firebaseUid: firebaseUid ?? this.firebaseUid,
    );
  }
}