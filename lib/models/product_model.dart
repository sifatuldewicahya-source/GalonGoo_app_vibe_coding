class ProductModel {
  final String id;
  final String storeId;
  final String name;
  final String brand;
  final String category; // 'branded_gallon', 'refill_water', 'accessories'
  final double refillPrice; // Harga tukar galon kosong
  final double fullUnitPrice; // Harga beli galon baru + isi
  final int stockQuantity;
  final int lowStockThreshold;
  final bool isActive;
  final String? imageUrl;

  ProductModel({
    required this.id,
    required this.storeId,
    required this.name,
    required this.brand,
    required this.category,
    required this.refillPrice,
    required this.fullUnitPrice,
    required this.stockQuantity,
    this.lowStockThreshold = 5,
    this.isActive = true,
    this.imageUrl,
  });

  bool get isLowStock => stockQuantity <= lowStockThreshold;
  bool get isOutOfStock => stockQuantity <= 0;

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    return ProductModel(
      id: json['id'] as String,
      storeId: json['store_id'] as String,
      name: json['name'] as String? ?? 'Produk Galon',
      brand: json['brand'] as String? ?? 'Umum',
      category: json['category'] as String? ?? 'branded_gallon',
      refillPrice: (json['refill_price'] as num?)?.toDouble() ?? 0.0,
      fullUnitPrice: (json['full_unit_price'] as num?)?.toDouble() ?? 0.0,
      stockQuantity: (json['stock_quantity'] as num?)?.toInt() ?? 0,
      lowStockThreshold: (json['low_stock_threshold'] as num?)?.toInt() ?? 5,
      isActive: json['is_active'] as bool? ?? true,
      imageUrl: json['image_url'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'store_id': storeId,
      'name': name,
      'brand': brand,
      'category': category,
      'refill_price': refillPrice,
      'full_unit_price': fullUnitPrice,
      'stock_quantity': stockQuantity,
      'low_stock_threshold': lowStockThreshold,
      'is_active': isActive,
      'image_url': imageUrl,
    };
  }
}
