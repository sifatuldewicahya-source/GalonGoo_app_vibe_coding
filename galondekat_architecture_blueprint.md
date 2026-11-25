# Cetak Biru Arsitektur & Spesifikasi Teknis: GalonDekat 💧

Aplikasi pemesanan dan manajemen penjualan galon serta air minum isi ulang berbasis lokasi.

---

## 1. Ringkasan Keputusan Desain (Hasil Wawancara / Grill-Me)

| Aspek | Keputusan Arsitektur | Alasan & Dampak Teknis |
| :--- | :--- | :--- |
| **Model Peran (Role)** | Peran Terkunci saat Registrasi (`buyer` atau `seller`) | Penyederhanaan otorisasi, UI flow terpisah, RLS Supabase lebih aman dan mudah diverifikasi. |
| **Autentikasi** | Email & Password (+ Nama Lengkap & No. WhatsApp di profil) | 100% gratis dalam paket Supabase Free Tier tanpa ketergantungan biaya SMS gateway (Twilio). |
| **Varian & Stok** | Varian Produk (*Tukar Galon* vs *Beli Baru + Isi*) dengan stok fisik siap kirim tunggal | Memudahkan pemilik depot air; satu galon siap antar bisa keluar baik via tukar atau beli baru. Otomatis ada peringatan jika $\le$ threshold. |
| **Pengantaran (MVP)** | Penjual merangkap Pengantar (*Seller-Driver Integrated*) | Menghilangkan kompleksitas login kurir di tahap awal; fokus utama pada validasi pemesanan dan antrean depot. |
| **Lokasi & Jangkauan** | Supabase PostGIS (`geography`) + Tarif Flat per Radius | Akurat secara spasial (`ST_DWithin`), ringan di sisi database, dan tarif transparan bagi pelanggan. |
| **Peta & Koordinat** | `flutter_map` + OpenStreetMap + `geolocator` | 100% gratis, bebas limit API Google Cloud, tanpa perlu kartu kredit. |
| **Keranjang Belanja** | Multi-Toko Diperbolehkan (Otomatis *Split Order* per toko saat checkout) | Fleksibel bagi pembeli; sistem otomatis membuat `orders` terpisah untuk tiap toko beserta ongkir flat masing-masing. |
| **Antrean & Buka/Tutup** | Estimasi Antrean di UI + Manual Toggle Buka/Tutup | Memberikan transparansi waktu tunggu kepada pembeli tanpa memblokir pesanan secara kaku. |
| **Pembatalan** | Pembeli hanya bisa membatalkan saat status `pending` | Mencegah pembatalan sepihak setelah air galon dinaikkan ke motor/disiapkan oleh toko. |
| **Real-time** | Supabase Realtime Channels (`postgres_changes`) | Sinkronisasi status pesanan live ke layar pembeli dan penjual tanpa dependensi Firebase Cloud Messaging. |
| **State Management** | Flutter Riverpod 2.x | Reaktif, testable, sangat cocok untuk stream Supabase Realtime. |

---

## 2. Arsitektur Layar (Screen Architecture)

Aplikasi dibangun menggunakan **Flutter Riverpod** dengan routing berbasis role (misalnya menggunakan `go_router`).

### 2.1 Peta Navigasi Aplikasi

```mermaid
flowchart TD
    Splash[Splash & Auth Gate Screen] -->|Belum Login| AuthFlow[Login / Register Screen]
    AuthFlow -->|Pilih Role: Pembeli| BuyerHome
    AuthFlow -->|Pilih Role: Penjual| SellerCheck{Sudah Punya Toko?}

    SellerCheck -->|Belum| StoreOnboarding[Screen Pendaftaran Toko & Titik Peta]
    SellerCheck -->|Sudah| SellerDashboard[Dashboard Penjual]

    subgraph "Modul Pembeli (Buyer)"
        BuyerHome[Home: Peta & Depot Terdekat] --> StoreDetail[Detail Toko & Katalog Galon]
        StoreDetail --> ProductModal[Modal Varian Produk & Jumlah]
        ProductModal --> CartScreen[Keranjang Belanja - Grouped by Depot]
        CartScreen --> CheckoutScreen[Checkout: Pin Lokasi & Catatan COD]
        CheckoutScreen --> OrderDetailBuyer[Pelacakan Status Pesanan Realtime]
        BuyerHome --> OrderHistoryBuyer[Riwayat Pesanan]
        BuyerHome --> BuyerProfile[Profil & Kelola Alamat]
    end

    subgraph "Modul Penjual (Seller)"
        SellerDashboard --> OrderQueueScreen[Manajemen Antrean Pesanan Tabulasi]
        OrderQueueScreen --> OrderActionModal[Modal Konfirmasi / Tolak dengan Alasan]
        SellerDashboard --> ProductListScreen[Katalog & Manajemen Stok Galon]
        ProductListScreen --> AddEditProductScreen[Tambah / Edit Varian & Harga]
        SellerDashboard --> SalesReportScreen[Laporan Penjualan Harian/Mingguan/Bulanan]
        SellerDashboard --> StoreSettingScreen[Pengaturan Toko: Radius, Ongkir, Buka/Tutup]
    end
```

