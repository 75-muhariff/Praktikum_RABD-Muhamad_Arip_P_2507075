-- ============================================================
-- PRAKTIKUM REKAYASA & ARSITEKTUR BASIS DATA
-- PERTEMUAN 11: OPTIMASI VIEW
-- DBMS: PostgreSQL | Aplikasi: DBeaver
--
-- PERHATIAN:
-- Bagian PERSIAPAN DATASET menghapus tabel dan view DreamHome
-- Rental yang bernama sama, lalu membangunnya kembali.
-- Jalankan hanya pada database praktikum.
-- Jika dataset Pertemuan 9 dan 10 masih dibutuhkan, backup dulu.
-- Jalankan seluruh skrip secara berurutan.
-- ============================================================


-- A. PEMERIKSAAN KONEKSI
SELECT
    current_database() AS nama_database,
    current_user AS pengguna,
    version() AS versi_postgresql;


-- B. PERSIAPAN DATASET DREAMHOME RENTAL
-- DDL: menghapus objek lama dan membuat struktur tabel.

DROP MATERIALIZED VIEW IF EXISTS mv_rekap_cabang;
DROP VIEW IF EXISTS v_rekap_cabang;
DROP VIEW IF EXISTS v_rekap_cabang_opt;
DROP TABLE IF EXISTS lease, property_for_rent, branch CASCADE;

CREATE TABLE branch (
    branch_no VARCHAR(10) PRIMARY KEY,
    street VARCHAR(50),
    city VARCHAR(50) NOT NULL,
    postcode VARCHAR(10)
);

CREATE TABLE property_for_rent (
    property_no VARCHAR(10) PRIMARY KEY,
    street VARCHAR(50),
    city VARCHAR(50),
    type VARCHAR(20) NOT NULL,
    rooms INT,
    rent NUMERIC(10,2),
    branch_no VARCHAR(10) REFERENCES branch(branch_no)
);

CREATE TABLE lease (
    lease_no SERIAL PRIMARY KEY,
    property_no VARCHAR(10) REFERENCES property_for_rent(property_no),
    payment_method VARCHAR(20),
    rent_paid NUMERIC(10,2) NOT NULL,
    rent_start DATE NOT NULL,
    rent_finish DATE NOT NULL
);


-- C. MENGISI DATASET
-- DML: INSERT digunakan untuk memasukkan data ke dalam tabel.

INSERT INTO branch (branch_no, street, city, postcode) VALUES
('B001', '22 Deer Rd', 'London', 'SW1 4EH'),
('B002', '163 Main St', 'Glasgow', 'G11 9QX'),
('B003', '32 Manse Rd', 'Bristol', 'BS99 1NZ'),
('B004', '16 Argyll St', 'Aberdeen', 'AB2 3SU'),
('B005', '56 Clover Dr', 'London', 'NW10 6EU');

INSERT INTO property_for_rent
    (property_no, street, city, type, rooms, rent, branch_no)
SELECT
    'P' || LPAD(i::text, 4, '0'),
    (10 + i) || ' High Street',
    CASE (i % 5)
        WHEN 0 THEN 'London'
        WHEN 1 THEN 'Glasgow'
        WHEN 2 THEN 'Bristol'
        WHEN 3 THEN 'Aberdeen'
        ELSE 'London'
    END,
    CASE WHEN i % 2 = 0 THEN 'Flat' ELSE 'House' END,
    2 + (i % 5),
    450.00 + ((i % 10) * 75),
    'B00' || ((i % 5) + 1)
FROM generate_series(1, 5000) AS i;

INSERT INTO lease
    (property_no, payment_method, rent_paid, rent_start, rent_finish)
SELECT
    'P' || LPAD(((i % 5000) + 1)::text, 4, '0'),
    CASE (i % 3)
        WHEN 0 THEN 'Cheque'
        WHEN 1 THEN 'Cash'
        ELSE 'Transfer'
    END,
    450.00 + ((i % 10) * 75),
    CURRENT_DATE - (i % 365),
    CURRENT_DATE - (i % 365) + 365
FROM generate_series(1, 100000) AS i;


-- D. MEMBUAT STANDARD VIEW
-- DDL: CREATE VIEW menyimpan definisi query sebagai view.

CREATE VIEW v_rekap_cabang AS
SELECT
    b.branch_no,
    b.city,
    p.type,
    COUNT(l.lease_no) AS total_transaksi,
    SUM(l.rent_paid) AS total_pendapatan
FROM branch b
JOIN property_for_rent p
    ON b.branch_no = p.branch_no
JOIN lease l
    ON p.property_no = l.property_no
GROUP BY
    b.branch_no,
    b.city,
    p.type;


-- E. MEMBUAT MATERIALIZED VIEW PEMBANDING

CREATE MATERIALIZED VIEW mv_rekap_cabang AS
SELECT
    b.branch_no,
    b.city,
    p.type,
    COUNT(l.lease_no) AS total_transaksi,
    SUM(l.rent_paid) AS total_pendapatan
FROM branch b
JOIN property_for_rent p
    ON b.branch_no = p.branch_no
JOIN lease l
    ON p.property_no = l.property_no
GROUP BY
    b.branch_no,
    b.city,
    p.type;


