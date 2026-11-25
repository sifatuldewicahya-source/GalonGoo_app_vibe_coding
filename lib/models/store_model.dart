class StoreModel {
  final String id;
  final String sellerId;
  final String name;
  final String address;
  final double latitude;
  final double longitude;
  final double deliveryRadiusKm;
  final double flatDeliveryFee;
  final bool isOpen;
  final String phoneWhatsapp;
  final double? distanceKm;
  final int activeQueueCount;

  StoreModel({
    required this.id,
    required this.sellerId,
    required this.name,
    required this.address,
    required this.latitude,
    required this.longitude,
    required this.deliveryRadiusKm,
    required this.flatDeliveryFee,
    required this.isOpen,
    required this.phoneWhatsapp,
    this.distanceKm,
    this.activeQueueCount = 0,
  });

  factory StoreModel.fromJson(Map<String, dynamic> json) {
    return StoreModel(
      id: json['id'] as String,
      sellerId: json['seller_id'] as String? ?? '',
      name: json['name'] as String? ?? 'Depot Air',
      address: json['address'] as String? ?? '',
      latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
      longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
      deliveryRadiusKm: (json['delivery_radius_km'] as num?)?.toDouble() ?? 3.0,
      flatDeliveryFee: (json['flat_delivery_fee'] as num?)?.toDouble() ?? 5000.0,
      isOpen: json['is_open'] as bool? ?? true,
      phoneWhatsapp: json['phone_whatsapp'] as String? ?? '',
      distanceKm: (json['distance_km'] as num?)?.toDouble(),
      activeQueueCount: (json['active_queue_count'] as num?)?.toInt() ?? 0,
    );
  }
}
