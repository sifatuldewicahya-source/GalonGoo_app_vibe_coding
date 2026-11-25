# Rencana Implementasi: Aplikasi Android GalonDekat 💧

Dokumen rencana kerja teknis untuk membangun aplikasi Android (.apk) menggunakan **Flutter**, database **Supabase** (PostgreSQL + PostGIS), antarmuka **Material 3**, dan pipeline **GitHub Actions** untuk build APK otomatis.

---

## 1. Analisis Kebutuhan & Hasil Konfigurasi

Berdasarkan hasil wawancara arsitektur (*grill-me*):
- **Backend & Database**: Supabase Free Tier (Auth Email & Password, Database PostgreSQL, PostGIS untuk spasial, dan Realtime Channels untuk notifikasi pesanan).
- **Skema Basis Data**: Telah disusun dalam file [database_schema.sql](file:///c:/Users/USER/Documents/Galongoo_aplikasi_android/database_schema.sql) (tabel `profiles`, `stores`, `products`, `orders`, `order_items`, trigger auto-stok, RPC `get_nearby_stores`, dan RLS policies).
- **User Roles**: Peran terkunci sejak pendaftaran (`buyer` atau `seller`).
- **Desain UI**: Material 3 (Color schemes terpadu, Cards, Badges, NavigationBar, BottomSheets).
- **Distribusi & Build**: GitHub Actions CI/CD workflow yang mem-build `app-release.apk` tanpa memerlukan Flutter SDK di komputer lokal pengguna.

---

## 2. Struktur Direktori Proyek (Feature-First Architecture)

```
Galongoo_aplikasi_android/
├── .github/
│   └── workflows/
│       └── build-apk.yml          # Otomasi build release APK di GitHub Actions
├── android/                       # Konfigurasi native Android (Gradle, Manifest, Permissions)
│   ├── app/
│   │   ├── build.gradle
│   │   └── src/main/AndroidManifest.xml
│   ├── build.gradle
│   └── settings.gradle
├── assets/
│   └── sounds/                    # Audio efek pesanan baru (opsional)
├── database_schema.sql            # Script SQL Supabase (PostGIS, Tables, RLS, Triggers)
├── lib/
│   ├── core/
│   │   ├── constants/             # AppColors, AppStrings, AppConstants
│   │   ├── services/              # SupabaseService, LocationService
│   │   ├── theme/                 # Material 3 Light & Dark Theme
│   │   └── utils/                 # RupiahFormatter, DateFormatter
│   ├── models/                    # ProfileModel, StoreModel, ProductModel, OrderModel
│   ├── features/
│   │   ├── auth/                  # Login, Register (Role Selection), Splash/Gate
│   │   ├── buyer/
│   │   │   ├── home/              # Peta OpenStreetMap (flutter_map), Toko Terdekat
│   │   │   ├── store/             # Katalog Produk & BottomSheet Varian (Tukar vs Baru)
│   │   │   ├── cart/              # Keranjang Multi-Toko & Split Checkout
│   │   │   └── orders/            # Realtime Order Tracking & History
│   │   └── seller/
│   │       ├── dashboard/         # Metrik Penjualan, Toggle Buka/Tutup, Queue Banner
│   │       ├── orders/            # Tab Antrean (Baru, Proses, Kirim, Riwayat) + Modal Aksi
│   │       ├── products/          # Manajemen Produk, Restok Cepat, Low-stock Warning
│   │       └── reports/           # Laporan Penjualan (Harian/Mingguan/Bulanan)
│   └── main.dart                  # Entry point & inisialisasi Supabase
└── pubspec.yaml                   # Dependensi Flutter & asset config
```

---

## 3. Rencana Tahapan Eksekusi (Implementation Steps)

### Tahap 1: Inisialisasi Fondasi Proyek Flutter & Native Android
1. **`pubspec.yaml`**:
   - Menyiapkan dependensi modern:
     - `supabase_flutter: ^2.8.0`
     - `flutter_riverpod: ^2.6.1`
     - `flutter_map: ^7.0.2` & `latlong2: ^0.9.1` (OpenStreetMap)
     - `geolocator: ^13.0.2` (Deteksi GPS pembeli & toko)
     - `intl: ^0.19.0` (Format Rupiah & Waktu lokal)
     - `url_launcher: ^6.3.1` (Direct WhatsApp click ke toko/pembeli)
     - `lucide_icons: ^0.257.0`
2. **Native Android Setup**:
   - `android/app/src/main/AndroidManifest.xml`: Izin internet (`android.permission.INTERNET`) dan lokasi (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`).
   - `build.gradle` & `gradle-wrapper`: Konfigurasi kompatibilitas Android SDK (minSdkVersion 21, compileSdkVersion 34, Java 17).

---

### Tahap 2: Konfigurasi CI/CD GitHub Actions (`.github/workflows/build-apk.yml`)
1. Membuat file workflow GitHub Actions yang:
   - Terpicu saat ada `push` atau `workflow_dispatch` (manual trigger dari website GitHub).
   - Menjalankan runner `ubuntu-latest`.
   - Melakukan setup Java 17 dan Flutter SDK versi stabil terbaru (3.24.x / 3.x).
   - Menjalankan `flutter pub get`.
   - Mengompilasi APK: `flutter build apk --release --no-tree-shake-icons`.
   - Mengunggah file output `build/app/outputs/flutter-apk/app-release.apk` sebagai artifact GitHub Actions yang dapat langsung diunduh pengguna di ponsel Android.

---

### Tahap 3: Implementasi Core & Material 3 Theme
1. **Material 3 Color Scheme**:
   - Palette warna bernuansa kesegaran air (Primary: Ocean Cyan/Blue `#0284C7`, Secondary: Deep Teal `#0D9488`, Surface: Clean Off-White, Error: Rose `#E11D48`).
   - Komponen Material 3: Card dengan rounded corner 16dp, elevated buttons, filled text field, badge counter antrean.
2. **Supabase Client & Auth State**:
   - Inisialisasi Supabase dengan konfigurasi dinamis (URL & Anon Key).
   - State notifier untuk memantau status login dan role pengguna (`buyer` vs `seller`).

---

### Tahap 4: Halaman Autentikasi & Registrasi (Buyer & Seller)
1. **Layar Login**:
   - Input Email & Password dengan validasi form.
   - Pengecekan otomatis role profil di database setelah autentikasi berhasil $\rightarrow$ mengarahkan ke dashboard yang tepat (Buyer Home atau Seller Dashboard).
2. **Layar Registrasi**:
   - Input Nama Lengkap, Email, Password, dan Nomor WhatsApp aktif (format Indonesia `08...`).
   - Pilihan Peran Eksplisit dengan kartu visual Material 3:
     - 🛒 **Sebagai Pembeli (Masyarakat / Mahasiswa)**
     - 🏪 **Sebagai Penjual (Pemilik Depot / Toko Galon)**
   - Saat submit, otomatis membuat akun auth dan meng-insert data ke tabel `profiles` via trigger PostgreSQL.

---

### Tahap 5: Fitur Lengkap Pembeli (Buyer Module)
1. **Home & Peta OpenStreetMap**:
   - Peta interaktif `flutter_map` dengan pin lokasi pembeli & pin semua depot air di sekitar.
   - List Toko Terdekat yang memanggil RPC `get_nearby_stores(lat, lng)`.
   - Menampilkan jarak (km), ongkir flat, status Buka/Tutup, dan jumlah antrean aktif toko.
2. **Detail Toko & Katalog Galon**:
   - Menampilkan produk toko yang aktif.
   - Peringatan badge "Stok Menipis" jika stok $\le 5$.
   - Bottom Sheet Varian Produk:
     - Pilihan Radio: **Tukar Galon Kosong** (Harga isi) vs **Beli Baru + Isi** (Harga komplit).
     - Stepper kuantitas pesanan (+/-).
3. **Keranjang Belanja Multi-Toko & Split Checkout**:
   - Menampung produk dari beberapa depot dalam kelompok kartu toko terpisah.
   - Perhitungan total per toko: `(Subtotal Produk) + (Ongkir Flat Toko)`.
   - Penentuan pin lokasi alamat antar via peta mini.
   - Catatan pengiriman (nomor kamar kos, lantai, patokan).
   - Tombol **"Pesan Sekarang (COD)"** yang mengeksekusi transaksi split pesanan ke tabel `orders` & `order_items`.
4. **Pelacakan Status Pesanan Real-time**:
   - Stepper timeline interaktif: `Menunggu Konfirmasi` $\rightarrow$ `Dikonfirmasi` $\rightarrow$ `Disiapkan` $\rightarrow$ `Dalam Pengiriman` $\rightarrow$ `Selesai`.
   - Langsung ter-update secara otomatis jika penjual mengubah status via Supabase Realtime Channel.
   - Tombol "Batalkan Pesanan" (hanya bisa diklik jika status masih `pending`).
   - Tombol "Chat Toko di WhatsApp" dengan pesan instan template.

---

### Tahap 6: Fitur Lengkap Penjual (Seller Module)
1. **Onboarding Toko (Untuk Penjual Baru)**:
   - Form pendaftaran toko: Nama Toko/Depot, Alamat, Pin Koordinat Toko di Peta, Radius Pengiriman (km), dan Tarif Ongkir Flat (Rp).
2. **Dashboard Operasional Penjual**:
   - Switch Cepat: **Buka Toko / Tutup Toko**.
   - Kartu Metrik Hari Ini: Omzet COD, Jumlah Galon Terjual, dan Jumlah Antrean Aktif.
   - Banner Indikator Stok: Memperingatkan jika ada produk yang stoknya habis atau menipis.
3. **Manajemen Antrean Pesanan**:
   - Tabulasi Status: *Baru Masuk*, *Diproses*, *Dalam Pengantaran*, dan *Riwayat Selesai*.
   - Aksi Penjual:
     - **Terima Pesanan** $\rightarrow$ Status berubah menjadi `confirmed`.
     - **Tolak Pesanan** $\rightarrow$ Dialog pilihan alasan (Stok Habis, Luar Jangkauan, Toko Tutup/Ramai, dll) $\rightarrow$ Stok otomatis dipulihkan.
     - **Antar Pesanan** $\rightarrow$ Status berubah menjadi `delivering`.
     - **Selesaikan Pengantaran** $\rightarrow$ Status berubah menjadi `completed` & menandai COD selesai.
4. **Manajemen Produk & Stok**:
   - CRUD Produk (Nama, Merk, Kategori, Harga Tukar Isi Ulang, Harga Beli Baru, Stok Fisik).
   - Tombol cepat restok $(+5, +10)$ untuk memudahkan operasional depot air setiap pagi.
5. **Laporan Penjualan**:
   - Filter ringkasan harian, mingguan, dan bulanan.
   - Total pendapatan tunai/COD dan volume galon terdistribusi.

---

## 4. Rencana File yang Akan Dibangun

| Modul | File yang Dibuat | Fungsi Utama |
| :--- | :--- | :--- |
| **Database** | `database_schema.sql` *(Selesai)* | Skema PostGIS, Tabel, Trigger Auto-Stok, RLS, Realtime |
| **CI/CD** | `.github/workflows/build-apk.yml` | Pipeline otomatis GitHub Actions untuk kompilasi APK |
| **Android** | `android/app/src/main/AndroidManifest.xml`, `android/app/build.gradle` | Izin lokasi/internet & konfigurasi Android build |
| **Core** | `lib/core/constants/app_colors.dart`, `app_theme.dart`, `supabase_config.dart` | Konfigurasi Material 3 & kredensial Supabase |
| **Models** | `lib/models/profile.dart`, `store.dart`, `product.dart`, `order.dart` | Data mapping dari tabel Supabase |
| **Auth** | `lib/features/auth/login_screen.dart`, `register_screen.dart`, `auth_gate.dart` | Login, Register multi-peran, dan session gate |
| **Buyer** | `buyer/home_screen.dart`, `store_detail_screen.dart`, `cart_screen.dart`, `order_tracking_screen.dart` | Pencarian depot, katalog varian, cart multi-toko, realtime status |
| **Seller** | `seller/dashboard_screen.dart`, `order_queue_screen.dart`, `product_management_screen.dart`, `sales_report_screen.dart`, `store_setup_screen.dart` | Dashboard, antrean pesanan, restok cepat, laporan penjualan |
| **Main** | `lib/main.dart` | ProviderScope, Riverpod router, inisialisasi Supabase |

---

## 5. Pertimbangan & Mitigasi Risiko

1. **Supabase Free Tier Limits**:
   - *Mitigasi*: PostGIS RPC `get_nearby_stores` memfilter data di level database PostgreSQL sehingga aplikasi hanya mengunduh data toko yang relevan di sekitar pengguna, menghemat bandwidth dan kuota Supabase.
2. **Ketiadaan Flutter SDK di Komputer Lokal**:
   - *Mitigasi*: Pipeline GitHub Actions disiapkan secara mandiri sehingga pengguna cukup melakukan push repo ke GitHub, dan GitHub Actions yang akan mem-build file `.apk` secara gratis di server cloud Microsoft/GitHub.
3. **Peta Tanpa Biaya (Zero Cost Maps)**:
   - *Mitigasi*: Menggunakan `flutter_map` dengan tile server OpenStreetMap standar (CartoDB Positron atau OSM standard) yang tidak membutuhkan API key Google Maps berbayar.
