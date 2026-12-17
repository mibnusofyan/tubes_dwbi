-- =============================================================================
-- 02_view_analitik.sql
-- View di atas star schema:
--   1. View role-playing untuk dim_pendidikan (3 peran) dan dim_pekerjaan (2 peran).
--      Power BI hanya mengizinkan satu relasi aktif antara dua tabel, jadi setiap
--      peran diimpor sebagai "tabel" sendiri dengan nama kolom yang jelas.
--   2. v_studi_mahasiswa: satu baris per mahasiswa, fakta + semua atribut dimensi.
--      Dipakai notebook data mining dan cadangan Looker Studio.
--   3. v_kpi: nilai aktual, target, cakupan data, dan status K1-K6 di tingkat
--      institusi, angkatan, program studi, dan rumpun ISCED. Rumusnya = Tabel 2.9
--      laporan. Status "Data tidak lengkap" bila KPI hanya bisa dihitung dari
--      kurang dari 50% mahasiswa kelompok itu (aturan Bagian 2 untuk K3-K4).
--
-- Jalankan setelah 01_ddl_star_schema.sql:
--   psql -h localhost -U postgres -d dw_pendidikan -v ON_ERROR_STOP=1 -f sql/02_view_analitik.sql
-- =============================================================================

SET client_encoding = 'UTF8';
SET client_min_messages = warning;   -- sembunyikan NOTICE dari DROP ... IF EXISTS

BEGIN;

DROP VIEW IF EXISTS dw.v_kpi;
DROP VIEW IF EXISTS dw.v_studi_mahasiswa;
DROP VIEW IF EXISTS dw.v_dim_pend_sebelumnya;
DROP VIEW IF EXISTS dw.v_dim_pend_ibu;
DROP VIEW IF EXISTS dw.v_dim_pend_ayah;
DROP VIEW IF EXISTS dw.v_dim_pekerjaan_ibu;
DROP VIEW IF EXISTS dw.v_dim_pekerjaan_ayah;


-- =============================================================================
-- 1. VIEW ROLE-PLAYING
-- =============================================================================

CREATE VIEW dw.v_dim_pend_sebelumnya AS
SELECT sk_pendidikan   AS sk_pend_sebelumnya,
       kode_pendidikan AS kode_pend_sebelumnya,
       nama_pendidikan AS nama_pend_sebelumnya,
       jenjang         AS jenjang_pend_sebelumnya,
       urutan_jenjang  AS urutan_jenjang_pend_sebelumnya
FROM dw.dim_pendidikan;

CREATE VIEW dw.v_dim_pend_ibu AS
SELECT sk_pendidikan   AS sk_pend_ibu,
       kode_pendidikan AS kode_pend_ibu,
       nama_pendidikan AS nama_pend_ibu,
       jenjang         AS jenjang_pend_ibu,
       urutan_jenjang  AS urutan_jenjang_pend_ibu
FROM dw.dim_pendidikan;

CREATE VIEW dw.v_dim_pend_ayah AS
SELECT sk_pendidikan   AS sk_pend_ayah,
       kode_pendidikan AS kode_pend_ayah,
       nama_pendidikan AS nama_pend_ayah,
       jenjang         AS jenjang_pend_ayah,
       urutan_jenjang  AS urutan_jenjang_pend_ayah
FROM dw.dim_pendidikan;

CREATE VIEW dw.v_dim_pekerjaan_ibu AS
SELECT sk_pekerjaan       AS sk_pekerjaan_ibu,
       kode_pekerjaan     AS kode_pekerjaan_ibu,
       nama_pekerjaan     AS nama_pekerjaan_ibu,
       kode_kelompok      AS kode_kelompok_pekerjaan_ibu,
       kelompok_pekerjaan AS kelompok_pekerjaan_ibu
FROM dw.dim_pekerjaan;

CREATE VIEW dw.v_dim_pekerjaan_ayah AS
SELECT sk_pekerjaan       AS sk_pekerjaan_ayah,
       kode_pekerjaan     AS kode_pekerjaan_ayah,
       nama_pekerjaan     AS nama_pekerjaan_ayah,
       kode_kelompok      AS kode_kelompok_pekerjaan_ayah,
       kelompok_pekerjaan AS kelompok_pekerjaan_ayah
