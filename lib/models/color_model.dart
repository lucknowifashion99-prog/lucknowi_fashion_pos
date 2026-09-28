class ColorModel {
  final int? id;
  final String? shopId;
  final String name;
  final String? code;
  final String createdAt;

  ColorModel({
    this.id,
    this.shopId,
    required this.name,
    this.code,
    required this.createdAt,
  });

  // =========================================================
  // TO MAP
  // =========================================================

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'name': name,
      'code': code,
      'createdAt': createdAt,
    };
  }

  // =========================================================
  // FROM MAP
  // =========================================================

  factory ColorModel.fromMap(
      Map<String, dynamic> map,
      ) {
    return ColorModel(
      id: map['id'] as int?,
      shopId: map['shopId']?.toString(),
      name: map['name']?.toString() ?? '',
      code: map['code']?.toString(),
      createdAt:
      map['createdAt']?.toString() ?? '',
    );
  }

  // =========================================================
  // COPY WITH
  // =========================================================

  ColorModel copyWith({
    int? id,
    String? shopId,
    String? name,
    String? code,
    String? createdAt,
  }) {
    return ColorModel(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      name: name ?? this.name,
      code: code ?? this.code,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}