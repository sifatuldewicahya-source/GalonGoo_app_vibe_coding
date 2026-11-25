class OrderItemModel {
  final String id;
  final String orderId;
  final String productId;
  final String productName;
  final String variantType; // 'refill' atau 'new_unit'
  final double unitPrice;
  final int quantity;
  final double subtotal;

  OrderItemModel({
    required this.id,
    required this.orderId,
    required this.productId,
    required this.productName,
    required this.variantType,
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
  });

  factory OrderItemModel.fromJson(Map<String, dynamic> json) {
    return OrderItemModel(
      id: json['id'] as String,
      orderId: json['order_id'] as String,
      productId: json['product_id'] as String,
      productName: json['product_name'] as String? ?? 'Item',
      variantType: json['variant_type'] as String? ?? 'refill',
      unitPrice: (json['unit_price'] as num?)?.toDouble() ?? 0.0,
      quantity: (json['quantity'] as num?)?.toInt() ?? 1,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class OrderModel {
  final String id;
  final String buyerId;
  final String storeId;
  final String orderCode;
  final String deliveryAddress;
  final String? deliveryNotes;
  final double distanceKm;
  final double subtotal;
  final double deliveryFee;
  final double totalAmount;
  final String paymentMethod;
  final String status; // 'pending', 'confirmed', 'preparing', 'delivering', 'completed', 'cancelled', 'rejected'
  final String? rejectionReason;
  final DateTime createdAt;
  final List<OrderItemModel> items;

  OrderModel({
    required this.id,
    required this.buyerId,
    required this.storeId,
    required this.orderCode,
    required this.deliveryAddress,
    this.deliveryNotes,
    required this.distanceKm,
    required this.subtotal,
    required this.deliveryFee,
    required this.totalAmount,
    this.paymentMethod = 'cod',
    required this.status,
    this.rejectionReason,
    required this.createdAt,
    this.items = const [],
  });

  bool get canBeCancelled => status == 'pending';

  factory OrderModel.fromJson(Map<String, dynamic> json, {List<OrderItemModel> items = const []}) {
    return OrderModel(
      id: json['id'] as String,
      buyerId: json['buyer_id'] as String,
      storeId: json['store_id'] as String,
      orderCode: json['order_code'] as String? ?? '-',
      deliveryAddress: json['delivery_address'] as String? ?? '',
      deliveryNotes: json['delivery_notes'] as String?,
      distanceKm: (json['distance_km'] as num?)?.toDouble() ?? 0.0,
      subtotal: (json['subtotal'] as num?)?.toDouble() ?? 0.0,
      deliveryFee: (json['delivery_fee'] as num?)?.toDouble() ?? 0.0,
      totalAmount: (json['total_amount'] as num?)?.toDouble() ?? 0.0,
      paymentMethod: json['payment_method'] as String? ?? 'cod',
      status: json['status'] as String? ?? 'pending',
      rejectionReason: json['rejection_reason'] as String?,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String) 
          : DateTime.now(),
      items: items,
    );
  }
}
