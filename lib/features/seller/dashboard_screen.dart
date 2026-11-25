import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/supabase_service.dart';
import '../../models/store_model.dart';
import '../../models/product_model.dart';
import 'order_queue_screen.dart';
import 'product_management_screen.dart';
import 'sales_report_screen.dart';
import 'store_setup_screen.dart';

class SellerDashboardScreen extends StatefulWidget {
  const SellerDashboardScreen({super.key});

  @override
  State<SellerDashboardScreen> createState() => _SellerDashboardScreenState();
}

class _SellerDashboardScreenState extends State<SellerDashboardScreen> {
  StoreModel? _store;
  bool _isLoading = true;
  double _todayRevenue = 0;
  int _completedCount = 0;
  int _activeQueueCount = 0;
  List<ProductModel> _lowStockProducts = [];

  @override
  void initState() {
    super.initState();
    _fetchStoreAndMetrics();
  }

  Future<void> _fetchStoreAndMetrics() async {
    setState(() => _isLoading = true);
    final user = SupabaseService.currentUser;
    if (user == null) return;

    try {
      // 1. Ambil data toko
      final storeRes = await SupabaseService.client
          .from('stores')
          .select()
          .eq('seller_id', user.id)
          .maybeSingle();

      if (storeRes == null) {
        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (_) => const StoreSetupScreen()),
          );
        }
        return;
      }

      final store = StoreModel.fromJson(storeRes);

      // 2. Ambil metrik pesanan hari ini
      final todayStart = DateTime.now().toIso8601String().substring(0, 10);
      final ordersRes = await SupabaseService.client
          .from('orders')
          .select()
          .eq('store_id', store.id)
          .gte('created_at', '$todayStart 00:00:00');

      double rev = 0;
      int completed = 0;
      int activeQueue = 0;

      if (ordersRes is List) {
        for (var o in ordersRes) {
          final status = o['status'];
          if (status == 'completed') {
            rev += (o['total_amount'] as num?)?.toDouble() ?? 0.0;
            completed++;
          } else if (['pending', 'confirmed', 'preparing', 'delivering'].contains(status)) {
            activeQueue++;
          }
        }
      }

      // 3. Cek produk dengan stok menipis
      final productsRes = await SupabaseService.client
          .from('products')
          .select()
          .eq('store_id', store.id)
          .eq('is_active', true);

      List<ProductModel> lowStock = [];
      if (productsRes is List) {
        final allProducts = productsRes.map((e) => ProductModel.fromJson(e)).toList();
        lowStock = allProducts.where((p) => p.isLowStock).toList();
      }

      setState(() {
        _store = store;
        _todayRevenue = rev;
        _completedCount = completed;
        _activeQueueCount = activeQueue;
        _lowStockProducts = lowStock;
      });
    } catch (e) {
      debugPrint('Error fetching seller metrics: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleStoreStatus(bool isOpen) async {
    if (_store == null) return;
    try {
      await SupabaseService.client
          .from('stores')
          .update({'is_open': isOpen})
          .eq('id', _store!.id);

      setState(() {
        _store = StoreModel(
          id: _store!.id,
          sellerId: _store!.sellerId,
          name: _store!.name,
          address: _store!.address,
          latitude: _store!.latitude,
          longitude: _store!.longitude,
          deliveryRadiusKm: _store!.deliveryRadiusKm,
          flatDeliveryFee: _store!.flatDeliveryFee,
          isOpen: isOpen,
          phoneWhatsapp: _store!.phoneWhatsapp,
          activeQueueCount: _store!.activeQueueCount,
        );
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengubah status toko: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_store == null) {
      return const StoreSetupScreen();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_store!.name, style: const TextStyle(fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _fetchStoreAndMetrics,
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () => SupabaseService.client.auth.signOut(),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _fetchStoreAndMetrics,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Store Status Card & Toggle Switch
              Card(
                color: _store!.isOpen ? AppColors.successLight.withOpacity(0.4) : AppColors.errorLight.withOpacity(0.4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _store!.isOpen ? Icons.store_rounded : Icons.store_outlined,
                            color: _store!.isOpen ? AppColors.success : AppColors.error,
                            size: 26,
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _store!.isOpen ? 'Toko Buka' : 'Toko Tutup Sementara',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: _store!.isOpen ? AppColors.success : AppColors.error,
                                ),
                              ),
                              Text(
                                _store!.isOpen ? 'Menerima pesanan baru' : 'Tidak menerima pesanan',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ],
                      ),
                      Switch(
                        value: _store!.isOpen,
                        activeColor: AppColors.success,
                        onChanged: _toggleStoreStatus,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Metrik Hari Ini
              const Text(
                'Performa Hari Ini',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _MetricCard(
                      title: 'Omzet COD',
                      value: 'Rp ${_todayRevenue.toInt()}',
                      icon: Icons.payments_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _MetricCard(
                      title: 'Pesanan Selesai',
                      value: '$_completedCount',
                      icon: Icons.check_circle_outline,
                      color: AppColors.success,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _MetricCard(
                title: 'Antrean Pesanan Aktif',
                value: '$_activeQueueCount Pesanan',
                icon: Icons.pending_actions,
                color: _activeQueueCount > 5 ? AppColors.warning : AppColors.info,
              ),
              const SizedBox(height: 20),

              // Peringatan Stok Menipis
              if (_lowStockProducts.isNotEmpty) ...[
                Card(
                  color: AppColors.warningLight.withOpacity(0.5),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        const Icon(Icons.warning_amber_rounded, color: AppColors.warning, size: 28),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Peringatan Stok Galon Menipis!',
                                style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.warning, fontSize: 13),
                              ),
                              Text(
                                '${_lowStockProducts.length} produk memiliki sisa stok di bawah batas aman.',
                                style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
              ],

              // Navigasi Fitur Operasional
              const Text(
                'Menu Operasional Toko',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 12),

              _MenuActionTile(
                title: 'Manajemen Antrean Pesanan',
                subtitle: 'Terima, tolak, dan perbarui status pengiriman',
                icon: Icons.receipt_long,
                badgeCount: _activeQueueCount,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => OrderQueueScreen(storeId: _store!.id)),
                  ).then((_) => _fetchStoreAndMetrics());
                },
              ),
              const SizedBox(height: 10),

              _MenuActionTile(
                title: 'Manajemen Produk & Stok',
                subtitle: 'Atur harga tukar, harga galon baru, dan restok',
                icon: Icons.inventory_2_outlined,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => ProductManagementScreen(storeId: _store!.id)),
                  ).then((_) => _fetchStoreAndMetrics());
                },
              ),
              const SizedBox(height: 10),

              _MenuActionTile(
                title: 'Laporan Penjualan',
                subtitle: 'Ringkasan penjualan harian, mingguan, & bulanan',
                icon: Icons.bar_chart_rounded,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => SalesReportScreen(storeId: _store!.id)),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _MetricCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 10),
            Text(
              value,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: color),
            ),
            const SizedBox(height: 2),
            Text(title, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _MenuActionTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final int badgeCount;
  final VoidCallback onTap;

  const _MenuActionTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    this.badgeCount = 0,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: AppColors.primary, size: 24),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
        trailing: badgeCount > 0
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.warning,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$badgeCount',
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                ),
              )
            : const Icon(Icons.chevron_right, color: AppColors.textMuted),
      ),
    );
  }
}
