class ProfileModel {
  final String id;
  final String role; // 'buyer' atau 'seller'
  final String fullName;
  final String phoneWhatsapp;
  final String? avatarUrl;
  final DateTime createdAt;

  ProfileModel({
    required this.id,
    required this.role,
    required this.fullName,
    required this.phoneWhatsapp,
    this.avatarUrl,
    required this.createdAt,
  });

  bool get isSeller => role == 'seller';
  bool get isBuyer => role == 'buyer';

  factory ProfileModel.fromJson(Map<String, dynamic> json) {
    return ProfileModel(
      id: json['id'] as String,
      role: json['role'] as String? ?? 'buyer',
      fullName: json['full_name'] as String? ?? 'Pengguna',
      phoneWhatsapp: json['phone_whatsapp'] as String? ?? '-',
      avatarUrl: json['avatar_url'] as String?,
      createdAt: json['created_at'] != null 
          ? DateTime.parse(json['created_at'] as String) 
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'role': role,
      'full_name': fullName,
      'phone_whatsapp': phoneWhatsapp,
      'avatar_url': avatarUrl,
    };
  }
}
