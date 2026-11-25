-- ==============================================================================
-- DATABASE SCHEMA: GalonDekat (Supabase PostgreSQL + PostGIS)
-- Aplikasi Pemesanan & Pengelolaan Penjualan Galon Air Berbasis Lokasi
-- ==============================================================================

-- 1. EXTENSIONS
-- PostGIS diperlukan untuk query geospasial (ST_Distance, ST_DWithin)
CREATE EXTENSION IF NOT EXISTS postgis;

-- 2. ENUM TYPES
DO $$ BEGIN
    CREATE TYPE user_role AS ENUM ('buyer', 'seller');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE product_category AS ENUM ('branded_gallon', 'refill_water', 'accessories');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE variant_type AS ENUM ('refill', 'new_unit');
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

DO $$ BEGIN
    CREATE TYPE order_status AS ENUM (
        'pending',      -- Menunggu konfirmasi toko
        'confirmed',    -- Diterima oleh toko
        'preparing',    -- Sedang diisi / disiapkan
        'delivering',   -- Sedang diantar oleh toko/staf
        'completed',    -- Selesai & pembayaran COD diterima
        'cancelled',    -- Dibatalkan oleh pembeli (hanya saat status pending)
        'rejected'      -- Ditolak oleh toko dengan alasan
    );
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;

-- 3. PROFILES TABLE (Sinkronisasi dengan auth.users)
CREATE TABLE IF NOT EXISTS public.profiles (
    id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
    role user_role NOT NULL DEFAULT 'buyer',
    full_name TEXT NOT NULL,
    phone_whatsapp TEXT NOT NULL,
    avatar_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

-- Trigger auto-create / handle profile saat user register via Supabase Auth
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO public.profiles (id, full_name, phone_whatsapp, role)
    VALUES (
        NEW.id,
        COALESCE(NEW.raw_user_meta_data->>'full_name', 'Pengguna GalonDekat'),
        COALESCE(NEW.raw_user_meta_data->>'phone_whatsapp', '-'),
        COALESCE((NEW.raw_user_meta_data->>'role')::user_role, 'buyer'::user_role)
    )
    ON CONFLICT (id) DO UPDATE SET
        full_name = EXCLUDED.full_name,
        phone_whatsapp = EXCLUDED.phone_whatsapp,
        role = EXCLUDED.role;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
    AFTER INSERT ON auth.users
    FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- 4. STORES TABLE (Toko / Depot Air Minum)
CREATE TABLE IF NOT EXISTS public.stores (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    seller_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    address TEXT NOT NULL,
    location GEOGRAPHY(POINT, 4326) NOT NULL, -- Point(Longitude, Latitude)
    delivery_radius_km NUMERIC(4, 2) NOT NULL DEFAULT 3.0,
    flat_delivery_fee NUMERIC(10, 2) NOT NULL DEFAULT 5000.00,
    is_open BOOLEAN NOT NULL DEFAULT true,
    phone_whatsapp TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    CONSTRAINT unique_seller_store UNIQUE (seller_id)
);

CREATE INDEX IF NOT EXISTS stores_geo_index ON public.stores USING GIST (location);

-- 5. PRODUCTS TABLE
CREATE TABLE IF NOT EXISTS public.products (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE CASCADE,
    name TEXT NOT NULL,
    brand TEXT NOT NULL,
    category product_category NOT NULL DEFAULT 'branded_gallon',
    refill_price NUMERIC(10, 2) NOT NULL,       -- Harga tukar galon kosong
    full_unit_price NUMERIC(10, 2) NOT NULL,    -- Harga beli galon baru + isi
    stock_quantity INT NOT NULL DEFAULT 0 CHECK (stock_quantity >= 0),
    low_stock_threshold INT NOT NULL DEFAULT 5,
    is_active BOOLEAN NOT NULL DEFAULT true,
    image_url TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now()),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT timezone('utc'::text, now())
);

CREATE INDEX IF NOT EXISTS products_store_active_idx ON public.products (store_id, is_active);

-- 6. ORDERS TABLE
CREATE TABLE IF NOT EXISTS public.orders (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    buyer_id UUID NOT NULL REFERENCES public.profiles(id) ON DELETE RESTRICT,
    store_id UUID NOT NULL REFERENCES public.stores(id) ON DELETE RESTRICT,
    order_code TEXT NOT NULL UNIQUE,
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

CREATE INDEX IF NOT EXISTS orders_buyer_idx ON public.orders (buyer_id);
CREATE INDEX IF NOT EXISTS orders_store_status_idx ON public.orders (store_id, status);

-- 7. ORDER_ITEMS TABLE
CREATE TABLE IF NOT EXISTS public.order_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    order_id UUID NOT NULL REFERENCES public.orders(id) ON DELETE CASCADE,
    product_id UUID NOT NULL REFERENCES public.products(id) ON DELETE RESTRICT,
    product_name TEXT NOT NULL,
    variant_type variant_type NOT NULL,
    unit_price NUMERIC(10, 2) NOT NULL,
    quantity INT NOT NULL CHECK (quantity > 0),
    subtotal NUMERIC(12, 2) NOT NULL
);

