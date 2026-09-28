class ShopContextService {
  ShopContextService._();

  static final ShopContextService instance =
  ShopContextService._();

  String? _shopId;

  String? get shopId => _shopId;

  bool get hasShop => _shopId != null && _shopId!.isNotEmpty;

  void setShop(String shopId) {
    if (shopId.trim().isEmpty) {
      throw ArgumentError('Shop ID cannot be empty');
    }

    _shopId = shopId.trim();
  }

  void clear() {
    _shopId = null;
  }

  String requireShopId() {
    final id = _shopId;

    if (id == null || id.isEmpty) {
      throw StateError(
        'No shop is currently logged in.',
      );
    }

    return id;
  }
}