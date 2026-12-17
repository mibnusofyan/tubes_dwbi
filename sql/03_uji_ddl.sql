-- =============================================================================
-- 03_uji_ddl.sql
-- Uji constraint star schema: grain, foreign key, NOT NULL, CHECK, dan baris bawaan.
-- Setiap uji mencoba satu perubahan, lalu mencocokkan kode error PostgreSQL
-- (SQLSTATE) dengan yang diharapkan:
--   00000 berhasil, 23502 NOT NULL, 23503 foreign key, 23505 unique/PK, 23514 CHECK.
-- Semua perubahan dibatalkan (ROLLBACK) di akhir, jadi aman dijalankan kapan saja,
-- termasuk setelah data dimuat ETL. Kunci data uji memakai angka besar
-- (2000000001 dst.) agar tidak bentrok dengan data asli.
--
-- Jalankan: psql -h localhost -U postgres -d dw_pendidikan -f sql/03_uji_ddl.sql
-- Hasil yang diharapkan: semua uji berstatus LULUS.
-- =============================================================================

SET client_encoding = 'UTF8';

BEGIN;

-- Fungsi bantu sementara: menjalankan satu perintah dan melaporkan SQLSTATE-nya.
-- Perintah yang berhasil pun dibatalkan, sehingga uji satu tidak memengaruhi uji lain.
CREATE FUNCTION pg_temp.uji(perintah text, sqlstate_harapan text)
RETURNS TABLE (hasil text, sqlstate_aktual text, constraint_aktual text)
LANGUAGE plpgsql
AS $$
DECLARE
    v_state text;
    v_con   text;
BEGIN
    BEGIN
        EXECUTE perintah;
        v_state := '00000';
        RAISE EXCEPTION 'batalkan efek perintah yang berhasil';
    EXCEPTION WHEN OTHERS THEN
        IF v_state IS NULL THEN
            GET STACKED DIAGNOSTICS v_state = RETURNED_SQLSTATE,
                                    v_con   = CONSTRAINT_NAME;
        END IF;
    END;
    RETURN QUERY
        SELECT CASE WHEN v_state = sqlstate_harapan THEN 'LULUS' ELSE 'GAGAL' END,
               v_state,
               NULLIF(v_con, '');
END;
$$;

-- Data uji: dua mahasiswa. Dimensi lain memakai anggota "Tidak diketahui" (kunci 0).
INSERT INTO dw.dim_mahasiswa (sk_mahasiswa, id_mahasiswa, jenis_kelamin, usia_masuk, kelompok_usia,
                              urutan_kelompok_usia, status_pernikahan, kewarganegaraan, kawasan_asal,
                              internasional, perantau, kebutuhan_khusus, urutan_pilihan)
VALUES (2000000001, 2000000001, 'Perempuan', 19, '17-19', 1, 'Lajang', 'Portugal', 'Portugal',
        'Tidak', 'Tidak', 'Tidak', 1),
       (2000000002, 2000000002, 'Laki-laki', 21, '20-22', 2, 'Lajang', 'Portugal', 'Portugal',
        'Tidak', 'Ya (perantau)', 'Tidak', 2);

-- Baris fakta valid. Semester 2 tanpa unit lulus -> nilai NULL (aturan ETL 7).
-- sk_kategori_risiko dan jumlah_mahasiswa sengaja tidak diisi untuk menguji nilai default.
INSERT INTO dw.fact_studi_mahasiswa (
    sk_mahasiswa, sk_waktu, sk_prodi, sk_jalur_masuk, sk_pend_sebelumnya, sk_pend_ibu, sk_pend_ayah,
    sk_pekerjaan_ibu, sk_pekerjaan_ayah, sk_finansial, sk_status,
    flag_dropout, flag_lulus_tepat_waktu, nilai_pend_sebelumnya, nilai_masuk, kurikuler_tercatat,
    unit_diakui_s1, unit_diambil_s1, unit_dievaluasi_s1, unit_lulus_s1, unit_tanpa_evaluasi_s1, nilai_rata_s1,
    unit_diakui_s2, unit_diambil_s2, unit_dievaluasi_s2, unit_lulus_s2, unit_tanpa_evaluasi_s2, nilai_rata_s2)
VALUES (2000000001, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
        1, 0, 122.0, 127.3, TRUE,
        0, 6, 8, 5, 0, 13.4000,
        0, 6, 6, 0, 0, NULL);