CREATE INDEX IF NOT EXISTS order_items_order_idx ON public.order_items (order_id);

-- 8. RPC FUNCTION: Pencarian Toko Terdekat & Hitung Antrean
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

-- 9. STOK AUTOMATION TRIGGERS
-- Kurangi stok saat item pesanan dibuat
CREATE OR REPLACE FUNCTION public.handle_order_item_decrement_stock()
RETURNS TRIGGER AS $$
BEGIN
    UPDATE public.products
    SET stock_quantity = stock_quantity - NEW.quantity
    WHERE id = NEW.product_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_order_item_decrement_stock ON public.order_items;
CREATE TRIGGER trg_order_item_decrement_stock
    AFTER INSERT ON public.order_items
    FOR EACH ROW EXECUTE FUNCTION public.handle_order_item_decrement_stock();

-- Kembalikan stok jika pesanan dibatalkan atau ditolak
CREATE OR REPLACE FUNCTION public.handle_order_restore_stock()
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

DROP TRIGGER IF EXISTS trg_order_restore_stock ON public.orders;
CREATE TRIGGER trg_order_restore_stock
    AFTER UPDATE ON public.orders
    FOR EACH ROW EXECUTE FUNCTION public.handle_order_restore_stock();

-- 10. ROW LEVEL SECURITY (RLS) POLICIES
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.stores ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.orders ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.order_items ENABLE ROW LEVEL SECURITY;

-- Profiles Policies
DROP POLICY IF EXISTS "Public profiles read" ON public.profiles;
CREATE POLICY "Public profiles read" ON public.profiles
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "Users can insert own profile" ON public.profiles;
CREATE POLICY "Users can insert own profile" ON public.profiles
    FOR INSERT WITH CHECK (auth.uid() = id);

DROP POLICY IF EXISTS "Users can update own profile" ON public.profiles;
CREATE POLICY "Users can update own profile" ON public.profiles
    FOR UPDATE USING (auth.uid() = id);

-- Stores Policies
DROP POLICY IF EXISTS "Anyone can view stores" ON public.stores;
CREATE POLICY "Anyone can view stores" ON public.stores
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "Sellers can manage their store" ON public.stores;
CREATE POLICY "Sellers can manage their store" ON public.stores
    FOR ALL USING (seller_id = auth.uid());

-- Products Policies
DROP POLICY IF EXISTS "Anyone can view products" ON public.products;
CREATE POLICY "Anyone can view products" ON public.products
    FOR SELECT USING (true);

DROP POLICY IF EXISTS "Sellers can manage own products" ON public.products;
CREATE POLICY "Sellers can manage own products" ON public.products
    FOR ALL USING (
        store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid())
    );

-- Orders Policies
DROP POLICY IF EXISTS "Users can view related orders" ON public.orders;
CREATE POLICY "Users can view related orders" ON public.orders
    FOR SELECT USING (
        buyer_id = auth.uid() OR 
        store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid())
    );

DROP POLICY IF EXISTS "Buyers can insert orders" ON public.orders;
CREATE POLICY "Buyers can insert orders" ON public.orders
    FOR INSERT WITH CHECK (buyer_id = auth.uid());

DROP POLICY IF EXISTS "Users can update their orders" ON public.orders;
CREATE POLICY "Users can update their orders" ON public.orders
    FOR UPDATE USING (
        buyer_id = auth.uid() OR 
        store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid())
    );

-- Order Items Policies
DROP POLICY IF EXISTS "Users can view order items" ON public.order_items;
CREATE POLICY "Users can view order items" ON public.order_items
    FOR SELECT USING (
        order_id IN (
            SELECT id FROM public.orders 
            WHERE buyer_id = auth.uid() OR 
                  store_id IN (SELECT id FROM public.stores WHERE seller_id = auth.uid())
        )
    );

DROP POLICY IF EXISTS "Authenticated users can insert order items" ON public.order_items;
CREATE POLICY "Authenticated users can insert order items" ON public.order_items
    FOR INSERT WITH CHECK (auth.role() = 'authenticated');

-- 11. REALTIME REPLICATION SETUP
-- Aktifkan replikasi realtime untuk tabel orders agar event perubahan status live di aplikasi
DO $$ BEGIN
    ALTER PUBLICATION supabase_realtime ADD TABLE public.orders;
EXCEPTION
    WHEN duplicate_object THEN null;
END $$;
