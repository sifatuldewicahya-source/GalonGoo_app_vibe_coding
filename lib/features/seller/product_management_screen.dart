import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/supabase_service.dart';
import '../../models/product_model.dart';

class ProductManagementScreen extends StatefulWidget {
  final String storeId;

  const ProductManagementScreen({super.key, required this.storeId});

  @override
  State<ProductManagementScreen> createState() => _ProductManagementScreenState();
}

class _ProductManagementScreenState extends State<ProductManagementScreen> {
  List<ProductModel> _products = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _fetchProducts();
  }

  Future<void> _fetchProducts() async {
    setState(() => _isLoading = true);
    try {
      final res = await SupabaseService.client
          .from('products')
          .select()
          .eq('store_id', widget.storeId)
          .order('name');

      if (res is List) {
        setState(() {
          _products = res.map((e) => ProductModel.fromJson(e)).toList();
        });
      }
    } catch (e) {
      debugPrint('Error fetching products: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _quickRestock(ProductModel product, int amount) async {
    try {
      final newStock = product.stockQuantity + amount;
      await SupabaseService.client
          .from('products')
          .update({'stock_quantity': newStock})
          .eq('id', product.id);

      _fetchProducts();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Stok ${product.name} bertambah +$amount (Total: $newStock)'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal restok: $e'), backgroundColor: AppColors.error),
      );
    }
  }

  void _showAddEditProductDialog({ProductModel? product}) {
    final nameController = TextEditingController(text: product?.name ?? '');
    final brandController = TextEditingController(text: product?.brand ?? 'Aqua');
    final refillPriceController = TextEditingController(text: product?.refillPrice.toInt().toString() ?? '20000');
    final fullPriceController = TextEditingController(text: product?.fullUnitPrice.toInt().toString() ?? '65000');
    final stockController = TextEditingController(text: product?.stockQuantity.toString() ?? '25');
    final thresholdController = TextEditingController(text: product?.lowStockThreshold.toString() ?? '5');
    String selectedCategory = product?.category ?? 'branded_gallon';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text(product == null ? 'Tambah Produk Galon' : 'Edit Produk'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  decoration: const InputDecoration(labelText: 'Nama Produk (misal: Aqua 19L)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: brandController,
                  decoration: const InputDecoration(labelText: 'Merk / Brand (misal: Le Minerale)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: selectedCategory,
                  decoration: const InputDecoration(labelText: 'Kategori'),
                  items: const [
                    DropdownMenuItem(value: 'branded_gallon', child: Text('Galon Bermerek')),
                    DropdownMenuItem(value: 'refill_water', child: Text('Air Minum Isi Ulang')),
                    DropdownMenuItem(value: 'accessories', child: Text('Aksesori / Pompa')),
                  ],
                  onChanged: (val) => setDialogState(() => selectedCategory = val!),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: refillPriceController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Harga Tukar (Rp)'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: fullPriceController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Harga Baru (Rp)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: stockController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Stok Galon'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: thresholdController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'Batas Menipis'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
            ElevatedButton(
              onPressed: () async {
                final payload = {
                  'store_id': widget.storeId,
                  'name': nameController.text.trim(),
                  'brand': brandController.text.trim(),
                  'category': selectedCategory,
                  'refill_price': double.tryParse(refillPriceController.text.trim()) ?? 0,
                  'full_unit_price': double.tryParse(fullPriceController.text.trim()) ?? 0,
                  'stock_quantity': int.tryParse(stockController.text.trim()) ?? 0,
                  'low_stock_threshold': int.tryParse(thresholdController.text.trim()) ?? 5,
                  'is_active': true,
                };

                Navigator.pop(ctx);
                if (product == null) {
                  await SupabaseService.client.from('products').insert(payload);
                } else {
                  await SupabaseService.client.from('products').update(payload).eq('id', product.id);
                }
                _fetchProducts();
              },
              child: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Manajemen Produk & Stok'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _products.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.inventory_2_outlined, size: 56, color: AppColors.textMuted),
                      const SizedBox(height: 12),
                      const Text('Belum ada produk di katalog toko Anda'),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('Tambah Produk Pertama'),
                        onPressed: () => _showAddEditProductDialog(),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: _products.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final p = _products[index];

                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                      Text('${p.brand} • ${p.category}', style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 20),
                                  onPressed: () => _showAddEditProductDialog(product: p),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Tukar Isi: Rp ${p.refillPrice.toInt()} | Beli Baru: Rp ${p.fullUnitPrice.toInt()}',
                              style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary, fontSize: 13),
                            ),
                            const Divider(height: 20),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text('Stok: ${p.stockQuantity} unit', style: const TextStyle(fontWeight: FontWeight.bold)),
                                    if (p.isLowStock) ...[
                                      const SizedBox(width: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.warningLight,
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: const Text(
                                          'Menipis',
                                          style: TextStyle(fontSize: 10, color: AppColors.warning, fontWeight: FontWeight.bold),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                Row(
                                  children: [
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                                      onPressed: () => _quickRestock(p, 5),
                                      child: const Text('+5'),
                                    ),
                                    const SizedBox(width: 6),
                                    OutlinedButton(
                                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
                                      onPressed: () => _quickRestock(p, 10),
                                      child: const Text('+10'),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        onPressed: () => _showAddEditProductDialog(),
        child: const Icon(Icons.add),
      ),
    );
  }
}