FROM dw.dim_pekerjaan;

COMMENT ON VIEW dw.v_dim_pend_sebelumnya IS 'Peran dim_pendidikan: kualifikasi sebelum masuk (relasi ke fact.sk_pend_sebelumnya)';
COMMENT ON VIEW dw.v_dim_pend_ibu        IS 'Peran dim_pendidikan: pendidikan ibu (relasi ke fact.sk_pend_ibu)';
COMMENT ON VIEW dw.v_dim_pend_ayah       IS 'Peran dim_pendidikan: pendidikan ayah (relasi ke fact.sk_pend_ayah)';
COMMENT ON VIEW dw.v_dim_pekerjaan_ibu   IS 'Peran dim_pekerjaan: pekerjaan ibu (relasi ke fact.sk_pekerjaan_ibu)';
COMMENT ON VIEW dw.v_dim_pekerjaan_ayah  IS 'Peran dim_pekerjaan: pekerjaan ayah (relasi ke fact.sk_pekerjaan_ayah)';


-- =============================================================================
-- 2. VIEW DATAR PER MAHASISWA
-- =============================================================================

CREATE VIEW dw.v_studi_mahasiswa AS
SELECT
    m.id_mahasiswa,
    -- waktu
    w.tahun_angkatan,
    w.periode_ekonomi,
    w.pengangguran_pct,
    w.inflasi_pct,
    w.pertumbuhan_pdb_pct,
    -- program studi
    p.kode_prodi,
    p.nama_prodi,
    p.waktu_kuliah,
    p.kode_rumpun_isced,
    p.rumpun_isced,
    -- mahasiswa
    m.jenis_kelamin,
    m.usia_masuk,
    m.kelompok_usia,
    m.status_pernikahan,
    m.kewarganegaraan,
    m.kawasan_asal,
    m.internasional,
    m.perantau,
    m.kebutuhan_khusus,
    m.urutan_pilihan,
    -- jalur masuk
    j.kode_jalur,
    j.nama_jalur,
    j.kategori_jalur,
    -- latar belakang pendidikan dan keluarga (dimensi role-playing)
    pd_s.kode_pendidikan     AS kode_pend_sebelumnya,
    pd_s.jenjang             AS jenjang_pend_sebelumnya,
    pd_i.kode_pendidikan     AS kode_pend_ibu,
    pd_i.jenjang             AS jenjang_pend_ibu,
    pd_a.kode_pendidikan     AS kode_pend_ayah,
    pd_a.jenjang             AS jenjang_pend_ayah,
    kj_i.kode_pekerjaan      AS kode_pekerjaan_ibu,
    kj_i.kelompok_pekerjaan  AS kelompok_pekerjaan_ibu,
    kj_a.kode_pekerjaan      AS kode_pekerjaan_ayah,
    kj_a.kelompok_pekerjaan  AS kelompok_pekerjaan_ayah,
    -- finansial
    fi.kode_debitur,
    fi.kode_biaya_lunas,
    fi.kode_beasiswa,
    fi.status_debitur,
    fi.status_biaya_kuliah,
    fi.status_beasiswa,
    -- status akhir
    s.kode_status,
    s.nama_status,
    -- measure
    f.flag_dropout,
    f.flag_lulus_tepat_waktu,
    f.nilai_pend_sebelumnya,
    f.nilai_masuk,
    f.kurikuler_tercatat,
    f.unit_diakui_s1,
    f.unit_diambil_s1,
    f.unit_dievaluasi_s1,
    f.unit_lulus_s1,
    f.unit_tanpa_evaluasi_s1,
    f.nilai_rata_s1,
    f.unit_diakui_s2,
    f.unit_diambil_s2,
    f.unit_dievaluasi_s2,
    f.unit_lulus_s2,
    f.unit_tanpa_evaluasi_s2,
    f.nilai_rata_s2,
    -- hasil data mining
    f.skor_risiko,
    kr.kategori_risiko
