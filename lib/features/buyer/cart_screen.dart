import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/supabase_service.dart';
import '../../models/store_model.dart';
import '../../models/product_model.dart';
import 'order_tracking_screen.dart';

class CartItem {
  final StoreModel store;
  final ProductModel product;
  final String variantType; // 'refill' atau 'new_unit'
  int quantity;
  final double unitPrice;

  CartItem({
    required this.store,
    required this.product,
    required this.variantType,
    required this.quantity,
    required this.unitPrice,
  });

  double get subtotal => unitPrice * quantity;
}

class CartState {
  static final List<CartItem> items = [];

  static void addItem({
    required StoreModel store,
    required ProductModel product,
    required String variantType,
    required int quantity,
    required double unitPrice,
  }) {
    final existingIndex = items.indexWhere(
      (item) =>
          item.product.id == product.id && item.variantType == variantType,
    );

    if (existingIndex >= 0) {
      items[existingIndex].quantity += quantity;
    } else {
      items.add(
        CartItem(
          store: store,
          product: product,
          variantType: variantType,
          quantity: quantity,
          unitPrice: unitPrice,
        ),
      );
    }
  }

  static void removeItem(int index) {
    items.removeAt(index);
  }

  static void clear() {
    items.clear();
  }

  // Kelompokkan item berdasarkan store_id untuk split order
  static Map<String, List<CartItem>> get groupedByStore {
    final Map<String, List<CartItem>> map = {};
    for (var item in items) {
      map.putIfAbsent(item.store.id, () => []).add(item);
    }
    return map;
  }
}

class CartScreen extends StatefulWidget {
  const CartScreen({super.key});

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _addressController = TextEditingController(text: 'Jl. Merdeka No. 45, Kos Melati');
  final _notesController = TextEditingController();
  final LatLng _deliveryLocation = const LatLng(-6.2088, 106.8456);
  bool _isCheckingOut = false;

  Future<void> _handleCheckout() async {
    final user = SupabaseService.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan login terlebih dahulu')),
      );
      return;
    }

    if (CartState.items.isEmpty) return;
    if (_addressController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Alamat pengiriman wajib diisi')),
      );
      return;
    }

    setState(() => _isCheckingOut = true);
    try {
      final grouped = CartState.groupedByStore;

      // Split Checkout: Eksekusi transaksi pesanan terpisah untuk tiap toko
      for (var entry in grouped.entries) {
        final storeItems = entry.value;
        final store = storeItems.first.store;

        final double subtotal = storeItems.fold(0.0, (sum, i) => sum + i.subtotal);
        final double deliveryFee = store.flatDeliveryFee;
        final double totalAmount = subtotal + deliveryFee;
        final String orderCode = 'GLN-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}';

        // 1. Insert ke tabel orders
        final orderRes = await SupabaseService.client.from('orders').insert({
          'buyer_id': user.id,
          'store_id': store.id,
          'order_code': orderCode,
          'delivery_address': _addressController.text.trim(),
          'delivery_notes': _notesController.text.trim().isNotEmpty
              ? _notesController.text.trim()
              : null,
          'delivery_location':
              'POINT(${_deliveryLocation.longitude} ${_deliveryLocation.latitude})',
          'distance_km': store.distanceKm ?? 1.5,
          'subtotal': subtotal,
          'delivery_fee': deliveryFee,
          'total_amount': totalAmount,
          'payment_method': 'cod',
          'status': 'pending',
        }).select().single();

        final String orderId = orderRes['id'];

        // 2. Insert item-item ke tabel order_items (terkunci harganya)
        final List<Map<String, dynamic>> itemsPayload = storeItems.map((item) {
          return {
            'order_id': orderId,
            'product_id': item.product.id,
            'product_name': item.product.name,
            'variant_type': item.variantType,
            'unit_price': item.unitPrice,
            'quantity': item.quantity,
            'subtotal': item.subtotal,
          };
        }).toList();

        await SupabaseService.client.from('order_items').insert(itemsPayload);
      }

      CartState.clear();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pesanan berhasil dibuat! Menunggu konfirmasi toko.'),
            backgroundColor: AppColors.success,
          ),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const OrderTrackingScreen()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal checkout: ${e.toString()}'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingOut = false);
    }
  }

  @override
  void dispose() {
    _addressController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final grouped = CartState.groupedByStore;

    double grandTotal = 0;
    grouped.forEach((_, list) {
      final sub = list.fold(0.0, (s, i) => s + i.subtotal);
      final fee = list.first.store.flatDeliveryFee;
      grandTotal += (sub + fee);
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang Belanja'),
        actions: [
          if (CartState.items.isNotEmpty)
            TextButton(
              onPressed: () {
                setState(() => CartState.clear());
              },
              child: const Text('Kosongkan', style: TextStyle(color: AppColors.error)),
            ),
        ],
      ),
      body: CartState.items.isEmpty
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.remove_shopping_cart_outlined, size: 64, color: AppColors.textMuted),
                  SizedBox(height: 12),
                  Text(
                    'Keranjang belanja Anda masih kosong',
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Alamat Pengiriman
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.location_on, color: AppColors.primary, size: 20),
                              SizedBox(width: 8),
                              Text(
                                'Alamat Pengiriman (COD)',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _addressController,
                            decoration: const InputDecoration(
                              hintText: 'Alamat lengkap / nama kos / nomor rumah',
                              isDense: true,
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextFormField(
                            controller: _notesController,
                            decoration: const InputDecoration(
                              hintText: 'Catatan pengantaran (misal: titip di pos satpam)',
                              isDense: true,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Grouped Items by Store
                  ...grouped.entries.map((entry) {
                    final store = entry.value.first.store;
                    final storeItems = entry.value;
                    final subtotal = storeItems.fold(0.0, (s, i) => s + i.subtotal);

                    return Card(
                      margin: const EdgeInsets.only(bottom: 16),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Icon(Icons.storefront, color: AppColors.secondary, size: 20),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    store.name,
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  ),
                                ),
                              ],
                            ),
                            const Divider(height: 20),
                            ...storeItems.map((item) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.product.name,
                                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                                          ),
                                          Text(
                                            '${item.variantType == 'refill' ? 'Tukar Galon' : 'Beli Baru'} • ${item.quantity}x @ Rp ${item.unitPrice.toInt()}',
                                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      'Rp ${item.subtotal.toInt()}',
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Ongkir Flat Toko:', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                                Text('Rp ${store.flatDeliveryFee.toInt()}', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text('Subtotal Depot:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                Text('Rp ${(subtotal + store.flatDeliveryFee).toInt()}', style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }),

                  // Ringkasan Pembayaran
                  Card(
                    color: AppColors.primaryLight.withOpacity(0.4),
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        children: [
                          const Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Metode Pembayaran:', style: TextStyle(fontWeight: FontWeight.w600)),
                              Text('Tunai / COD saat Sampai', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.primaryDark)),
                            ],
                          ),
                          const Divider(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('Total Pembayaran (Semua Depot):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                              Text(
                                'Rp ${grandTotal.toInt()}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: AppColors.primary),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Checkout Button
                  ElevatedButton(
                    onPressed: _isCheckingOut ? null : _handleCheckout,
                    child: _isCheckingOut
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : Text('Pesan Sekarang (Rp ${grandTotal.toInt()})'),
                  ),
                ],
              ),
            ),
    );
  }
}
