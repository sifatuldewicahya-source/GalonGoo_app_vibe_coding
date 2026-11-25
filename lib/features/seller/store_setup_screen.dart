import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/services/supabase_service.dart';
import 'dashboard_screen.dart';

class StoreSetupScreen extends StatefulWidget {
  const StoreSetupScreen({super.key});

  @override
  State<StoreSetupScreen> createState() => _StoreSetupScreenState();
}

class _StoreSetupScreenState extends State<StoreSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _radiusController = TextEditingController(text: '3.0');
  final _feeController = TextEditingController(text: '5000');
  bool _isLoading = false;

  Future<void> _handleSaveStore() async {
    if (!_formKey.currentState!.validate()) return;

    final user = SupabaseService.currentUser;
    if (user == null) return;

    setState(() => _isLoading = true);
    try {
      // Default Point lokasi depot (Jakarta / default pin)
      const double defaultLng = 106.8456;
      const double defaultLat = -6.2088;

      await SupabaseService.client.from('stores').insert({
        'seller_id': user.id,
        'name': _nameController.text.trim(),
        'address': _addressController.text.trim(),
        'phone_whatsapp': _phoneController.text.trim(),
        'delivery_radius_km': double.tryParse(_radiusController.text.trim()) ?? 3.0,
        'flat_delivery_fee': double.tryParse(_feeController.text.trim()) ?? 5000.0,
        'location': 'POINT($defaultLng $defaultLat)',
        'is_open': true,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Toko berhasil didaftarkan!'),
            backgroundColor: AppColors.success,
          ),
        );
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const SellerDashboardScreen()),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal membuat toko: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _radiusController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pendaftaran Depot / Toko Galon'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.storefront_rounded, size: 54, color: AppColors.primary),
                const SizedBox(height: 12),
                const Text(
                  'Lengkapi Informasi Toko Anda',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Informasi ini akan ditampilkan kepada pembeli terdekat di aplikasi',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
                const SizedBox(height: 28),

                // Nama Toko
                const Text('Nama Toko / Depot Air', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(hintText: 'Contoh: Depot Segar Jaya'),
                  validator: (val) => val == null || val.isEmpty ? 'Nama toko wajib diisi' : null,
                ),
                const SizedBox(height: 16),

                // Alamat Toko
                const Text('Alamat Lengkap Toko', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _addressController,
                  decoration: const InputDecoration(hintText: 'Alamat jalan, nomor, RT/RW, kelurahan'),
                  validator: (val) => val == null || val.isEmpty ? 'Alamat wajib diisi' : null,
                ),
                const SizedBox(height: 16),

                // Nomor WhatsApp Toko
                const Text('Nomor WhatsApp Toko', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  decoration: const InputDecoration(hintText: 'Contoh: 08123456789'),
                  validator: (val) => val == null || val.isEmpty ? 'Nomor WhatsApp wajib diisi' : null,
                ),
                const SizedBox(height: 16),

                // Radius & Ongkir
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Radius Antar (km)', style: TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _radiusController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '3.0'),
                            validator: (val) => val == null || val.isEmpty ? 'Wajib diisi' : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Ongkir Flat (Rp)', style: TextStyle(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          TextFormField(
                            controller: _feeController,
                            keyboardType: TextInputType.number,
                            decoration: const InputDecoration(hintText: '5000'),
                            validator: (val) => val == null || val.isEmpty ? 'Wajib diisi' : null,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 32),

                ElevatedButton(
                  onPressed: _isLoading ? null : _handleSaveStore,
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('Buka & Aktifkan Toko'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