FROM dw.fact_studi_mahasiswa       f
JOIN dw.dim_mahasiswa              m    ON m.sk_mahasiswa         = f.sk_mahasiswa
JOIN dw.dim_waktu                  w    ON w.sk_waktu             = f.sk_waktu
JOIN dw.dim_program_studi          p    ON p.sk_prodi             = f.sk_prodi
JOIN dw.dim_jalur_masuk            j    ON j.sk_jalur_masuk       = f.sk_jalur_masuk
JOIN dw.dim_pendidikan             pd_s ON pd_s.sk_pendidikan     = f.sk_pend_sebelumnya
JOIN dw.dim_pendidikan             pd_i ON pd_i.sk_pendidikan     = f.sk_pend_ibu
JOIN dw.dim_pendidikan             pd_a ON pd_a.sk_pendidikan     = f.sk_pend_ayah
JOIN dw.dim_pekerjaan              kj_i ON kj_i.sk_pekerjaan      = f.sk_pekerjaan_ibu
JOIN dw.dim_pekerjaan              kj_a ON kj_a.sk_pekerjaan      = f.sk_pekerjaan_ayah
JOIN dw.dim_finansial              fi   ON fi.sk_finansial        = f.sk_finansial
JOIN dw.dim_status_akademik        s    ON s.sk_status            = f.sk_status
JOIN dw.dim_kategori_risiko        kr   ON kr.sk_kategori_risiko  = f.sk_kategori_risiko;

COMMENT ON VIEW dw.v_studi_mahasiswa IS
    'Satu baris per mahasiswa: measure fakta + atribut semua dimensi. Sumber data untuk data mining.';


-- =============================================================================
-- 3. VIEW KPI
-- =============================================================================

