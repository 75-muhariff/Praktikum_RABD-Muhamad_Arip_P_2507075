-- NAMA   : Muhamad Arip Purnama
-- NIM    : 2507075
-- MATKUL : PRAKTIKUM RABD

-- 1. Bersihkan tabel jika sudah ada sebelumnya 
DROP TABLE IF EXISTS detail_penjualan;
DROP TABLE IF EXISTS transaksi_penjualan;

-- 2. Membuat tabel transaksi_penjualan dan detail_penjualan
CREATE TABLE transaksi_penjualan (
   id_transaksi BIGINT PRIMARY KEY,
   tanggal DATE NOT NULL,
   id_cabang INT NOT NULL,
   id_pelanggan BIGINT,
   status VARCHAR(20) NOT NULL,
   total DECIMAL(14,2) NOT NULL
);

CREATE TABLE detail_penjualan (
   id_detail BIGINT PRIMARY KEY,
   id_transaksi BIGINT NOT NULL REFERENCES transaksi_penjualan(id_transaksi),
   kode_produk VARCHAR(30) NOT NULL,
   kuantitas INT NOT NULL,
   harga DECIMAL(14,2) NOT NULL
);

-- 3. Mengisi 50.000 data simulasi ke transaksi_penjualan
INSERT INTO transaksi_penjualan (id_transaksi, tanggal, id_cabang, id_pelanggan, status, total)
SELECT 
    gs AS id_transaksi,
    DATE '2025-01-01' + (random() * 450)::INT AS tanggal,
    (floor(random() * 10) + 1)::INT AS id_cabang,
    (floor(random() * 5000) + 1)::BIGINT AS id_pelanggan,
    CASE WHEN random() > 0.1 THEN 'SELESAI' ELSE 'BATAL' END AS status,
    round((random() * 1000000 + 50000)::NUMERIC, 2) AS total
FROM generate_series(1, 50000) AS gs;

-- 4. Cek Execution Plan SEBELUM menggunakan indeks komposit
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_transaksi, tanggal, id_cabang, status, total
FROM transaksi_penjualan
WHERE id_cabang = 3
  AND tanggal >= DATE '2026-01-01'
  AND tanggal < DATE '2026-02-01'
ORDER BY tanggal DESC;

-- 5. Membuat Indeks Komposit (id_cabang, tanggal)
CREATE INDEX idx_transaksi_cabang_tanggal
ON transaksi_penjualan (id_cabang, tanggal);

-- 6. Memperbarui statistik tabel untuk Query Optimizer PostgreSQL
ANALYZE transaksi_penjualan;

-- 7. Cek Execution Plan SETELAH menggunakan indeks komposit
EXPLAIN (ANALYZE, BUFFERS)
SELECT id_transaksi, tanggal, id_cabang, status, total
FROM transaksi_penjualan
WHERE id_cabang = 3
  AND tanggal >= DATE '2026-01-01'
  AND tanggal < DATE '2026-02-01'
ORDER BY tanggal DESC;