CREATE TEMP TABLE hasil_uji AS
SELECT t.no, t.kelompok, t.uji, t.harapan, r.hasil, r.sqlstate_aktual, r.constraint_aktual
FROM (VALUES
    -- Baris bawaan dan nilai default
    (1, 'Baris bawaan', 'Anggota Tidak diketahui (kunci 0) ada di 7 dimensi berkode dan 4 kategori risiko tersedia',
        $q$DO $d$ BEGIN
            IF (SELECT count(*) FROM dw.dim_waktu WHERE sk_waktu = 0)
             + (SELECT count(*) FROM dw.dim_program_studi WHERE sk_prodi = 0)
             + (SELECT count(*) FROM dw.dim_jalur_masuk WHERE sk_jalur_masuk = 0)
             + (SELECT count(*) FROM dw.dim_pendidikan WHERE sk_pendidikan = 0)
             + (SELECT count(*) FROM dw.dim_pekerjaan WHERE sk_pekerjaan = 0)
             + (SELECT count(*) FROM dw.dim_finansial WHERE sk_finansial = 0)
             + (SELECT count(*) FROM dw.dim_status_akademik WHERE sk_status = 0) <> 7
             OR (SELECT count(*) FROM dw.dim_kategori_risiko) <> 4 THEN
                RAISE EXCEPTION 'baris bawaan tidak lengkap';
            END IF;
        END $d$$q$, '00000'),
    (2, 'Baris bawaan', 'Default fakta: jumlah_mahasiswa = 1 dan kategori risiko = 0 (Belum dinilai)',
        $q$DO $d$ BEGIN
            IF (SELECT jumlah_mahasiswa = 1 AND sk_kategori_risiko = 0
                FROM dw.fact_studi_mahasiswa WHERE sk_mahasiswa = 2000000001) IS NOT TRUE THEN
                RAISE EXCEPTION 'nilai default salah';
            END IF;
        END $d$$q$, '00000'),
    (3, 'Aturan ETL 8', 'Mahasiswa tanpa data kurikuler (semua measure kurikuler NULL) diterima',
        $$INSERT INTO dw.fact_studi_mahasiswa (sk_mahasiswa, sk_waktu, sk_prodi, sk_jalur_masuk,
              sk_pend_sebelumnya, sk_pend_ibu, sk_pend_ayah, sk_pekerjaan_ibu, sk_pekerjaan_ayah,
              sk_finansial, sk_status, flag_dropout, flag_lulus_tepat_waktu, nilai_pend_sebelumnya,
              nilai_masuk, kurikuler_tercatat)
          VALUES (2000000002, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 133.1, 130.0, FALSE)$$, '00000'),

    -- Grain dan foreign key
    (4, 'Grain', 'Satu mahasiswa tidak boleh punya dua baris fakta',
        $$INSERT INTO dw.fact_studi_mahasiswa SELECT * FROM dw.fact_studi_mahasiswa WHERE sk_mahasiswa = 2000000001$$, '23505'),
    (5, 'Foreign key', 'sk_prodi yang tidak ada di dim_program_studi ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET sk_prodi = 32767 WHERE sk_mahasiswa = 2000000001$$, '23503'),
    (6, 'Foreign key', 'Role-playing: sk_pend_ibu yang tidak ada di dim_pendidikan ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET sk_pend_ibu = 32767 WHERE sk_mahasiswa = 2000000001$$, '23503'),
    (7, 'Foreign key', 'sk_kategori_risiko yang tidak ada ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET sk_kategori_risiko = 9 WHERE sk_mahasiswa = 2000000001$$, '23503'),
    (8, 'Foreign key', 'Baris dimensi yang masih dipakai fakta tidak bisa dihapus',
        $$DELETE FROM dw.dim_program_studi WHERE sk_prodi = 0$$, '23503'),
    (9, 'NOT NULL', 'Kunci dimensi pada fakta wajib terisi',
        $$UPDATE dw.fact_studi_mahasiswa SET sk_status = NULL WHERE sk_mahasiswa = 2000000001$$, '23502'),

    -- CHECK pada measure
    (10, 'CHECK measure', 'jumlah_mahasiswa harus 1',
        $$UPDATE dw.fact_studi_mahasiswa SET jumlah_mahasiswa = 2 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (11, 'CHECK measure', 'flag_dropout hanya 0 atau 1',
        $$UPDATE dw.fact_studi_mahasiswa SET flag_dropout = 2 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (12, 'CHECK measure', 'Mahasiswa tidak bisa putus studi dan lulus tepat waktu sekaligus',
        $$UPDATE dw.fact_studi_mahasiswa SET flag_lulus_tepat_waktu = 1 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (13, 'CHECK measure', 'Nilai masuk di luar skala 0-200 ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET nilai_masuk = 250 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (14, 'CHECK measure', 'Unit lulus tidak boleh melebihi unit diambil',
        $$UPDATE dw.fact_studi_mahasiswa SET unit_lulus_s1 = 7 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (15, 'CHECK measure', 'Hitungan unit tidak boleh negatif',
        $$UPDATE dw.fact_studi_mahasiswa SET unit_dievaluasi_s2 = -1 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (16, 'CHECK measure', 'Nilai semester 0 ditolak (harus NULL)',
        $$UPDATE dw.fact_studi_mahasiswa SET nilai_rata_s1 = 0 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (17, 'CHECK measure', 'Nilai semester di atas 20 ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET nilai_rata_s1 = 21 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (18, 'CHECK measure', 'Skor risiko di luar 0-1 ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET skor_risiko = 1.5 WHERE sk_mahasiswa = 2000000001$$, '23514'),

    -- CHECK aturan ETL 7 dan 8
    (19, 'Aturan ETL 7', 'Ada nilai semester padahal unit lulus 0 -> ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET unit_lulus_s1 = 0 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (20, 'Aturan ETL 7', 'Nilai semester kosong padahal ada unit lulus -> ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET nilai_rata_s1 = NULL WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (21, 'Aturan ETL 8', 'Ditandai tanpa data kurikuler tetapi measure kurikuler terisi -> ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET kurikuler_tercatat = FALSE WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (22, 'Aturan ETL 8', 'Ditandai punya data kurikuler tetapi hitungan unit kosong -> ditolak',
        $$UPDATE dw.fact_studi_mahasiswa SET unit_diambil_s2 = NULL WHERE sk_mahasiswa = 2000000001$$, '23514'),

    -- Constraint pada dimensi dan tabel referensi
    (23, 'Dimensi', 'dim_waktu: smart key harus sama dengan tahun angkatan',
        $$INSERT INTO dw.dim_waktu VALUES (2098, 2099, '2099/2100', 'Uji', 9,
              99.99, 99.99, 99.99, 99.9, 99.9, 99.99, 0)$$, '23514'),
    (24, 'Dimensi', 'dim_waktu: tahun angkatan wajib punya indikator makro lengkap',
        $$INSERT INTO dw.dim_waktu (sk_waktu, tahun_angkatan, tahun_akademik, periode_ekonomi, urutan_periode)
          VALUES (2099, 2099, '2099/2100', 'Uji', 9)$$, '23514'),
    (25, 'Dimensi', 'dim_program_studi: kode prodi (natural key) tidak boleh ganda',
        $$INSERT INTO dw.dim_program_studi VALUES (32001, -1, 'Ganda', 'Duplicate', 'Siang', 99, 'Uji', 'Test')$$, '23505'),
    (26, 'Dimensi', 'dim_finansial: kombinasi kode tidak boleh ganda',
        $$INSERT INTO dw.dim_finansial VALUES (32001, -1, -1, -1, 'Ganda', 'Ganda', 'Ganda')$$, '23505'),
    (27, 'Dimensi', 'dim_finansial: kode biner hanya -1, 0, atau 1',
        $$INSERT INTO dw.dim_finansial VALUES (32001, 2, 0, 0, 'Uji', 'Uji', 'Uji')$$, '23514'),
    (28, 'Dimensi', 'dim_mahasiswa: usia masuk di luar 15-99 tahun ditolak',
        $$UPDATE dw.dim_mahasiswa SET usia_masuk = 12 WHERE sk_mahasiswa = 2000000001$$, '23514'),
    (29, 'Referensi', 'ref_target_kpi: arah hanya >= atau <=',
        $$INSERT INTO dw.ref_target_kpi VALUES ('KX', 'Uji', 'Uji', 'Uji', '%', '=', 1, 'Uji')$$, '23514')
) AS t (no, kelompok, uji, perintah, harapan)
CROSS JOIN LATERAL pg_temp.uji(t.perintah, t.harapan) AS r;

-- Hasil per uji. Di pgAdmin: blok dan jalankan seluruh skrip kecuali baris ROLLBACK
-- terakhir untuk melihat tabel hasil, lalu jalankan ROLLBACK.
SELECT no, kelompok, uji, harapan, sqlstate_aktual AS aktual, constraint_aktual AS constraint, hasil
FROM hasil_uji
ORDER BY no;

SELECT count(*) AS jumlah_uji,
       count(*) FILTER (WHERE hasil = 'LULUS') AS lulus,
       count(*) FILTER (WHERE hasil = 'GAGAL') AS gagal
FROM hasil_uji;

ROLLBACK;
