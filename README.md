# GalonDekat 💧 — Aplikasi Pemesanan & Pengelolaan Penjualan Galon Air Berbasis Lokasi

Aplikasi Android (.apk) berbasis **Flutter** dan database **Supabase** (PostgreSQL + PostGIS) untuk menghubungkan pembeli (rumah tangga, anak kos) dengan toko galon dan depot air minum isi ulang terdekat. Dilengkapi sistem manajemen antrean real-time untuk mencegah penumpukan pesanan yang sebelumnya dicatat manual via WhatsApp/telepon.

---

## 🚀 Fitur Utama

### 🛒 Modul Pembeli (Customer)
1. **Pencarian Toko & Peta OpenStreetMap**: Menampilkan depot terdekat dalam radius pengantaran menggunakan query spasial PostGIS (`ST_DWithin`).
2. **Katalog Produk & Pilihan Varian**: 
   - 🔘 **Tukar Galon Kosong**: Harga isi air saja (misal Rp 20.000).
   - 🔘 **Beli Galon Baru + Isi**: Pembelian tabung unit komplit (misal Rp 65.000).
3. **Keranjang Multi-Toko (Split Checkout)**: Otomatis membagi pesanan per depot dengan perhitungan ongkir flat masing-masing.
4. **Pelacakan Status Pesanan Real-time**: Memantau status pesanan secara live (`Menunggu Konfirmasi` $\rightarrow$ `Dikonfirmasi` $\rightarrow$ `Disiapkan` $\rightarrow$ `Dalam Pengiriman` $\rightarrow$ `Selesai`).
5. **Pembatalan Mandiri**: Pembeli dapat membatalkan pesanan selama status masih *Menunggu Konfirmasi*.
6. **Direct WhatsApp**: Tombol direct chat ke nomor WhatsApp toko.

### 🏪 Modul Penjual (Merchant / Depot)
1. **Dashboard Operasional**: Switch Buka/Tutup Toko, metrik omzet harian COD, dan jumlah antrean pesanan aktif.
2. **Manajemen Antrean Tabulasi**: Tab *Baru Masuk*, *Diproses*, *Dalam Pengantaran*, dan *Riwayat Selesai*.
3. **Aksi Pesanan**: Terima pesanan, tolak pesanan dengan alasan (stok otomatis dipulihkan), dan selesaikan pengantaran.
4. **Manajemen Produk & Stok**: Restok cepat $(+5, +10)$, indikator badge *Stok Menipis*, dan penyesuaian harga varian.
5. **Laporan Penjualan**: Filter omzet harian, 7 hari terakhir, dan 30 hari terakhir.

---

## 🛠️ Panduan Menjalankan & Setup Supabase

### 1. Eksekusi Skema Database di Supabase
1. Buka dashboard proyek Anda di [supabase.com](https://supabase.com).
2. Masuk ke menu **SQL Editor**.
3. Buka file [`database_schema.sql`](database_schema.sql) di project ini, salin seluruh isinya, tempel ke SQL Editor Supabase, lalu klik **Run**.
4. Skema database, fungsi PostGIS RPC `get_nearby_stores`, trigger auto-stok, dan policy RLS akan langsung aktif.

### 2. Konfigurasi Kredensial Supabase
Buka file `lib/core/services/supabase_service.dart`:
```dart
static const String supabaseUrl = 'https://YOUR_PROJECT_ID.supabase.co';
static const String supabaseAnonKey = 'YOUR_ANON_KEY';
```
Ganti `YOUR_PROJECT_ID` dan `YOUR_ANON_KEY` dengan kredensial API dari menu **Project Settings > API** di Supabase.

---

## 📦 Build APK Otomatis via GitHub Actions

Aplikasi ini telah dikonfigurasi dengan pipeline CI/CD [`.github/workflows/build-apk.yml`](.github/workflows/build-apk.yml). Anda tidak perlu menginstal Flutter SDK di komputer lokal untuk mengompilasi APK.

### Langkah-langkah:
1. Inisialisasi Git dan push repository ke GitHub:
   ```bash
   git init
   git add .
   git commit -m "feat: inisialisasi aplikasi GalonDekat lengkap"
   git branch -M main
   git remote add origin https://github.com/USERNAME/REPO_NAME.git
   git push -u origin main
   ```
2. Buka repository Anda di GitHub, lalu klik tab **Actions**.
3. Workflow **"Build Android APK"** akan otomatis berjalan.
4. Setelah proses selesai (status hijau centang), klik workflow run tersebut dan unduh file **`GalonDekat-Release-APK`** pada bagian **Artifacts**.
5. File `.apk` siap diinstal di ponsel Android Anda!