-- F. MEMPERBARUI STATISTIK DAN MEMERIKSA DATA

ANALYZE branch;
ANALYZE property_for_rent;
ANALYZE lease;

SELECT
    (SELECT COUNT(*) FROM branch) AS total_cabang,
    (SELECT COUNT(*) FROM property_for_rent) AS total_properti,
    (SELECT COUNT(*) FROM lease) AS total_transaksi;


-- ============================================================
-- PRAKTIKUM PERTEMUAN 11
-- ============================================================

-- PRAKTIK 1: MENGAMBIL BASELINE
-- Catat Planning Time, Execution Time, Total Cost, Rows, Loops,
-- dan Buffers dari hasil execution plan.

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT *
FROM v_rekap_cabang
WHERE city = 'London';


-- PRAKTIK 2: MEMERIKSA HASIL VIEW AWAL

SELECT *
FROM v_rekap_cabang
WHERE city = 'London'
ORDER BY branch_no, type;


-- PRAKTIK 3: MEMBUAT VIEW OPTIMASI DENGAN EARLY AGGREGATION
-- Transaksi diringkas per properti sebelum JOIN ke tabel lain.

CREATE OR REPLACE VIEW v_rekap_cabang_opt AS
WITH rekap_lease AS (
    SELECT
        property_no,
        COUNT(*) AS total_transaksi,
        SUM(rent_paid) AS total_pendapatan
    FROM lease
    GROUP BY property_no
)
SELECT
    b.branch_no,
    b.city,
    p.type,
    SUM(rl.total_transaksi) AS total_transaksi,
    SUM(rl.total_pendapatan) AS total_pendapatan
FROM branch b
JOIN property_for_rent p
    ON b.branch_no = p.branch_no
JOIN rekap_lease rl
    ON p.property_no = rl.property_no
GROUP BY
    b.branch_no,
    b.city,
    p.type;


-- Uji execution plan setelah optimasi.

EXPLAIN (ANALYZE, BUFFERS, VERBOSE)
SELECT *
FROM v_rekap_cabang_opt
WHERE city = 'London';


-- PRAKTIK 4: MEMBANDINGKAN HASIL KEDUA VIEW

SELECT *
FROM v_rekap_cabang
WHERE city = 'London'
ORDER BY branch_no, type;

SELECT *
FROM v_rekap_cabang_opt
WHERE city = 'London'
ORDER BY branch_no, type;


-- PRAKTIK 5: VALIDASI KESETARAAN HASIL
-- Jika query ini tidak menghasilkan baris, hasil kedua view setara
-- untuk kondisi pengujian city = 'London'.

(
    SELECT *
    FROM v_rekap_cabang
    WHERE city = 'London'

    EXCEPT ALL

    SELECT *
    FROM v_rekap_cabang_opt
    WHERE city = 'London'
)
UNION ALL
(
    SELECT *
    FROM v_rekap_cabang_opt
    WHERE city = 'London'

    EXCEPT ALL

    SELECT *
    FROM v_rekap_cabang
    WHERE city = 'London'
);


-- PRAKTIK 6: PENGUKURAN BERULANG
-- Jalankan masing-masing query lebih dari satu kali.
-- Catat hasil aktual, jangan menyalin angka contoh dari modul.

EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM v_rekap_cabang
WHERE city = 'London';

EXPLAIN (ANALYZE, BUFFERS)
SELECT *
FROM v_rekap_cabang_opt
WHERE city = 'London';


-- PRAKTIK 7: RINGKASAN HASIL
-- Tampilkan hasil akhir untuk diperiksa kembali.

SELECT 'Standard View' AS jenis_view, *
FROM v_rekap_cabang
WHERE city = 'London'
ORDER BY branch_no, type;

SELECT 'Optimized View' AS jenis_view, *
FROM v_rekap_cabang_opt
WHERE city = 'London'
ORDER BY branch_no, type;


-- CATATAN:
-- Tidak ada INSERT/UPDATE/DELETE pada tahap pengujian optimasi.
-- Data sumber dijaga tetap sama agar perbandingan sebelum dan
-- sesudah optimasi berlangsung adil.


explain (analyze, BUFFERS, verbose)
select * from V_REKAP_CABANG
where city = 'London';

select * from V_rekap_cabang 
where city = 'london'
order by branch_no, type;

create or replace
view v_rekap_cabang_opt as 
with rekap_lease as (
select
	property_no,
	count(*) as total_transaksi,
	sum(rent_paid) as total_pendapatan
from
	lease
group by
	property_no
)
select
	b.branch_no,
	b.city,
	p.type,
	sum(rl.total_transaksi) as total_transaksi,
	sum(rl.total_pendapatan) as total_pendapatan
from
	branch b
join property_for_rent p
on
	b.branch_no = p.branch_no
join rekap_lease rl
on
	p.property_no = rl.property_no
	group by
	b.branch_no,
	b.city,
	p.type;

explain (analyze, BUFFERS, verbose)
select * from v_rekap_cabang_opt
where city = 'London';

(
select * from v_rekap_cabang
where city = 'London'
except all 
select * from v_rekap_cabang_opt 
where city = 'London'
)
union all
(
select * from v_rekap_cabang
where city = 'London'
except all 
select * from v_rekap_cabang_opt 
where city = 'London'
)