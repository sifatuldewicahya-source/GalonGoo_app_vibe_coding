import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/supabase_service.dart';

class SalesReportScreen extends StatefulWidget {
  final String storeId;

  const SalesReportScreen({super.key, required this.storeId});

  @override
  State<SalesReportScreen> createState() => _SalesReportScreenState();
}

class _SalesReportScreenState extends State<SalesReportScreen> {
  int _selectedFilterDays = 1; // 1 = Hari Ini, 7 = 7 Hari, 30 = 30 Hari
  bool _isLoading = true;
  double _totalRevenue = 0;
  int _orderCount = 0;
  List<Map<String, dynamic>> _completedOrders = [];

  @override
  void initState() {
    super.initState();
    _fetchReport();
  }

  Future<void> _fetchReport() async {
    setState(() => _isLoading = true);
    try {
      DateTime cutoff;
      if (_selectedFilterDays == 1) {
        final now = DateTime.now();
        cutoff = DateTime(now.year, now.month, now.day);
      } else {
        cutoff = DateTime.now().subtract(Duration(days: _selectedFilterDays));
      }

      final res = await SupabaseService.client
          .from('orders')
          .select()
          .eq('store_id', widget.storeId)
          .eq('status', 'completed')
          .gte('created_at', cutoff.toIso8601String())
          .order('created_at', ascending: false);

      double rev = 0;
      List<Map<String, dynamic>> orders = [];
      if (res is List) {
        orders = List<Map<String, dynamic>>.from(res);
        for (var o in orders) {
          rev += (o['total_amount'] as num?)?.toDouble() ?? 0.0;
        }
      }

      setState(() {
        _completedOrders = orders;
        _totalRevenue = rev;
        _orderCount = orders.length;
      });
    } catch (e) {
      debugPrint('Error fetching sales report: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan Penjualan'),
      ),
      body: Column(
        children: [
          // Filter Chips
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ChoiceChip(
                  label: const Text('Hari Ini'),
                  selected: _selectedFilterDays == 1,
                  onSelected: (val) {
                    if (val) {
                      setState(() => _selectedFilterDays = 1);
                      _fetchReport();
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('7 Hari Terakhir'),
                  selected: _selectedFilterDays == 7,
                  onSelected: (val) {
                    if (val) {
                      setState(() => _selectedFilterDays = 7);
                      _fetchReport();
                    }
                  },
                ),
                const SizedBox(width: 8),
                ChoiceChip(
                  label: const Text('30 Hari'),
                  selected: _selectedFilterDays == 30,
                  onSelected: (val) {
                    if (val) {
                      setState(() => _selectedFilterDays = 30);
                      _fetchReport();
                    }
                  },
                ),
              ],
            ),
          ),

          // Summary Banner
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                Column(
                  children: [
                    const Text('Total Omzet COD', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Text(
                      'Rp ${_totalRevenue.toInt()}',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                    ),
                  ],
                ),
                Container(height: 36, width: 1, color: AppColors.border),
                Column(
                  children: [
                    const Text('Galon Terjual (Trx)', style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    const SizedBox(height: 4),
                    Text(
                      '$_orderCount Pesanan',
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.primaryDark),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Transaksi Selesai List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _completedOrders.isEmpty
                    ? const Center(
                        child: Text('Belum ada transaksi selesai pada periode ini', style: TextStyle(color: AppColors.textSecondary)),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: _completedOrders.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final o = _completedOrders[index];
                          final dateStr = (o['created_at'] as String?)?.substring(0, 10) ?? '';

                          return Card(
                            child: ListTile(
                              leading: const CircleAvatar(
                                backgroundColor: AppColors.successLight,
                                child: Icon(Icons.check, color: AppColors.success, size: 20),
                              ),
                              title: Text(o['order_code'] ?? '-', style: const TextStyle(fontWeight: FontWeight.bold)),
                              subtitle: Text(dateStr, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                              trailing: Text(
                                'Rp ${(o['total_amount'] as num?)?.toInt() ?? 0}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AppColors.success),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
