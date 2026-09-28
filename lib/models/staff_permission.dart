class StaffPermission {
  final int? id;
  final String shopId;
  final int staffId;
  final String permission;
  final bool allowed;

  const StaffPermission({
    this.id,
    required this.shopId,
    required this.staffId,
    required this.permission,
    required this.allowed,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'shopId': shopId,
      'staffId': staffId,
      'permission': permission,
      'allowed': allowed ? 1 : 0,
    };
  }

  factory StaffPermission.fromMap(
      Map<String, dynamic> map,
      ) {
    return StaffPermission(
      id: map['id'] as int?,
      shopId: map['shopId']?.toString() ?? '',
      staffId: map['staffId'] as int,
      permission: map['permission']?.toString() ?? '',
      allowed: map['allowed'] == 1,
    );
  }

  StaffPermission copyWith({
    int? id,
    String? shopId,
    int? staffId,
    String? permission,
    bool? allowed,
  }) {
    return StaffPermission(
      id: id ?? this.id,
      shopId: shopId ?? this.shopId,
      staffId: staffId ?? this.staffId,
      permission: permission ?? this.permission,
      allowed: allowed ?? this.allowed,
    );
  }
}
class StaffPermissionType {
  StaffPermissionType._();

  static const String dashboard = 'Dashboard';
  static const String billing = 'Billing';
  static const String salesHistory = 'Sales History';
  static const String products = 'Products';
  static const String masterData = 'Master Data';
  static const String purchase = 'Purchase';
  static const String purchaseReturn = 'Purchase Return';
  static const String reports = 'Reports';
  static const String printer = 'Printer';
  static const String staffManagement = 'Staff Management';
  static const String settings = 'Settings';

  static const List<String> all = [
    dashboard,
    billing,
    salesHistory,
    products,
    masterData,
    purchase,
    purchaseReturn,
    reports,
    printer,
    staffManagement,
    settings,
  ];
}