-- Nama : Muhamad Arip Purnama
-- NIM  : 2507075
-- MATAKULIAH : PRAKTIKUM RABD 07


-- 1. Buat tabel dan isi data dummy
CREATE TABLE student (
    student_id SERIAL PRIMARY KEY,
    name VARCHAR(100),
    major VARCHAR(50)
);

INSERT INTO student (name, major)
SELECT 
    'Mahasiswa ' || i,
    (ARRAY['CS', 'IT', 'IS', 'SE', 'DS'])[1 + (i % 5)]
FROM generate_series(1, 1000) AS i;

CREATE TABLE course (
    course_id SERIAL PRIMARY KEY,
    course_name VARCHAR(100),
    credits INT
);

INSERT INTO course (course_name, credits)
SELECT 
    'Mata Kuliah ' || i,
    2 + (i % 3)
FROM generate_series(1, 50) AS i;

CREATE TABLE grade_report (
    report_id SERIAL PRIMARY KEY,
    student_id INT REFERENCES student(student_id),
    course_id INT REFERENCES course(course_id),
    semester VARCHAR(20),
    grade NUMERIC(5,2)
);

INSERT INTO grade_report (student_id, course_id, semester, grade)
SELECT 
    1 + (floor(random() * 1000))::int,
    1 + (floor(random() * 50))::int,
    'Semester ' || (1 + (i % 8)),
    round((50 + random() * 50)::numeric, 2)
FROM generate_series(1, 50000) AS i;

-- 2. Buat Standard View
CREATE VIEW v_rekap_ipk_jurusan AS
SELECT 
    s.major,
    g.semester,
    COUNT(g.grade) AS jumlah_nilai,
    ROUND(AVG(g.grade), 2) AS rata_rata_nilai
FROM student s
JOIN grade_report g 
    ON s.student_id = g.student_id
GROUP BY 
    s.major, 
    g.semester;

-- 3. Baseline EXPLAIN ANALYZE
EXPLAIN ANALYZE 
SELECT * FROM v_rekap_ipk_jurusan 
WHERE major = 'CS';

-- 4. Buat Materialized View dan Index
CREATE MATERIALIZED VIEW mv_rekap_ipk_jurusan AS
SELECT 
    s.major,
    g.semester,
    COUNT(g.grade) AS jumlah_nilai,
    ROUND(AVG(g.grade), 2) AS rata_rata_nilai
FROM student s
JOIN grade_report g 
    ON s.student_id = g.student_id
GROUP BY 
    s.major, 
    g.semester;

CREATE INDEX idx_mv_rekap_major ON mv_rekap_ipk_jurusan(major);

-- 5. Optimasi EXPLAIN ANALYZE
EXPLAIN ANALYZE 
SELECT * FROM mv_rekap_ipk_jurusan 
WHERE major = 'CS';


SELECT * FROM v_rekap_ipk_jurusan