CREATE VIEW dw.v_kpi AS
WITH dasar AS (
    SELECT
        w.tahun_angkatan,
        p.nama_prodi,
        p.rumpun_isced,
        f.jumlah_mahasiswa,
        f.flag_dropout,
        f.flag_lulus_tepat_waktu,
        f.nilai_rata_s1,
        f.nilai_rata_s2,
        f.unit_lulus_s1,
        f.unit_lulus_s2,
        f.unit_diambil_s1,
        f.unit_diambil_s2,
        fi.kode_biaya_lunas,
        s.kode_status,
        f.kurikuler_tercatat,
        f.skor_risiko,
        kr.dihitung_berisiko
    FROM dw.fact_studi_mahasiswa     f
    JOIN dw.dim_waktu                w  ON w.sk_waktu            = f.sk_waktu
    JOIN dw.dim_program_studi        p  ON p.sk_prodi            = f.sk_prodi
    JOIN dw.dim_finansial            fi ON fi.sk_finansial       = f.sk_finansial
    JOIN dw.dim_status_akademik      s  ON s.sk_status           = f.sk_status
    JOIN dw.dim_kategori_risiko      kr ON kr.sk_kategori_risiko = f.sk_kategori_risiko
),
agregat AS (
    SELECT
        CASE
            WHEN GROUPING(tahun_angkatan) = 0 THEN 'Angkatan'
            WHEN GROUPING(nama_prodi)     = 0 THEN 'Program studi'
            WHEN GROUPING(rumpun_isced)   = 0 THEN 'Rumpun ISCED'
            ELSE 'Institusi'
        END AS tingkat,
        CASE
            WHEN GROUPING(tahun_angkatan) = 0 THEN COALESCE(tahun_angkatan::text, 'Tidak diketahui')
            WHEN GROUPING(nama_prodi)     = 0 THEN nama_prodi
            WHEN GROUPING(rumpun_isced)   = 0 THEN rumpun_isced
            ELSE 'Semua mahasiswa'
        END AS kelompok,
        SUM(jumlah_mahasiswa) AS jumlah_mahasiswa,
        -- cakupan data K3-K4: % mahasiswa yang data kurikulernya tercatat
        100.0 * COALESCE(SUM(jumlah_mahasiswa) FILTER (WHERE kurikuler_tercatat), 0)
            / NULLIF(SUM(jumlah_mahasiswa), 0) AS cakupan_kurikuler,
        -- cakupan data K6: % mahasiswa belum lulus yang sudah punya skor risiko dari model
        100.0 * COALESCE(SUM(jumlah_mahasiswa) FILTER (WHERE kode_status = 'Enrolled' AND skor_risiko IS NOT NULL), 0)
            / NULLIF(SUM(jumlah_mahasiswa) FILTER (WHERE kode_status = 'Enrolled'), 0) AS cakupan_model,
        -- K1 tingkat kelulusan tepat waktu (%)
        100.0 * SUM(flag_lulus_tepat_waktu) / NULLIF(SUM(jumlah_mahasiswa), 0) AS k1,
        -- K2 angka putus studi (%)
        100.0 * SUM(flag_dropout) / NULLIF(SUM(jumlah_mahasiswa), 0) AS k2,
        -- K3 rata-rata nilai semester 1-2 (skala 0-20); nilai NULL tidak dihitung
        (COALESCE(SUM(nilai_rata_s1), 0) + COALESCE(SUM(nilai_rata_s2), 0))
            / NULLIF(COUNT(nilai_rata_s1) + COUNT(nilai_rata_s2), 0) AS k3,
        -- K4 rasio kelulusan unit kurikuler (%)
        100.0 * (COALESCE(SUM(unit_lulus_s1), 0) + COALESCE(SUM(unit_lulus_s2), 0))
            / NULLIF(COALESCE(SUM(unit_diambil_s1), 0) + COALESCE(SUM(unit_diambil_s2), 0), 0) AS k4,
        -- K5 mahasiswa tanpa tunggakan biaya kuliah (%)
        100.0 * COALESCE(SUM(jumlah_mahasiswa) FILTER (WHERE kode_biaya_lunas = 1), 0)
            / NULLIF(SUM(jumlah_mahasiswa), 0) AS k5,
        -- K6 mahasiswa belum lulus yang diprediksi berisiko (%), dari mahasiswa belum lulus yang sudah dinilai model
        100.0 * COALESCE(SUM(jumlah_mahasiswa) FILTER (WHERE kode_status = 'Enrolled' AND dihitung_berisiko), 0)
            / NULLIF(SUM(jumlah_mahasiswa) FILTER (WHERE kode_status = 'Enrolled' AND skor_risiko IS NOT NULL), 0) AS k6
    FROM dasar
    GROUP BY GROUPING SETS ((), (tahun_angkatan), (nama_prodi), (rumpun_isced))
)
SELECT
    a.tingkat,
    a.kelompok,
    a.jumlah_mahasiswa,
    t.kode_kpi,
    t.nama_kpi,
    t.satuan,
    t.arah,
    t.target,
    ROUND(v.nilai, 2) AS nilai_aktual,
    ROUND(v.cakupan, 1) AS cakupan_data_pct,
    CASE
        WHEN v.nilai IS NULL THEN 'Belum dihitung'
        WHEN v.cakupan < 50 THEN 'Data tidak lengkap'
        WHEN (t.arah = '>=' AND v.nilai >= t.target)
          OR (t.arah = '<=' AND v.nilai <= t.target) THEN 'Tercapai'
        ELSE 'Tidak tercapai'
    END AS status_kpi
FROM agregat a
CROSS JOIN LATERAL (VALUES ('K1', a.k1, 100.0), ('K2', a.k2, 100.0),
                           ('K3', a.k3, a.cakupan_kurikuler), ('K4', a.k4, a.cakupan_kurikuler),
                           ('K5', a.k5, 100.0), ('K6', a.k6, a.cakupan_model)) AS v (kode_kpi, nilai, cakupan)
JOIN dw.ref_target_kpi t ON t.kode_kpi = v.kode_kpi;

COMMENT ON VIEW dw.v_kpi IS
    'Nilai aktual, target, cakupan data, dan status K1-K6 per tingkat (Institusi, Angkatan, Program studi, Rumpun ISCED). Status dihitung dari nilai sebelum dibulatkan; Data tidak lengkap bila cakupan data < 50%.';

COMMIT;
