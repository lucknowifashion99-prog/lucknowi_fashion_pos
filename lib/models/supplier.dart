class Supplier {
  final int? id;
  final String? shopId;
  final String name;
  final String phone;
  final String? email;
  final String? address;
  final String createdAt;

  Supplier({
    this.id,
    this.shopId,
    required this.name,
    required this.phone,
    this.email,
    this.address,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'phone': phone,
      'email': email,
      'address': address,
      'createdAt': createdAt,
    };
  }

  factory Supplier.fromMap(Map<String, dynamic> map) {
    return Supplier(
      id: map['id'],
      shopId: map['shopId']?.toString(),
      name: map['name']?.toString() ?? '',
      phone: map['phone']?.toString() ?? '',
      email: map['email']?.toString(),
      address: map['address']?.toString(),
      createdAt:
      map['createdAt']?.toString() ?? '',
    );
  }

  Supplier copyWith({
    int? id,
    String? shopId,
    String? name,
    String? phone,
    String? email,
    String? address,
    String? createdAt,
  }) {
    return Supplier(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      address: address ?? this.address,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}