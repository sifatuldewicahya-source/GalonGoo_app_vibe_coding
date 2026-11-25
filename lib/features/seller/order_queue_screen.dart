import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_strings.dart';
import '../../core/services/supabase_service.dart';
import '../../models/order_model.dart';

class OrderQueueScreen extends StatefulWidget {
  final String storeId;

  const OrderQueueScreen({super.key, required this.storeId});

  @override
  State<OrderQueueScreen> createState() => _OrderQueueScreenState();
}

class _OrderQueueScreenState extends State<OrderQueueScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _updateOrderStatus(String orderId, String newStatus, {String? rejectionReason}) async {
    try {
      final Map<String, dynamic> payload = {'status': newStatus};
      if (rejectionReason != null) {
        payload['rejection_reason'] = rejectionReason;
      }

      await SupabaseService.client
          .from('orders')
          .update(payload)
          .eq('id', orderId);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status pesanan berhasil diubah menjadi: $newStatus'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal memperbarui status: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _showRejectDialog(OrderModel order) {
    String selectedReason = 'Stok galon saat ini sedang habis';
    final customReasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Tolak Pesanan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Pilih alasan penolakan untuk pembeli:', style: TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: selectedReason,
                isExpanded: true,
                items: const [
                  DropdownMenuItem(value: 'Stok galon saat ini sedang habis', child: Text('Stok galon habis')),
                  DropdownMenuItem(value: 'Depot sedang sangat ramai / antrean penuh', child: Text('Depot sangat ramai')),
                  DropdownMenuItem(value: 'Alamat pengantaran di luar jangkauan kurir', child: Text('Alamat di luar jangkauan')),
                  DropdownMenuItem(value: 'Lainnya', child: Text('Alasan lainnya...')),
                ],
                onChanged: (val) => setDialogState(() => selectedReason = val!),
              ),
              if (selectedReason == 'Lainnya') ...[
                const SizedBox(height: 10),
                TextField(
                  controller: customReasonController,
                  decoration: const InputDecoration(hintText: 'Tuliskan alasan penolakan...'),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
              onPressed: () {
                final reason = selectedReason == 'Lainnya'
                    ? customReasonController.text.trim()
                    : selectedReason;
                Navigator.pop(ctx);
                _updateOrderStatus(order.id, 'rejected', rejectionReason: reason);
              },
              child: const Text('Tolak Pesanan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderList(List<OrderModel> orders, String category) {
    List<OrderModel> filtered = [];
    if (category == 'new') {
      filtered = orders.where((o) => o.status == 'pending').toList();
    } else if (category == 'process') {
      filtered = orders.where((o) => ['confirmed', 'preparing'].contains(o.status)).toList();
    } else if (category == 'delivery') {
      filtered = orders.where((o) => o.status == 'delivering').toList();
    } else {
      filtered = orders.where((o) => ['completed', 'rejected', 'cancelled'].contains(o.status)).toList();
    }

    if (filtered.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 48, color: AppColors.textMuted),
            const SizedBox(height: 10),
            Text('Tidak ada pesanan di kategori ini', style: TextStyle(color: AppColors.textSecondary)),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: filtered.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final order = filtered[index];

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(order.orderCode, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    Text(
                      'Rp ${order.totalAmount.toInt()} (COD)',
                      style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Alamat: ${order.deliveryAddress}', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
                if (order.deliveryNotes != null) ...[
                  const SizedBox(height: 4),
                  Text('Catatan: ${order.deliveryNotes}', style: const TextStyle(fontSize: 12, fontStyle: FontStyle.italic, color: AppColors.textMuted)),
                ],
                const Divider(height: 20),

                // Tombol Aksi berdasarkan Tab Status
                if (category == 'new') ...[
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(foregroundColor: AppColors.error, side: const BorderSide(color: AppColors.error)),
                          onPressed: () => _showRejectDialog(order),
                          child: const Text('Tolak'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () => _updateOrderStatus(order.id, 'confirmed'),
                          child: const Text('Terima Pesanan'),
                        ),
                      ),
                    ],
                  ),
                ] else if (category == 'process') ...[
                  ElevatedButton(
                    onPressed: () => _updateOrderStatus(order.id, 'delivering'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.delivery_dining, size: 20),
                        SizedBox(width: 8),
                        Text('Mulai Antar ke Alamat'),
                      ],
                    ),
                  ),
                ] else if (category == 'delivery') ...[
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: AppColors.success),
                    onPressed: () => _updateOrderStatus(order.id, 'completed'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle_outline, size: 20),
                        SizedBox(width: 8),
                        Text('Selesai & Pembayaran Diterima'),
                      ],
                    ),
                  ),
                ] else ...[
                  Text(
                    'Status: ${order.status.toUpperCase()}',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: order.status == 'completed' ? AppColors.success : AppColors.error,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Antrean Pesanan Toko'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: AppColors.primary,
          unselectedLabelColor: AppColors.textSecondary,
          indicatorColor: AppColors.primary,
          tabs: const [
            Tab(text: 'Baru'),
            Tab(text: 'Proses'),
            Tab(text: 'Kirim'),
            Tab(text: 'Riwayat'),
          ],
        ),
      ),
      body: StreamBuilder<List<Map<String, dynamic>>>(
        // Realtime stream Supabase untuk toko ini
        stream: SupabaseService.client
            .from('orders')
            .stream(primaryKey: ['id'])
            .eq('store_id', widget.storeId)
            .order('created_at', ascending: false),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final rawData = snapshot.data ?? [];
          final orders = rawData.map((e) => OrderModel.fromJson(e)).toList();

          return TabBarView(
            controller: _tabController,
            children: [
              _buildOrderList(orders, 'new'),
              _buildOrderList(orders, 'process'),
              _buildOrderList(orders, 'delivery'),
              _buildOrderList(orders, 'history'),
            ],
          );
        },
      ),
    );
  }
}
