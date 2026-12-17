-- =============================================================================
-- 01_ddl_star_schema.sql
-- Star schema data warehouse "Keberhasilan Studi Mahasiswa"
-- Tugas Besar DWBI 2026 - studi kasus Pendidikan (Bagian 4 laporan)
--
-- RDBMS    : PostgreSQL (diuji di PostgreSQL 18.1; butuh versi 11 ke atas)
-- Database : dw_pendidikan (dibuat oleh 00_buat_database.sql)
-- Jalankan : psql -h localhost -U postgres -d dw_pendidikan -v ON_ERROR_STOP=1 -f sql/01_ddl_star_schema.sql
--            atau buka di Query Tool pgAdmin pada database dw_pendidikan, lalu Execute.
--
-- PERHATIAN: skrip ini MENGHAPUS schema staging dan dw beserta seluruh isinya,
-- lalu membuatnya ulang dari nol. Setelah itu muat ulang data dengan job ETL.
--
-- Isi:
--   1. Schema staging : tabel pendaratan data mentah (diisi transformasi t01)
--   2. Schema dw      : 9 tabel dimensi, 1 tabel referensi KPI, 1 tabel fakta
--   3. Index kolom FK pada tabel fakta
--   4. Prosedur pengisi baris bawaan (anggota "Tidak diketahui" dan kategori risiko)
--
-- Konvensi:
--   sk_*  surrogate key. Kunci 0 selalu berarti "Tidak diketahui".
--   Natural key bernilai -1 menandai anggota "Tidak diketahui" pada dimensi berkode.
--   Semua dimensi memakai SCD tipe 1 (ditimpa saat dimuat ulang).
-- =============================================================================

SET client_encoding = 'UTF8';
SET client_min_messages = warning;   -- sembunyikan NOTICE dari DROP ... IF EXISTS

BEGIN;

DROP SCHEMA IF EXISTS dw CASCADE;
DROP SCHEMA IF EXISTS staging CASCADE;

CREATE SCHEMA staging;
CREATE SCHEMA dw;

COMMENT ON SCHEMA staging IS 'Area pendaratan data mentah hasil ekstraksi ETL, sebelum dibersihkan dan dimuat ke schema dw';
COMMENT ON SCHEMA dw      IS 'Data warehouse: star schema keberhasilan studi mahasiswa';


-- =============================================================================
-- 1. STAGING
-- =============================================================================