### 2.2 Rincian Layar Pembeli (Buyer App)

1. **Screen Registrasi & Login**
   - Input: Email, Password, Nama Lengkap, Nomor WhatsApp aktif (format `08...` atau `628...`).
   - Pilihan Role permanen: **Pembeli (Masyarakat / Mahasiswa)**.
2. **Screen Beranda (Home)**
   - Header: Alamat aktif & tombol deteksi GPS otomatis.
   - Banner Info Antrean: Pengingat status pesanan aktif (jika ada).
   - Tampilan Peta Interaktif mini (`flutter_map`) dengan pin depot di sekitar.
   - List Toko/Depot Terdekat: Menampilkan nama depot, jarak (km), estimasi antrean, status Buka/Tutup, dan tarif ongkir flat.
3. **Screen Detail Toko & Katalog**
   - Profil toko, jam buka, tombol chat WhatsApp toko.
   - Filter Kategori: *Galon Bermerek* (Aqua, Le Minerale, Vit, dll), *Air Isi Ulang*, dan *Aksesori/Pompa Galon*.
   - Kartu Produk dengan status stok:
     - Tag "Stok Menipis" jika stok $\le$ threshold.
     - Bottom sheet pemilihan varian saat diklik:
       - 🔘 **Tukar Galon Kosong** (Harga isi saja, misal Rp 20.000).
       - 🔘 **Beli Galon Baru + Isi** (Harga komplit, misal Rp 65.000).
4. **Screen Keranjang Belanja (Cart)**
   - Mendukung item dari beberapa toko (dikelompokkan per toko dalam *card section* terpisah).
   - Penjelasan ongkir flat per toko secara transparan.
5. **Screen Checkout & Konfirmasi Alamat**
   - Penentuan pin lokasi pengantaran (`flutter_map` dengan draggable marker + tombol "Gunakan Lokasi Saat Ini").
   - Input detail alamat (Nomor rumah, lantai kos, patokan kurir).
   - Rincian ringkasan per toko (Subtotal produk + Ongkir flat toko = Total COD).
   - Metode Pembayaran: Tunai saat Sampai (COD).
6. **Screen Pelacakan Pesanan Real-time**
   - Timeline Status Stepper:
     `Menunggu Konfirmasi` $\rightarrow$ `Dikonfirmasi` $\rightarrow$ `Disiapkan` $\rightarrow$ `Dalam Pengiriman` $\rightarrow$ `Selesai` (atau `Dibatalkan`/`Ditolak`).
   - Tombol **"Batalkan Pesanan"** (Hanya aktif saat status masih `Menunggu Konfirmasi`).
   - Tombol cepat **"Hubungi Toko via WhatsApp"** dengan pre-filled text nomor pesanan.

---

### 2.3 Rincian Layar Penjual (Seller App)

1. **Screen Onboarding Toko (Jika Baru Daftar)**
   - Nama Depot / Toko, Foto Toko, Nomor WhatsApp Penjualan.
   - Penentuan Titik Koordinat Toko di Peta OpenStreetMap.
   - Pengaturan Jangkauan: Radius Pengiriman Maksimal (misal: 3.5 km) dan Ongkir Flat (misal: Rp 5.000).
2. **Dashboard Utama Penjual**
   - Switch Cepat: **Buka Toko / Tutup Toko Sementara**.
   - Ringkasan Hari Ini: Total Omzet COD, Jumlah Galon Terjual, Antrean Aktif.
   - Widget Peringatan Stok: Daftar produk yang stoknya di bawah batas aman.
