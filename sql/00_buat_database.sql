-- =============================================================================
-- 00_buat_database.sql
-- Membuat database data warehouse. Cukup dijalankan sekali.
--
-- psql   : psql -h localhost -U postgres -d postgres -f sql/00_buat_database.sql
-- pgAdmin: buka Query Tool pada database "postgres", lalu jalankan perintah
--          CREATE DATABASE di bawah (tanpa baris \gexec).
-- =============================================================================

-- Hanya membuat database bila belum ada (\gexec adalah perintah psql).
SELECT 'CREATE DATABASE dw_pendidikan ENCODING ''UTF8'' TEMPLATE template0'
WHERE NOT EXISTS (SELECT 1 FROM pg_database WHERE datname = 'dw_pendidikan')
\gexec

COMMENT ON DATABASE dw_pendidikan IS
    'Data warehouse Tugas Besar DWBI 2026 - keberhasilan studi mahasiswa (studi kasus Pendidikan)';
