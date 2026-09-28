class Category {
  final int? id;
  final String? shopId;
  final String name;
  final String? image;
  final String createdAt;
  final String? cloudId;

  Category({
    this.id,
    this.shopId,
    required this.name,
    this.image,
    required this.createdAt,
    this.cloudId,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'image': image,
      'createdAt': createdAt,
      'cloudId': cloudId,
    };
  }

  factory Category.fromMap(
      Map<String, dynamic> map,
      ) {
    return Category(
      id: map['id'],
      shopId: map['shopId']?.toString(),
      name: map['name']?.toString() ?? '',
      image: map['image']?.toString(),
      createdAt:
      map['createdAt']?.toString() ?? '',
      cloudId: map['cloudId']?.toString(),
    );
  }

  Category copyWith({
    int? id,
    String? shopId,
    String? name,
    String? image,
    String? createdAt,
    String? cloudId,
  }) {
    return Category(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      image: image ?? this.image,
      createdAt: createdAt ?? this.createdAt,
      cloudId: cloudId ?? this.cloudId,
    );
  }
}