3. **Screen Antrean Pesanan (Order Management)**
   - Tabulasi Status:
     - **Baru Masuk** (Menunggu Konfirmasi - ada highlight visual & audio bel notifikasi).
     - **Proses** (Dikonfirmasi & Sedang Disiapkan).
     - **Kirim** (Dalam Pengiriman oleh Toko/Staf).
     - **Riwayat** (Selesai & Dibatalkan/Ditolak).
   - Kartu Pesanan Detail:
     - Nama pembeli, no. WhatsApp, alamat lengkap & jarak.
     - Rincian barang (Jumlah, Varian Tukar / Beli Baru).
     - Tombol Aksi:
       - **Terima Pesanan** $\rightarrow$ Status pindah ke `confirmed`.
       - **Tolak Pesanan** $\rightarrow$ Modal pilihan alasan: *Stok Habis*, *Depot Sangat Ramai*, *Alamat di Luar Jangkauan*, atau *Lainnya*.
       - **Siap Dikirim** $\rightarrow$ Status pindah ke `delivering`.
       - **Selesaikan Pengantaran** $\rightarrow$ Konfirmasi uang COD diterima $\rightarrow$ Status `completed`.
4. **Screen Manajemen Produk & Stok**
   - Tambah/Edit Produk: Nama, Brand, Kategori, Harga Tukar Isi Ulang, Harga Beli Baru, Jumlah Stok Fisik, Batas Minimum Stok Menipis.
   - Quick Update Stok: Tombol $(+)$ dan $(-)$ cepat untuk restok harian depot.
5. **Screen Laporan Penjualan**
   - Filter rentang waktu: Hari Ini, 7 Hari Terakhir, Bulan Ini.
   - Statistik: Total Galon Isi Ulang vs Galon Baru, Total Pemasukan COD, Rata-rata waktu penyelesaian pesanan.
   - Tombol Ekspor Ringkasan (CSV / Text ringkas untuk laporan kuliah/evaluasi usaha).

---

## 3. Struktur Tabel Supabase (Database Schema & PostGIS)

Skema dirancang untuk PostgreSQL di Supabase dengan ekstensi `postgis` untuk query geospasial yang sangat efisien.

### 3.1 Entity Relationship Diagram (ERD)

```mermaid
erDiagram
    PROFILES ||--o{ STORES : owns
    PROFILES ||--o{ ORDERS : places
    STORES ||--o{ PRODUCTS : sells
    STORES ||--o{ ORDERS : receives
    ORDERS ||--o{ ORDER_ITEMS : contains
    PRODUCTS ||--o{ ORDER_ITEMS : referenced_in

    PROFILES {
        uuid id PK
        enum role "buyer | seller"
        text full_name
        text phone_whatsapp
        text avatar_url
        timestamp created_at
    }

    STORES {
        uuid id PK
        uuid seller_id FK
        text name
        text address
        geography location "Point (lng, lat)"
        numeric delivery_radius_km
        numeric flat_delivery_fee
        boolean is_open
        text phone_whatsapp
        timestamp created_at
    }

    PRODUCTS {
        uuid id PK
        uuid store_id FK
        text name
        text brand
        text category
        numeric refill_price
        numeric full_unit_price
        int stock_quantity
        int low_stock_threshold
        boolean is_active
        text image_url
    }

    ORDERS {
        uuid id PK
        uuid buyer_id FK
        uuid store_id FK
        text order_code
        text delivery_address
        geography delivery_location "Point (lng, lat)"
        text delivery_notes
        numeric distance_km
        numeric subtotal
        numeric delivery_fee
        numeric total_amount
        enum payment_method "cod"
        enum status "pending | confirmed | preparing | delivering | completed | cancelled | rejected"
        text rejection_reason
        timestamp created_at
        timestamp updated_at
    }

    ORDER_ITEMS {
        uuid id PK
        uuid order_id FK
        uuid product_id FK
        text product_name
        enum variant_type "refill | new_unit"
        numeric unit_price
        int quantity
        numeric subtotal
    }
```

---

### 3.2 SQL Schema & Script Eksekusi Supabase

Script SQL berikut dapat langsung dijalankan di **Supabase SQL Editor**:

```sql
-- 1. Aktifkan Ekstensi PostGIS untuk Geospasial
CREATE EXTENSION IF NOT EXISTS postgis;

-- 2. ENUM Types
CREATE TYPE user_role AS ENUM ('buyer', 'seller');
CREATE TYPE product_category AS ENUM ('branded_gallon', 'refill_water', 'accessories');
CREATE TYPE variant_type AS ENUM ('refill', 'new_unit');
CREATE TYPE order_status AS ENUM (
    'pending',      -- Menunggu konfirmasi toko
    'confirmed',    -- Diterima oleh toko
    'preparing',    -- Sedang diisi / disiapkan
    'delivering',   -- Sedang diantar oleh toko/staf
    'completed',    -- Selesai & pembayaran COD diterima
    'cancelled',    -- Dibatalkan oleh pembeli (hanya bisa saat pending)
    'rejected'      -- Ditolak oleh toko
);

-- 3. Tabel Profiles (Sinkron dengan auth.users)
CREATE TABLE public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    role user_role NOT NULL DEFAULT 'buyer',
    full_name TEXT NOT NULL,
    phone_whatsapp TEXT NOT NULL,
    avatar_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- 4. Tabel Stores (Toko / Depot Galon)
CREATE TABLE public.stores (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seller_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    address TEXT NOT NULL,
    location GEOGRAPHY(POINT, 4326) NOT NULL, -- Point(Longitude, Latitude)
    delivery_radius_km NUMERIC(4, 2) NOT NULL DEFAULT 3.0,
    flat_delivery_fee NUMERIC(10, 2) NOT NULL DEFAULT 5000.00,
    is_open BOOLEAN NOT NULL DEFAULT true,
    phone_whatsapp TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Index spasial untuk pencarian cepat toko terdekat
CREATE INDEX stores_geo_index ON public.stores USING GIST (location);

-- 5. Tabel Products
CREATE TABLE public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    brand TEXT NOT NULL, -- Contoh: Aqua, Le Minerale, Vit, Air Isi Ulang RO
    category product_category NOT NULL DEFAULT 'branded_gallon',
    refill_price NUMERIC(10, 2) NOT NULL,       -- Harga tukar galon kosong
    full_unit_price NUMERIC(10, 2) NOT NULL,    -- Harga beli galon baru + isi
    stock_quantity INT NOT NULL DEFAULT 0,      -- Stok unit galon siap kirim
    low_stock_threshold INT NOT NULL DEFAULT 5, -- Batas peringatan stok tipis
    is_active BOOLEAN NOT NULL DEFAULT true,
    image_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- 6. Tabel Orders
CREATE TABLE public.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    buyer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE RESTRICT,
    order_code TEXT NOT NULL UNIQUE,            -- Contoh: GLN-20261125-001
    delivery_address TEXT NOT NULL,
    delivery_location GEOGRAPHY(POINT, 4326) NOT NULL,
    delivery_notes TEXT,
    distance_km NUMERIC(5, 2) NOT NULL,
    subtotal NUMERIC(12, 2) NOT NULL,
    delivery_fee NUMERIC(10, 2) NOT NULL,
    total_amount NUMERIC(12, 2) NOT NULL,
    payment_method TEXT NOT NULL DEFAULT 'cod',
    status order_status NOT NULL DEFAULT 'pending',
    rejection_reason TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Index untuk mempermudah query antrean toko & riwayat pembeli
CREATE INDEX orders_buyer_idx ON public.orders (buyer_id);
CREATE INDEX orders_store_status_idx ON public.orders (store_id, status);

-- 7. Tabel Order Items (Terkunci saat transaksi dibuat)
CREATE TABLE public.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
    product_name TEXT NOT NULL,
    variant_type variant_type NOT NULL,         -- 'refill' atau 'new_unit'
    unit_price NUMERIC(10, 2) NOT NULL,         -- Harga terkunci saat order dibuat
    quantity INT NOT NULL CHECK (quantity > 0),
    subtotal NUMERIC(12, 2) NOT NULL
);
```

---

### 3.3 PostGIS RPC: Fungsi Pencarian Toko Terdekat & Hitung Jarak

Fungsi database ini dijalankan langsung di server PostgreSQL Supabase untuk memfilter toko yang berada dalam radius jangkauan pengantaran serta menghitung estimasi jumlah antrean aktif:

```sql
CREATE OR REPLACE FUNCTION public.get_nearby_stores(
    user_lat DOUBLE PRECISION,
    user_lng DOUBLE PRECISION
)
RETURNS TABLE (
    id UUID,
    name TEXT,
    address TEXT,
    latitude DOUBLE PRECISION,
    longitude DOUBLE PRECISION,
    distance_km NUMERIC,
    delivery_radius_km NUMERIC,
    flat_delivery_fee NUMERIC,
    is_open BOOLEAN,
    phone_whatsapp TEXT,
    active_queue_count BIGINT
)
LANGUAGE sql
STABLE
AS $$
    SELECT 
        s.id,
        s.name,
        s.address,
        ST_Y(s.location::geometry) AS latitude,
        ST_X(s.location::geometry) AS longitude,
        ROUND((ST_Distance(s.location, ST_SetSRID(ST_MakePoint(user_lng, user_lat), 4326)::geography) / 1000.0)::numeric, 2) AS distance_km,
        s.delivery_radius_km,
        s.flat_delivery_fee,
        s.is_open,
        s.phone_whatsapp,
        (
            SELECT COUNT(*) 
            FROM public.orders o 
            WHERE o.store_id = s.id 
              AND o.status IN ('pending', 'confirmed', 'preparing', 'delivering')
        ) AS active_queue_count
    FROM public.stores s
    WHERE s.is_open = true
      AND ST_DWithin(
          s.location, 
          ST_SetSRID(ST_MakePoint(user_lng, user_lat), 4326)::geography, 
          s.delivery_radius_km * 1000.0
      )
    ORDER BY distance_km ASC;
$$;
```

---

### 3.4 Otomasi Stok: Trigger Pengurangan & Pengembalian Stok

Stok produk secara otomatis berkurang saat pesanan baru dibuat, dan otomatis dikembalikan jika pesanan dibatalkan atau ditolak:

```sql
-- Fungsi trigger saat pesanan baru dibuat: kurangi stok
CREATE OR REPLACE FUNCTION public.handle_order_created_stock()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE public.products p
    SET stock_quantity = p.stock_quantity - NEW.quantity
    FROM public.orders o
    WHERE p.id = NEW.product_id
      AND o.id = NEW.order_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER on_order_item_created_decrement_stock
AFTER INSERT ON public.order_items
FOR EACH ROW EXECUTE FUNCTION public.handle_order_created_stock();

-- Fungsi trigger saat pesanan dibatalkan / ditolak: pulihkan stok
CREATE OR REPLACE FUNCTION public.handle_order_cancelled_stock()
RETURNS TRIGGER AS $$
BEGIN
    IF (OLD.status NOT IN ('cancelled', 'rejected') AND NEW.status IN ('cancelled', 'rejected')) THEN
        UPDATE public.products p
        SET stock_quantity = p.stock_quantity + oi.quantity
        FROM public.order_items oi
        WHERE oi.order_id = NEW.id
          AND p.id = oi.product_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER on_order_status_cancelled_restore_stock
AFTER UPDATE ON public.orders
FOR EACH ROW EXECUTE FUNCTION public.handle_order_cancelled_stock();
```

---

### 3.5 Row Level Security (RLS) Policies

```sql
-- Aktifkan RLS di seluruh tabel
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;

-- 1. Profiles: Setiap user membaca profil sendiri & membuat saat registrasi
CREATE POLICY "Users can read own profile" ON public.profiles
    FOR SELECT USING (auth.uid() = id);
CREATE POLICY "Users can insert own profile" ON public.profiles
    FOR INSERT WITH CHECK (auth.uid() = id);
CREATE POLICY "Users can update own profile" ON public.profiles
    FOR UPDATE USING (auth.uid() = id);

-- 2. Stores: Siapa saja yang terautentikasi bisa membaca toko yang buka
CREATE POLICY "Anyone can view open stores" ON public.stores
    FOR SELECT TO authenticated USING (true);
CREATE POLICY "Sellers can manage their store" ON public.stores
    FOR ALL TO authenticated USING (seller_id = auth.uid());

-- 3. Products: Pembeli bisa melihat produk aktif, Penjual kelola produk tokonya
CREATE POLICY "Anyone can view active products" ON public.products
    FOR SELECT TO authenticated USING (is_active = true);
CREATE POLICY "Sellers can manage own store products" ON public.products
    FOR ALL TO authenticated USING (
        store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid())
    );

-- 4. Orders & Order Items
-- Pembeli membaca pesanan mereka; Penjual membaca pesanan yang masuk ke toko mereka
CREATE POLICY "Buyers and Sellers can view related orders" ON public.orders
    FOR SELECT TO authenticated USING (
        buyer_id = auth.uid() OR 
        store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid())
    );

CREATE POLICY "Buyers can create orders" ON public.orders
    FOR INSERT TO authenticated WITH CHECK (buyer_id = auth.uid());

CREATE POLICY "Buyers can cancel pending orders" ON public.orders
    FOR UPDATE TO authenticated USING (buyer_id = auth.uid())
    WITH CHECK (status = 'cancelled');

CREATE POLICY "Sellers can update order status" ON public.orders
    FOR UPDATE TO authenticated USING (
        store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid())
    );

CREATE POLICY "View order items" ON public.order_items
    FOR SELECT TO authenticated USING (
        order_id IN (SELECT id FROM public.orders WHERE buyer_id = auth.uid() OR store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid()))
    );

CREATE POLICY "Insert order items" ON public.order_items
    FOR INSERT TO authenticated WITH CHECK (true);
```

