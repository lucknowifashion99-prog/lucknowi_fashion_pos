class SizeModel {
  final int? id;
  final String? shopId;
  final String name;
  final String createdAt;

  SizeModel({
    this.id,
    this.shopId,
    required this.name,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'createdAt': createdAt,
    };
  }

  factory SizeModel.fromMap(Map<String, dynamic> map) {
    return SizeModel(
      id: map['id'] as int?,
      shopId: map['shopId']?.toString(),
      name: map['name']?.toString() ?? '',
      createdAt: map['createdAt']?.toString() ?? '',
    );
  }

  SizeModel copyWith({
    int? id,
    String? shopId,
    String? name,
    String? createdAt,
  }) {
    return SizeModel(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}