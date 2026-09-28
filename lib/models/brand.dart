class Brand {
  final int? id;
  final String? shopId;
  final String name;
  final String createdAt;
  final String? cloudId;

  Brand({
    this.id,
    this.shopId,
    required this.name,
    required this.createdAt,
    this.cloudId,
  });

  // =========================================================
  // TO MAP
  // =========================================================

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'createdAt': createdAt,
      'cloudId': cloudId,
    };
  }

  // =========================================================
  // FROM MAP
  // =========================================================

  factory Brand.fromMap(Map<String, dynamic> map) {
    return Brand(
      id: map['id'] as int?,
      shopId: map['shopId']?.toString(),
      name: map['name']?.toString() ?? '',
      createdAt:
      map['createdAt']?.toString() ?? '',
      cloudId: map['cloudId']?.toString(),
    );
  }

  // =========================================================
  // COPY WITH
  // =========================================================

  Brand copyWith({
    int? id,
    String? shopId,
    String? name,
    String? createdAt,
    String? cloudId,
  }) {
    return Brand(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      cloudId: cloudId ?? this.cloudId,
    );
  }
}