---

## 4. Alur Pengguna (User Flow & State Machine)

### 4.1 State Machine Siklus Hidup Pesanan

```mermaid
stateDiagram-v2
    [*] --> pending: Pembeli Checkout (Stok terpotong, Notifikasi ke Toko)
    
    pending --> confirmed: Penjual Klik "Terima Pesanan"
    pending --> rejected: Penjual "Tolak Pesanan" (Input Alasan, Stok Pulih)
    pending --> cancelled: Pembeli Klik "Batalkan" (Stok Pulih)

    confirmed --> preparing: Penjual Sedang Mengisi / Menyiapkan Galon
    preparing --> delivering: Penjual / Staf Berangkat Antar ke Alamat
    delivering --> completed: Sampai & Bayar Tunai (COD Selesai)

    rejected --> [*]
    cancelled --> [*]
    completed --> [*]
```

### 4.2 Alur Multi-Toko (Split Checkout)

```mermaid
sequenceDiagram
    autonumber
    actor Buyer as Pembeli
    participant App as Flutter App (Riverpod)
    participant PostGIS as Supabase PostGIS
    participant DB as Supabase DB (Orders & Items)
    actor SellerA as Toko Depot A
    actor SellerB as Toko Depot B

    Buyer->>App: Masukkan Galon Aqua (Depot A) & Isi Ulang (Depot B) ke Cart
    App->>Buyer: Tampilkan Cart terpisah (Depot A: Flat Ongkir 5k, Depot B: Flat Ongkir 4k)
    Buyer->>App: Pilih Pin Lokasi Alamat & Klik "Checkout COD"
    App->>DB: Eksekusi Split Order (Buat Order #1 untuk Depot A, Order #2 untuk Depot B)
    DB-->>SellerA: Realtime Event: Pesanan Baru Masuk #1
    DB-->>SellerB: Realtime Event: Pesanan Baru Masuk #2
    App->>Buyer: Tampilkan Layar Tracking dengan 2 Kartu Pesanan Aktif
```

---

## 5. Arsitektur Kode Flutter & Rekomendasi Library

Struktur folder modular berbasis fitur (*Feature-first architecture*):

```
lib/
├── core/
│   ├── constants/          # Warna, string, enum, assets
│   ├── network/            # Inisialisasi Supabase client
│   └── utils/              # Formatter rupiah, geolocator helper, audio player
├── features/
│   ├── auth/               # Login, Register, Profile, Role Gate
│   ├── buyer/
│   │   ├── home/           # List Depot & Peta OpenStreetMap
│   │   ├── store/          # Katalog Produk & Modal Varian
│   │   ├── cart/           # Keranjang & Split Checkout
│   │   └── orders/         # Realtime Order Tracking & History
│   └── seller/
│       ├── dashboard/      # Status Buka/Tutup & Metrik Penjualan
│       ├── orders/         # Tab Antrean Pesanan & Modal Aksi
│       ├── products/       # Manajemen Produk & Restok Galon
│       └── reports/        # Laporan Penjualan (Harian/Mingguan)
└── main.dart
```

### Rekomendasi Paket `pubspec.yaml`:
- **Backend & Auth**: `supabase_flutter: ^2.8.0`
- **State Management**: `flutter_riverpod: ^2.6.1`
- **Peta & Lokasi (100% Gratis)**: `flutter_map: ^7.0.2`, `latlong2: ^0.9.1`, `geolocator: ^13.0.2`
- **Audio Feedback Realtime**: `audioplayers: ^6.1.0` (untuk bel pesanan masuk di layar penjual)
- **Komunikasi**: `url_launcher: ^6.3.1` (untuk tombol direct chat WhatsApp ke toko/pembeli)
- **Icons & Formatting**: `intl: ^0.19.0` (format mata uang Rupiah & tanggal), `lucide_icons: ^0.257.0`