-- Salinan data utama (UCI #697) dengan nama kolom yang sudah dirapikan (aturan ETL 1-3).
-- Tipe dibiarkan longgar (NUMERIC tanpa presisi) agar nilai asli tersimpan apa adanya.
CREATE TABLE staging.stg_mahasiswa (
    id_mahasiswa             INTEGER      NOT NULL,
    kode_status_pernikahan   SMALLINT,
    kode_jalur_masuk         SMALLINT,
    urutan_pilihan           SMALLINT,
    kode_prodi               SMALLINT,
    kode_waktu_kuliah        SMALLINT,
    kode_pend_sebelumnya     SMALLINT,
    nilai_pend_sebelumnya    NUMERIC,
    kode_kewarganegaraan     SMALLINT,
    kode_pend_ibu            SMALLINT,
    kode_pend_ayah           SMALLINT,
    kode_pekerjaan_ibu       SMALLINT,
    kode_pekerjaan_ayah      SMALLINT,
    nilai_masuk              NUMERIC,
    kode_perantau            SMALLINT,
    kode_kebutuhan_khusus    SMALLINT,
    kode_debitur             SMALLINT,
    kode_biaya_lunas         SMALLINT,
    kode_jenis_kelamin       SMALLINT,
    kode_beasiswa            SMALLINT,
    usia_masuk               SMALLINT,
    kode_internasional       SMALLINT,
    unit_diakui_s1           SMALLINT,
    unit_diambil_s1          SMALLINT,
    unit_dievaluasi_s1       SMALLINT,
    unit_lulus_s1            SMALLINT,
    nilai_rata_s1            NUMERIC,
    unit_tanpa_evaluasi_s1   SMALLINT,
    unit_diakui_s2           SMALLINT,
    unit_diambil_s2          SMALLINT,
    unit_dievaluasi_s2       SMALLINT,
    unit_lulus_s2            SMALLINT,
    nilai_rata_s2            NUMERIC,
    unit_tanpa_evaluasi_s2   SMALLINT,
    pengangguran_pct         NUMERIC,
    inflasi_pct              NUMERIC,
    pertumbuhan_pdb_pct      NUMERIC,
    status_akhir             VARCHAR(20),
    waktu_muat               TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT pk_stg_mahasiswa PRIMARY KEY (id_mahasiswa)
);

COMMENT ON TABLE staging.stg_mahasiswa IS
    'Salinan data utama UCI #697 (data.csv) per baris sumber. Komentar kolom = nama kolom asli.';
COMMENT ON COLUMN staging.stg_mahasiswa.id_mahasiswa           IS 'Nomor baris di data.csv (dibuat oleh langkah Add sequence)';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_status_pernikahan IS 'Marital status';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_jalur_masuk       IS 'Application mode';
COMMENT ON COLUMN staging.stg_mahasiswa.urutan_pilihan         IS 'Application order';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_prodi             IS 'Course';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_waktu_kuliah      IS 'Daytime/evening attendance (nama asli mengandung karakter tab)';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_pend_sebelumnya   IS 'Previous qualification';
COMMENT ON COLUMN staging.stg_mahasiswa.nilai_pend_sebelumnya  IS 'Previous qualification (grade)';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_kewarganegaraan   IS 'Nacionality (typo di sumber)';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_pend_ibu          IS 'Mother''s qualification';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_pend_ayah         IS 'Father''s qualification';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_pekerjaan_ibu     IS 'Mother''s occupation';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_pekerjaan_ayah    IS 'Father''s occupation';
COMMENT ON COLUMN staging.stg_mahasiswa.nilai_masuk            IS 'Admission grade';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_perantau          IS 'Displaced';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_kebutuhan_khusus  IS 'Educational special needs';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_debitur           IS 'Debtor';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_biaya_lunas       IS 'Tuition fees up to date';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_jenis_kelamin     IS 'Gender';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_beasiswa          IS 'Scholarship holder';
COMMENT ON COLUMN staging.stg_mahasiswa.usia_masuk             IS 'Age at enrollment';
COMMENT ON COLUMN staging.stg_mahasiswa.kode_internasional     IS 'International';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_diakui_s1         IS 'Curricular units 1st sem (credited)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_diambil_s1        IS 'Curricular units 1st sem (enrolled)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_dievaluasi_s1     IS 'Curricular units 1st sem (evaluations)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_lulus_s1          IS 'Curricular units 1st sem (approved)';
COMMENT ON COLUMN staging.stg_mahasiswa.nilai_rata_s1          IS 'Curricular units 1st sem (grade)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_tanpa_evaluasi_s1 IS 'Curricular units 1st sem (without evaluations)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_diakui_s2         IS 'Curricular units 2nd sem (credited)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_diambil_s2        IS 'Curricular units 2nd sem (enrolled)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_dievaluasi_s2     IS 'Curricular units 2nd sem (evaluations)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_lulus_s2          IS 'Curricular units 2nd sem (approved)';
COMMENT ON COLUMN staging.stg_mahasiswa.nilai_rata_s2          IS 'Curricular units 2nd sem (grade)';
COMMENT ON COLUMN staging.stg_mahasiswa.unit_tanpa_evaluasi_s2 IS 'Curricular units 2nd sem (without evaluations)';
COMMENT ON COLUMN staging.stg_mahasiswa.pengangguran_pct       IS 'Unemployment rate';
COMMENT ON COLUMN staging.stg_mahasiswa.inflasi_pct            IS 'Inflation rate';
COMMENT ON COLUMN staging.stg_mahasiswa.pertumbuhan_pdb_pct    IS 'GDP';
COMMENT ON COLUMN staging.stg_mahasiswa.status_akhir           IS 'Target (Dropout / Enrolled / Graduate)';
COMMENT ON COLUMN staging.stg_mahasiswa.waktu_muat             IS 'Waktu baris dimuat ke staging';


-- =============================================================================
-- 2. DIMENSI
-- =============================================================================

-- 2.1 Waktu: satu baris per tahun angkatan. Sumber: data pendukung World Bank.
--     Kuncinya smart key berupa tahun (praktik umum untuk dimensi waktu).
CREATE TABLE dw.dim_waktu (
    sk_waktu              SMALLINT      NOT NULL,
    tahun_angkatan        SMALLINT,
    tahun_akademik        VARCHAR(20)   NOT NULL,
    periode_ekonomi       VARCHAR(60)   NOT NULL,
    urutan_periode        SMALLINT      NOT NULL,
    pengangguran_pct      NUMERIC(5,2),
    inflasi_pct           NUMERIC(5,2),
    pertumbuhan_pdb_pct   NUMERIC(5,2),
    pengangguran_dataset  NUMERIC(4,1),
    inflasi_dataset       NUMERIC(4,1),
    pdb_dataset           NUMERIC(5,2),
    jarak_pemetaan        NUMERIC(5,2),
    CONSTRAINT pk_dim_waktu PRIMARY KEY (sk_waktu),
    CONSTRAINT uq_dim_waktu_tahun UNIQUE (tahun_angkatan),
    CONSTRAINT uq_dim_waktu_kunci_makro UNIQUE (pengangguran_dataset, inflasi_dataset, pdb_dataset),
    CONSTRAINT ck_dim_waktu_smart_key CHECK (
        (sk_waktu = 0 AND tahun_angkatan IS NULL)
        OR (sk_waktu = tahun_angkatan AND tahun_angkatan BETWEEN 1990 AND 2100)),
    CONSTRAINT ck_dim_waktu_makro_lengkap CHECK (
        sk_waktu = 0
        OR num_nulls(pengangguran_pct, inflasi_pct, pertumbuhan_pdb_pct,
                     pengangguran_dataset, inflasi_dataset, pdb_dataset) = 0),
    CONSTRAINT ck_dim_waktu_jarak CHECK (jarak_pemetaan >= 0)
);

COMMENT ON TABLE dw.dim_waktu IS
    'Dimensi waktu, grain = tahun angkatan (2008-2017). Sumber: data pendukung World Bank + pemetaan kolom makro data utama.';
COMMENT ON COLUMN dw.dim_waktu.sk_waktu             IS 'Surrogate key berupa tahun angkatan (smart key, mis. 2008); 0 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_waktu.tahun_angkatan       IS 'Tahun masuk hasil pemetaan indikator makro (NULL hanya untuk anggota Tidak diketahui)';
COMMENT ON COLUMN dw.dim_waktu.tahun_akademik       IS 'Tahun akademik, mis. 2008/2009';
COMMENT ON COLUMN dw.dim_waktu.periode_ekonomi      IS 'Krisis finansial global (2008-2010), krisis utang/Troika (2011-2014), pemulihan (2015-2017)';
COMMENT ON COLUMN dw.dim_waktu.urutan_periode       IS 'Urutan tampil periode ekonomi (untuk Sort by column di dashboard)';
COMMENT ON COLUMN dw.dim_waktu.pengangguran_pct     IS 'Tingkat pengangguran Portugal, % angkatan kerja (World Bank SL.UEM.TOTL.NE.ZS)';
COMMENT ON COLUMN dw.dim_waktu.inflasi_pct          IS 'Inflasi harga konsumen Portugal, % per tahun (World Bank FP.CPI.TOTL.ZG)';
COMMENT ON COLUMN dw.dim_waktu.pertumbuhan_pdb_pct  IS 'Pertumbuhan PDB riil Portugal, % per tahun (World Bank NY.GDP.MKTP.KD.ZG)';
COMMENT ON COLUMN dw.dim_waktu.pengangguran_dataset IS 'Nilai kolom Unemployment rate di data utama; bagian kunci pencocokan (aturan ETL 5)';
COMMENT ON COLUMN dw.dim_waktu.inflasi_dataset      IS 'Nilai kolom Inflation rate di data utama; bagian kunci pencocokan (aturan ETL 5)';
COMMENT ON COLUMN dw.dim_waktu.pdb_dataset          IS 'Nilai kolom GDP di data utama; bagian kunci pencocokan (aturan ETL 5)';
COMMENT ON COLUMN dw.dim_waktu.jarak_pemetaan       IS 'Jarak L1 kombinasi makro dataset ke data World Bank tahun terpilih (makin kecil makin cocok)';


-- 2.2 Program studi + rumpun ISCED-F 2013. Sumber: data utama + data pendukung ISCED.
CREATE TABLE dw.dim_program_studi (
    sk_prodi           SMALLINT      GENERATED BY DEFAULT AS IDENTITY,
    kode_prodi         SMALLINT      NOT NULL,
    nama_prodi         VARCHAR(60)   NOT NULL,
    nama_prodi_en      VARCHAR(60)   NOT NULL,
    waktu_kuliah       VARCHAR(20)   NOT NULL,
    kode_rumpun_isced  SMALLINT      NOT NULL,
    rumpun_isced       VARCHAR(80)   NOT NULL,
    rumpun_isced_en    VARCHAR(80)   NOT NULL,
    CONSTRAINT pk_dim_program_studi PRIMARY KEY (sk_prodi),
    CONSTRAINT uq_dim_program_studi_kode UNIQUE (kode_prodi),
    CONSTRAINT ck_dim_program_studi_isced CHECK (kode_rumpun_isced BETWEEN 0 AND 10 OR kode_rumpun_isced = 99)
);

COMMENT ON TABLE dw.dim_program_studi IS
    'Dimensi program studi (17 prodi) dengan hierarki rumpun ISCED-F 2013 -> prodi. Sumber: data utama + data pendukung UNESCO ISCED-F 2013.';
COMMENT ON COLUMN dw.dim_program_studi.sk_prodi          IS 'Surrogate key program studi; 0 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_program_studi.kode_prodi        IS 'Kode prodi di data utama (kolom Course), natural key; -1 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_program_studi.nama_prodi        IS 'Nama program studi (Bahasa Indonesia)';
COMMENT ON COLUMN dw.dim_program_studi.nama_prodi_en     IS 'Nama program studi asli (codebook UCI)';
COMMENT ON COLUMN dw.dim_program_studi.waktu_kuliah      IS 'Siang / Malam. Sama 100% dengan kolom Daytime/evening attendance tiap mahasiswa';
COMMENT ON COLUMN dw.dim_program_studi.kode_rumpun_isced IS 'Kode bidang luas ISCED-F 2013 (0-10; 99 = tidak diketahui)';
COMMENT ON COLUMN dw.dim_program_studi.rumpun_isced      IS 'Nama bidang luas ISCED-F 2013 (Bahasa Indonesia)';
COMMENT ON COLUMN dw.dim_program_studi.rumpun_isced_en   IS 'Nama bidang luas ISCED-F 2013 resmi UNESCO (Bahasa Inggris)';


-- 2.3 Mahasiswa: profil demografis dan pilihan pendaftaran, satu baris per mahasiswa.
CREATE TABLE dw.dim_mahasiswa (
    sk_mahasiswa          INTEGER       GENERATED BY DEFAULT AS IDENTITY,
    id_mahasiswa          INTEGER       NOT NULL,
    jenis_kelamin         VARCHAR(20)   NOT NULL,
    usia_masuk            SMALLINT      NOT NULL,
    kelompok_usia         VARCHAR(20)   NOT NULL,
    urutan_kelompok_usia  SMALLINT      NOT NULL,
    status_pernikahan     VARCHAR(40)   NOT NULL,
    kewarganegaraan       VARCHAR(40)   NOT NULL,
    kawasan_asal          VARCHAR(40)   NOT NULL,
    internasional         VARCHAR(20)   NOT NULL,
    perantau              VARCHAR(20)   NOT NULL,
    kebutuhan_khusus      VARCHAR(20)   NOT NULL,
    urutan_pilihan        SMALLINT      NOT NULL,
    CONSTRAINT pk_dim_mahasiswa PRIMARY KEY (sk_mahasiswa),
    CONSTRAINT uq_dim_mahasiswa_id UNIQUE (id_mahasiswa),
    CONSTRAINT ck_dim_mahasiswa_usia CHECK (usia_masuk BETWEEN 15 AND 99),
    CONSTRAINT ck_dim_mahasiswa_urutan_pilihan CHECK (urutan_pilihan BETWEEN 0 AND 9)
);

COMMENT ON TABLE dw.dim_mahasiswa IS
    'Dimensi mahasiswa: profil demografis dan urutan pilihan saat mendaftar, satu baris per mahasiswa. Sumber: data utama.';
COMMENT ON COLUMN dw.dim_mahasiswa.sk_mahasiswa         IS 'Surrogate key mahasiswa';
COMMENT ON COLUMN dw.dim_mahasiswa.id_mahasiswa         IS 'Nomor baris di data utama, natural key (dataset tidak memuat NIM)';
COMMENT ON COLUMN dw.dim_mahasiswa.jenis_kelamin        IS 'Laki-laki / Perempuan (kolom Gender)';
COMMENT ON COLUMN dw.dim_mahasiswa.usia_masuk           IS 'Usia saat mendaftar, tahun (kolom Age at enrollment)';
COMMENT ON COLUMN dw.dim_mahasiswa.kelompok_usia        IS 'Kelompok usia: 17-19, 20-22, 23-25, 26-30, > 30 tahun (sama dengan EDA)';
COMMENT ON COLUMN dw.dim_mahasiswa.urutan_kelompok_usia IS 'Urutan tampil kelompok usia (1-5)';
COMMENT ON COLUMN dw.dim_mahasiswa.status_pernikahan    IS 'Status pernikahan (kolom Marital status)';
COMMENT ON COLUMN dw.dim_mahasiswa.kewarganegaraan      IS 'Negara asal (kolom Nacionality)';
COMMENT ON COLUMN dw.dim_mahasiswa.kawasan_asal         IS 'Kelompok negara asal: Portugal, Eropa lain, Afrika berbahasa Portugis, Amerika Latin, Lainnya';
COMMENT ON COLUMN dw.dim_mahasiswa.internasional        IS 'Ya / Tidak (kolom International; sama 100% dengan kewarganegaraan selain Portugal)';
COMMENT ON COLUMN dw.dim_mahasiswa.perantau             IS 'Ya (perantau) / Tidak (kolom Displaced)';
COMMENT ON COLUMN dw.dim_mahasiswa.kebutuhan_khusus     IS 'Ya / Tidak (kolom Educational special needs)';
COMMENT ON COLUMN dw.dim_mahasiswa.urutan_pilihan       IS 'Urutan pilihan prodi saat mendaftar, 0-9 (kolom Application order)';


-- 2.4 Jalur masuk. Sumber: data utama + codebook.
CREATE TABLE dw.dim_jalur_masuk (
    sk_jalur_masuk   SMALLINT      GENERATED BY DEFAULT AS IDENTITY,
    kode_jalur       SMALLINT      NOT NULL,
    nama_jalur       VARCHAR(80)   NOT NULL,
    nama_jalur_en    VARCHAR(80)   NOT NULL,
    kategori_jalur   VARCHAR(60)   NOT NULL,
    CONSTRAINT pk_dim_jalur_masuk PRIMARY KEY (sk_jalur_masuk),
    CONSTRAINT uq_dim_jalur_masuk_kode UNIQUE (kode_jalur)
);

COMMENT ON TABLE dw.dim_jalur_masuk IS 'Dimensi jalur pendaftaran (18 kode, 7 kategori). Sumber: codebook data utama.';
COMMENT ON COLUMN dw.dim_jalur_masuk.sk_jalur_masuk IS 'Surrogate key jalur masuk; 0 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_jalur_masuk.kode_jalur     IS 'Kode jalur di data utama (kolom Application mode), natural key; -1 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_jalur_masuk.nama_jalur     IS 'Nama jalur (Bahasa Indonesia)';
COMMENT ON COLUMN dw.dim_jalur_masuk.nama_jalur_en  IS 'Nama jalur asli (codebook UCI)';
COMMENT ON COLUMN dw.dim_jalur_masuk.kategori_jalur IS 'Kategori ringkas (7 kategori), mis. Seleksi reguler, Jalur usia > 23 tahun';


-- 2.5 Pendidikan. Dimensi role-playing: dipakai 3 kali oleh tabel fakta
--     (pendidikan sebelumnya, pendidikan ibu, pendidikan ayah) karena ketiga kolom
--     sumber memakai daftar kode yang sama.
CREATE TABLE dw.dim_pendidikan (
    sk_pendidikan    SMALLINT      GENERATED BY DEFAULT AS IDENTITY,
    kode_pendidikan  SMALLINT      NOT NULL,
    nama_pendidikan  VARCHAR(100)  NOT NULL,
    jenjang          VARCHAR(60)   NOT NULL,
    urutan_jenjang   SMALLINT      NOT NULL,
    CONSTRAINT pk_dim_pendidikan PRIMARY KEY (sk_pendidikan),
    CONSTRAINT uq_dim_pendidikan_kode UNIQUE (kode_pendidikan)
);

COMMENT ON TABLE dw.dim_pendidikan IS
    'Dimensi role-playing kualifikasi pendidikan (35 kode, 5 jenjang): pendidikan sebelumnya, pendidikan ibu, pendidikan ayah. Sumber: codebook.';
COMMENT ON COLUMN dw.dim_pendidikan.sk_pendidikan   IS 'Surrogate key pendidikan; 0 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_pendidikan.kode_pendidikan IS 'Kode kualifikasi di data utama, natural key; -1 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_pendidikan.nama_pendidikan IS 'Label asli kualifikasi (codebook UCI, Bahasa Inggris)';
COMMENT ON COLUMN dw.dim_pendidikan.jenjang         IS 'Jenjang ringkas: Dasar atau lebih rendah, Menengah, Pendidikan tinggi, Pascasarjana, Tidak diketahui';
COMMENT ON COLUMN dw.dim_pendidikan.urutan_jenjang  IS 'Urutan tampil jenjang';


-- 2.6 Pekerjaan. Dimensi role-playing: dipakai 2 kali (pekerjaan ibu, pekerjaan ayah).
CREATE TABLE dw.dim_pekerjaan (
    sk_pekerjaan        SMALLINT      GENERATED BY DEFAULT AS IDENTITY,
    kode_pekerjaan      SMALLINT      NOT NULL,
    nama_pekerjaan      VARCHAR(150)  NOT NULL,
    kode_kelompok       SMALLINT      NOT NULL,
    kelompok_pekerjaan  VARCHAR(80)   NOT NULL,
    CONSTRAINT pk_dim_pekerjaan PRIMARY KEY (sk_pekerjaan),
    CONSTRAINT uq_dim_pekerjaan_kode UNIQUE (kode_pekerjaan)
);

COMMENT ON TABLE dw.dim_pekerjaan IS
    'Dimensi role-playing pekerjaan orang tua (49 kode, 13 kelompok): pekerjaan ibu, pekerjaan ayah. Sumber: codebook.';
COMMENT ON COLUMN dw.dim_pekerjaan.sk_pekerjaan       IS 'Surrogate key pekerjaan; 0 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_pekerjaan.kode_pekerjaan     IS 'Kode pekerjaan di data utama, natural key; -1 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_pekerjaan.nama_pekerjaan     IS 'Label asli pekerjaan (codebook UCI, Bahasa Inggris)';
COMMENT ON COLUMN dw.dim_pekerjaan.kode_kelompok      IS 'Kode kelompok besar: 0-10 (golongan pokok ISCO), 90 situasi lain, 99 tidak diisi';
COMMENT ON COLUMN dw.dim_pekerjaan.kelompok_pekerjaan IS 'Nama kelompok besar pekerjaan (13 kelompok)';


-- 2.7 Finansial. Junk dimension: kombinasi tiga kolom biner (2 x 2 x 2 = 8 baris).
CREATE TABLE dw.dim_finansial (
    sk_finansial         SMALLINT      GENERATED BY DEFAULT AS IDENTITY,
    kode_debitur         SMALLINT      NOT NULL,
    kode_biaya_lunas     SMALLINT      NOT NULL,
    kode_beasiswa        SMALLINT      NOT NULL,
    status_debitur       VARCHAR(30)   NOT NULL,
    status_biaya_kuliah  VARCHAR(30)   NOT NULL,
    status_beasiswa      VARCHAR(30)   NOT NULL,
    CONSTRAINT pk_dim_finansial PRIMARY KEY (sk_finansial),
    CONSTRAINT uq_dim_finansial_kombinasi UNIQUE (kode_debitur, kode_biaya_lunas, kode_beasiswa),
    CONSTRAINT ck_dim_finansial_kode CHECK (
        kode_debitur IN (-1, 0, 1) AND kode_biaya_lunas IN (-1, 0, 1) AND kode_beasiswa IN (-1, 0, 1))
);

COMMENT ON TABLE dw.dim_finansial IS
    'Junk dimension kondisi finansial: debitur x biaya kuliah lunas x penerima beasiswa (8 kombinasi). Sumber: data utama.';
COMMENT ON COLUMN dw.dim_finansial.sk_finansial        IS 'Surrogate key kombinasi finansial; 0 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_finansial.kode_debitur        IS '1 = punya utang (kolom Debtor); -1 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_finansial.kode_biaya_lunas    IS '1 = biaya kuliah lunas (kolom Tuition fees up to date); dasar K5';
COMMENT ON COLUMN dw.dim_finansial.kode_beasiswa       IS '1 = penerima beasiswa (kolom Scholarship holder)';
COMMENT ON COLUMN dw.dim_finansial.status_debitur      IS 'Ya (punya utang) / Tidak';
COMMENT ON COLUMN dw.dim_finansial.status_biaya_kuliah IS 'Lunas / Menunggak';
COMMENT ON COLUMN dw.dim_finansial.status_beasiswa     IS 'Penerima beasiswa / Bukan penerima';


-- 2.8 Status akademik akhir (Dropout / Enrolled / Graduate).
CREATE TABLE dw.dim_status_akademik (
    sk_status    SMALLINT      GENERATED BY DEFAULT AS IDENTITY,
    kode_status  VARCHAR(20)   NOT NULL,
    nama_status  VARCHAR(60)   NOT NULL,
    keterangan   VARCHAR(120)  NOT NULL,
    urutan       SMALLINT      NOT NULL,
    CONSTRAINT pk_dim_status_akademik PRIMARY KEY (sk_status),
    CONSTRAINT uq_dim_status_akademik_kode UNIQUE (kode_status)
);

COMMENT ON TABLE dw.dim_status_akademik IS 'Dimensi status akademik di akhir masa studi normal. Sumber: kolom Target data utama.';
COMMENT ON COLUMN dw.dim_status_akademik.sk_status   IS 'Surrogate key status; 0 = Tidak diketahui';
COMMENT ON COLUMN dw.dim_status_akademik.kode_status IS 'Dropout / Enrolled / Graduate, natural key';
COMMENT ON COLUMN dw.dim_status_akademik.nama_status IS 'Putus studi / Belum lulus (masih terdaftar) / Lulus tepat waktu';
COMMENT ON COLUMN dw.dim_status_akademik.keterangan  IS 'Penjelasan status';
COMMENT ON COLUMN dw.dim_status_akademik.urutan      IS 'Urutan tampil (1 putus studi, 2 belum lulus, 3 lulus tepat waktu)';


-- 2.9 Kategori risiko hasil data mining. Baris diisi prosedur di bagian 4;
--     ambang skor (skor_min) diisi saat write-back hasil model (etl/t04).
CREATE TABLE dw.dim_kategori_risiko (
    sk_kategori_risiko  SMALLINT      NOT NULL,
    kategori_risiko     VARCHAR(20)   NOT NULL,
    urutan              SMALLINT      NOT NULL,
    skor_min            NUMERIC(5,4),
    dihitung_berisiko   BOOLEAN       NOT NULL,
    keterangan          VARCHAR(160)  NOT NULL,
    CONSTRAINT pk_dim_kategori_risiko PRIMARY KEY (sk_kategori_risiko),
    CONSTRAINT uq_dim_kategori_risiko_nama UNIQUE (kategori_risiko),
    CONSTRAINT ck_dim_kategori_risiko_skor CHECK (skor_min BETWEEN 0 AND 1)
);

COMMENT ON TABLE dw.dim_kategori_risiko IS
    'Dimensi kategori risiko putus studi hasil model data mining (Belum dinilai, Rendah, Sedang, Tinggi).';
COMMENT ON COLUMN dw.dim_kategori_risiko.sk_kategori_risiko IS 'Kunci kategori: 0 Belum dinilai, 1 Rendah, 2 Sedang, 3 Tinggi';
COMMENT ON COLUMN dw.dim_kategori_risiko.kategori_risiko    IS 'Nama kategori risiko';
COMMENT ON COLUMN dw.dim_kategori_risiko.urutan             IS 'Urutan tampil';
COMMENT ON COLUMN dw.dim_kategori_risiko.skor_min           IS 'Batas bawah skor risiko (inklusif); batas atas = skor_min kategori berikutnya. Diisi dari hasil model data mining';
COMMENT ON COLUMN dw.dim_kategori_risiko.dihitung_berisiko  IS 'TRUE jika kategori ini dihitung sebagai berisiko pada K6';
COMMENT ON COLUMN dw.dim_kategori_risiko.keterangan         IS 'Penjelasan kategori';


-- =============================================================================
-- 3. TABEL REFERENSI TARGET KPI
-- =============================================================================

CREATE TABLE dw.ref_target_kpi (
    kode_kpi           VARCHAR(5)     NOT NULL,
    perspektif_bsc     VARCHAR(60)    NOT NULL,
    sasaran_strategis  VARCHAR(100)   NOT NULL,
    nama_kpi           VARCHAR(120)   NOT NULL,
    satuan             VARCHAR(30)    NOT NULL,
    arah               VARCHAR(2)     NOT NULL,
    target             NUMERIC(6,2)   NOT NULL,
    dasar_target       VARCHAR(300)   NOT NULL,
    CONSTRAINT pk_ref_target_kpi PRIMARY KEY (kode_kpi),
    CONSTRAINT ck_ref_target_kpi_arah CHECK (arah IN ('>=', '<='))
);

COMMENT ON TABLE dw.ref_target_kpi IS
    'Definisi dan target KPI K1-K6 (Bagian 2 laporan). Dipakai dashboard untuk menentukan status Tercapai / Tidak tercapai. Sumber: data/lookup/target_kpi.csv.';
COMMENT ON COLUMN dw.ref_target_kpi.kode_kpi          IS 'Kode KPI (K1-K6)';
COMMENT ON COLUMN dw.ref_target_kpi.perspektif_bsc    IS 'Perspektif Balanced Scorecard';
COMMENT ON COLUMN dw.ref_target_kpi.sasaran_strategis IS 'Sasaran strategis yang diukur KPI';
COMMENT ON COLUMN dw.ref_target_kpi.nama_kpi          IS 'Nama KPI';
COMMENT ON COLUMN dw.ref_target_kpi.satuan            IS 'Satuan nilai KPI';
COMMENT ON COLUMN dw.ref_target_kpi.arah              IS '>= : makin tinggi makin baik; <= : makin rendah makin baik';
COMMENT ON COLUMN dw.ref_target_kpi.target            IS 'Nilai target';
COMMENT ON COLUMN dw.ref_target_kpi.dasar_target      IS 'Acuan penetapan target';


-- =============================================================================
-- 4. TABEL FAKTA
-- =============================================================================

-- Grain: satu baris = satu mahasiswa pada satu pendaftaran (4.424 baris).
-- PK = sk_mahasiswa, sehingga database sendiri menjamin grain ini.
CREATE TABLE dw.fact_studi_mahasiswa (
    -- kunci dimensi
    sk_mahasiswa            INTEGER       NOT NULL,
    sk_waktu                SMALLINT      NOT NULL,
    sk_prodi                SMALLINT      NOT NULL,
    sk_jalur_masuk          SMALLINT      NOT NULL,
    sk_pend_sebelumnya      SMALLINT      NOT NULL,
    sk_pend_ibu             SMALLINT      NOT NULL,
    sk_pend_ayah            SMALLINT      NOT NULL,
    sk_pekerjaan_ibu        SMALLINT      NOT NULL,
    sk_pekerjaan_ayah       SMALLINT      NOT NULL,
    sk_finansial            SMALLINT      NOT NULL,
    sk_status               SMALLINT      NOT NULL,
    sk_kategori_risiko      SMALLINT      NOT NULL DEFAULT 0,
    -- measure status (aditif)
    jumlah_mahasiswa        SMALLINT      NOT NULL DEFAULT 1,
    flag_dropout            SMALLINT      NOT NULL,
    flag_lulus_tepat_waktu  SMALLINT      NOT NULL,
    -- measure saat masuk (non-aditif)
    nilai_pend_sebelumnya   NUMERIC(4,1),
    nilai_masuk             NUMERIC(4,1),
    -- measure kurikuler semester 1 dan 2
    kurikuler_tercatat      BOOLEAN       NOT NULL,
    unit_diakui_s1          SMALLINT,
    unit_diambil_s1         SMALLINT,
    unit_dievaluasi_s1      SMALLINT,
    unit_lulus_s1           SMALLINT,
    unit_tanpa_evaluasi_s1  SMALLINT,
    nilai_rata_s1           NUMERIC(6,4),
    unit_diakui_s2          SMALLINT,
    unit_diambil_s2         SMALLINT,
    unit_dievaluasi_s2      SMALLINT,
    unit_lulus_s2           SMALLINT,
    unit_tanpa_evaluasi_s2  SMALLINT,
    nilai_rata_s2           NUMERIC(6,4),
    -- hasil data mining (diisi write-back etl/t04)
    skor_risiko             NUMERIC(5,4),

    CONSTRAINT pk_fact_studi_mahasiswa PRIMARY KEY (sk_mahasiswa),

    CONSTRAINT fk_fakta_mahasiswa       FOREIGN KEY (sk_mahasiswa)       REFERENCES dw.dim_mahasiswa (sk_mahasiswa),
    CONSTRAINT fk_fakta_waktu           FOREIGN KEY (sk_waktu)           REFERENCES dw.dim_waktu (sk_waktu),
    CONSTRAINT fk_fakta_prodi           FOREIGN KEY (sk_prodi)           REFERENCES dw.dim_program_studi (sk_prodi),
    CONSTRAINT fk_fakta_jalur_masuk     FOREIGN KEY (sk_jalur_masuk)     REFERENCES dw.dim_jalur_masuk (sk_jalur_masuk),
    CONSTRAINT fk_fakta_pend_sebelumnya FOREIGN KEY (sk_pend_sebelumnya) REFERENCES dw.dim_pendidikan (sk_pendidikan),
    CONSTRAINT fk_fakta_pend_ibu        FOREIGN KEY (sk_pend_ibu)        REFERENCES dw.dim_pendidikan (sk_pendidikan),
    CONSTRAINT fk_fakta_pend_ayah       FOREIGN KEY (sk_pend_ayah)       REFERENCES dw.dim_pendidikan (sk_pendidikan),
    CONSTRAINT fk_fakta_pekerjaan_ibu   FOREIGN KEY (sk_pekerjaan_ibu)   REFERENCES dw.dim_pekerjaan (sk_pekerjaan),
    CONSTRAINT fk_fakta_pekerjaan_ayah  FOREIGN KEY (sk_pekerjaan_ayah)  REFERENCES dw.dim_pekerjaan (sk_pekerjaan),
    CONSTRAINT fk_fakta_finansial       FOREIGN KEY (sk_finansial)       REFERENCES dw.dim_finansial (sk_finansial),
    CONSTRAINT fk_fakta_status          FOREIGN KEY (sk_status)          REFERENCES dw.dim_status_akademik (sk_status),
    CONSTRAINT fk_fakta_kategori_risiko FOREIGN KEY (sk_kategori_risiko) REFERENCES dw.dim_kategori_risiko (sk_kategori_risiko),

    CONSTRAINT ck_fakta_jumlah_mahasiswa CHECK (jumlah_mahasiswa = 1),
    CONSTRAINT ck_fakta_flag_status CHECK (
        flag_dropout IN (0, 1) AND flag_lulus_tepat_waktu IN (0, 1)
        AND flag_dropout + flag_lulus_tepat_waktu <= 1),
    CONSTRAINT ck_fakta_nilai_awal_rentang CHECK (
        nilai_pend_sebelumnya BETWEEN 0 AND 200 AND nilai_masuk BETWEEN 0 AND 200),
    CONSTRAINT ck_fakta_unit_s1_valid CHECK (
        unit_diakui_s1 >= 0 AND unit_diambil_s1 >= 0 AND unit_dievaluasi_s1 >= 0
        AND unit_tanpa_evaluasi_s1 >= 0 AND unit_lulus_s1 BETWEEN 0 AND unit_diambil_s1),
    CONSTRAINT ck_fakta_unit_s2_valid CHECK (
        unit_diakui_s2 >= 0 AND unit_diambil_s2 >= 0 AND unit_dievaluasi_s2 >= 0
        AND unit_tanpa_evaluasi_s2 >= 0 AND unit_lulus_s2 BETWEEN 0 AND unit_diambil_s2),
    CONSTRAINT ck_fakta_nilai_s1_rentang CHECK (nilai_rata_s1 > 0 AND nilai_rata_s1 <= 20),
    CONSTRAINT ck_fakta_nilai_s2_rentang CHECK (nilai_rata_s2 > 0 AND nilai_rata_s2 <= 20),
    -- Aturan ETL 7: nilai semester NULL jika (dan hanya jika) tidak ada unit yang lulus.
    CONSTRAINT ck_fakta_nilai_s1_null_tanpa_lulus CHECK (
        (nilai_rata_s1 IS NOT NULL) = (COALESCE(unit_lulus_s1, 0) > 0)),
    CONSTRAINT ck_fakta_nilai_s2_null_tanpa_lulus CHECK (
        (nilai_rata_s2 IS NOT NULL) = (COALESCE(unit_lulus_s2, 0) > 0)),
    -- Aturan ETL 8: tanpa data kurikuler -> semua measure kurikuler NULL;
    -- dengan data kurikuler -> semua hitungan unit terisi.
    CONSTRAINT ck_fakta_kurikuler_konsisten CHECK (
        (NOT kurikuler_tercatat
         AND num_nonnulls(unit_diakui_s1, unit_diambil_s1, unit_dievaluasi_s1, unit_lulus_s1,
                          unit_tanpa_evaluasi_s1, nilai_rata_s1,
                          unit_diakui_s2, unit_diambil_s2, unit_dievaluasi_s2, unit_lulus_s2,
                          unit_tanpa_evaluasi_s2, nilai_rata_s2) = 0)
        OR
        (kurikuler_tercatat
         AND num_nulls(unit_diakui_s1, unit_diambil_s1, unit_dievaluasi_s1, unit_lulus_s1,
                       unit_tanpa_evaluasi_s1,
                       unit_diakui_s2, unit_diambil_s2, unit_dievaluasi_s2, unit_lulus_s2,
                       unit_tanpa_evaluasi_s2) = 0)),
    CONSTRAINT ck_fakta_skor_risiko_rentang CHECK (skor_risiko BETWEEN 0 AND 1)
);

COMMENT ON TABLE dw.fact_studi_mahasiswa IS
    'Fakta hasil studi mahasiswa. Grain: 1 baris = 1 mahasiswa pada satu pendaftaran (snapshot dari pendaftaran sampai akhir masa studi normal).';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_mahasiswa           IS 'PK sekaligus FK ke dim_mahasiswa (menjamin grain 1 baris per mahasiswa)';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_waktu               IS 'FK ke dim_waktu (tahun angkatan)';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_prodi               IS 'FK ke dim_program_studi';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_jalur_masuk         IS 'FK ke dim_jalur_masuk';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_pend_sebelumnya     IS 'FK ke dim_pendidikan, peran: kualifikasi sebelum masuk';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_pend_ibu            IS 'FK ke dim_pendidikan, peran: pendidikan ibu';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_pend_ayah           IS 'FK ke dim_pendidikan, peran: pendidikan ayah';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_pekerjaan_ibu       IS 'FK ke dim_pekerjaan, peran: pekerjaan ibu';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_pekerjaan_ayah      IS 'FK ke dim_pekerjaan, peran: pekerjaan ayah';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_finansial           IS 'FK ke dim_finansial (junk dimension)';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_status              IS 'FK ke dim_status_akademik';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.sk_kategori_risiko     IS 'FK ke dim_kategori_risiko; default 0 = Belum dinilai';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.jumlah_mahasiswa       IS 'Selalu 1. Aditif: penyebut K1, K2, K5';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.flag_dropout           IS '1 jika status akhir Dropout. Aditif: pembilang K2';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.flag_lulus_tepat_waktu IS '1 jika status akhir Graduate. Aditif: pembilang K1';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.nilai_pend_sebelumnya  IS 'Nilai kualifikasi sebelum masuk, skala 0-200. Non-aditif (dirata-rata)';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.nilai_masuk            IS 'Nilai masuk (admission grade), skala 0-200. Non-aditif (dirata-rata)';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.kurikuler_tercatat     IS 'FALSE jika seluruh 12 kolom kurikuler sumber bernilai 0 (180 mahasiswa); seluruh measure kurikuler lalu NULL';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_diakui_s1         IS 'Unit kurikuler semester 1 yang diakui dari studi sebelumnya (credited). Aditif';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_diambil_s1        IS 'Unit kurikuler semester 1 yang diambil (enrolled). Aditif: penyebut K4';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_dievaluasi_s1     IS 'Jumlah evaluasi unit semester 1 (evaluations). Aditif';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_lulus_s1          IS 'Unit kurikuler semester 1 yang lulus (approved). Aditif: pembilang K4';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_tanpa_evaluasi_s1 IS 'Unit semester 1 tanpa evaluasi (without evaluations). Aditif';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.nilai_rata_s1          IS 'Rata-rata nilai unit yang lulus di semester 1, skala 0-20; NULL jika tidak ada unit lulus. Non-aditif: K3';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_diakui_s2         IS 'Unit kurikuler semester 2 yang diakui (credited). Aditif';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_diambil_s2        IS 'Unit kurikuler semester 2 yang diambil (enrolled). Aditif: penyebut K4';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_dievaluasi_s2     IS 'Jumlah evaluasi unit semester 2 (evaluations). Aditif';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_lulus_s2          IS 'Unit kurikuler semester 2 yang lulus (approved). Aditif: pembilang K4';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.unit_tanpa_evaluasi_s2 IS 'Unit semester 2 tanpa evaluasi (without evaluations). Aditif';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.nilai_rata_s2          IS 'Rata-rata nilai unit yang lulus di semester 2, skala 0-20; NULL jika tidak ada unit lulus. Non-aditif: K3';
COMMENT ON COLUMN dw.fact_studi_mahasiswa.skor_risiko            IS 'Peluang putus studi menurut model data mining (0-1), diisi write-back hasil model. Non-aditif: dasar K6';


-- =============================================================================
-- 5. INDEX KOLOM FK TABEL FAKTA
-- (sk_mahasiswa sudah ter-index oleh primary key)
-- =============================================================================

CREATE INDEX ix_fakta_sk_waktu           ON dw.fact_studi_mahasiswa (sk_waktu);
CREATE INDEX ix_fakta_sk_prodi           ON dw.fact_studi_mahasiswa (sk_prodi);
CREATE INDEX ix_fakta_sk_jalur_masuk     ON dw.fact_studi_mahasiswa (sk_jalur_masuk);
CREATE INDEX ix_fakta_sk_pend_sebelumnya ON dw.fact_studi_mahasiswa (sk_pend_sebelumnya);
CREATE INDEX ix_fakta_sk_pend_ibu        ON dw.fact_studi_mahasiswa (sk_pend_ibu);
CREATE INDEX ix_fakta_sk_pend_ayah       ON dw.fact_studi_mahasiswa (sk_pend_ayah);
CREATE INDEX ix_fakta_sk_pekerjaan_ibu   ON dw.fact_studi_mahasiswa (sk_pekerjaan_ibu);
CREATE INDEX ix_fakta_sk_pekerjaan_ayah  ON dw.fact_studi_mahasiswa (sk_pekerjaan_ayah);
CREATE INDEX ix_fakta_sk_finansial       ON dw.fact_studi_mahasiswa (sk_finansial);
CREATE INDEX ix_fakta_sk_status          ON dw.fact_studi_mahasiswa (sk_status);
CREATE INDEX ix_fakta_sk_kategori_risiko ON dw.fact_studi_mahasiswa (sk_kategori_risiko);


-- =============================================================================
-- 6. BARIS BAWAAN
-- Anggota "Tidak diketahui" (kunci 0) di setiap dimensi berkode dan empat kategori
-- risiko. Prosedur ini aman dijalankan berulang (ON CONFLICT DO NOTHING), sehingga
-- job ETL bisa memanggilnya lagi: CALL dw.pr_isi_baris_bawaan();
-- dim_mahasiswa tidak butuh anggota ini karena setiap baris fakta selalu punya
-- baris mahasiswanya sendiri.
-- =============================================================================

CREATE PROCEDURE dw.pr_isi_baris_bawaan()
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO dw.dim_waktu (sk_waktu, tahun_angkatan, tahun_akademik, periode_ekonomi, urutan_periode)
    VALUES (0, NULL, 'Tidak diketahui', 'Tidak diketahui', 99)
    ON CONFLICT DO NOTHING;

    INSERT INTO dw.dim_program_studi (sk_prodi, kode_prodi, nama_prodi, nama_prodi_en, waktu_kuliah,
                                      kode_rumpun_isced, rumpun_isced, rumpun_isced_en)
    VALUES (0, -1, 'Tidak diketahui', 'Unknown', 'Tidak diketahui', 99, 'Tidak diketahui', 'Field unknown')
    ON CONFLICT DO NOTHING;

    INSERT INTO dw.dim_jalur_masuk (sk_jalur_masuk, kode_jalur, nama_jalur, nama_jalur_en, kategori_jalur)
    VALUES (0, -1, 'Tidak diketahui', 'Unknown', 'Tidak diketahui')
    ON CONFLICT DO NOTHING;

    INSERT INTO dw.dim_pendidikan (sk_pendidikan, kode_pendidikan, nama_pendidikan, jenjang, urutan_jenjang)
    VALUES (0, -1, 'Unknown', 'Tidak diketahui', 99)
    ON CONFLICT DO NOTHING;

    INSERT INTO dw.dim_pekerjaan (sk_pekerjaan, kode_pekerjaan, nama_pekerjaan, kode_kelompok, kelompok_pekerjaan)
    VALUES (0, -1, 'Unknown', -1, 'Tidak diketahui')
    ON CONFLICT DO NOTHING;

    INSERT INTO dw.dim_finansial (sk_finansial, kode_debitur, kode_biaya_lunas, kode_beasiswa,
                                  status_debitur, status_biaya_kuliah, status_beasiswa)
    VALUES (0, -1, -1, -1, 'Tidak diketahui', 'Tidak diketahui', 'Tidak diketahui')
    ON CONFLICT DO NOTHING;

    INSERT INTO dw.dim_status_akademik (sk_status, kode_status, nama_status, keterangan, urutan)
    VALUES (0, 'Tidak diketahui', 'Tidak diketahui', 'Kode status tidak dikenali', 99)
    ON CONFLICT DO NOTHING;

    INSERT INTO dw.dim_kategori_risiko (sk_kategori_risiko, kategori_risiko, urutan, skor_min,
                                        dihitung_berisiko, keterangan)
    VALUES
        (0, 'Belum dinilai', 0, NULL, FALSE, 'Belum punya skor dari model data mining'),
        (1, 'Rendah',        1, NULL, FALSE, 'Skor risiko di bawah batas kategori Sedang'),
        (2, 'Sedang',        2, NULL, FALSE, 'Perlu dipantau; belum dihitung berisiko pada K6'),
        (3, 'Tinggi',        3, NULL, TRUE,  'Skor risiko >= ambang klasifikasi model; dihitung berisiko pada K6')
    ON CONFLICT DO NOTHING;
END;
$$;

COMMENT ON PROCEDURE dw.pr_isi_baris_bawaan() IS
    'Mengisi anggota Tidak diketahui (kunci 0) di dimensi berkode dan 4 kategori risiko. Aman dipanggil berulang.';

CALL dw.pr_isi_baris_bawaan();

COMMIT;
