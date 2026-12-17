# Tugas Besar DWBI 2026 — Studi Kasus Pendidikan

Data warehouse dan business intelligence untuk **deteksi dini mahasiswa berisiko putus studi**. Tugas besar mata kuliah Data Warehouse dan Business Intelligence (BBK3BAB3).

- **Objective:** Meningkatkan keberhasilan studi mahasiswa dengan menekan angka putus studi melalui deteksi dini mahasiswa berisiko.
- **Perspektif Balanced Scorecard:** Pelanggan (Mahasiswa).
- **Alat:** PostgreSQL 18, Pentaho Data Integration 10.2, Python 3.13 dengan Jupyter, dan Power BI Desktop.

## Progres

Repositori ini diisi bertahap, satu commit per fase.

| Fase | Isi | Bagian laporan | Status |
|---|---|---|---|
| 1 | Objective, Balanced Scorecard, dan KPI | Bagian 2 | Selesai (draf) |
| 2 | Akuisisi data dan EDA | Bagian 3 | Selesai (draf) |
| 3 | Star schema dan DDL | Bagian 4 | Selesai (draf) |

## Fase 1 — Objective, Balanced Scorecard, dan KPI

Objective diturunkan menjadi lima sasaran strategis dan enam KPI. Baseline adalah capaian seluruh mahasiswa angkatan 2008–2017 (Tabel 2.7 laporan). Di tingkat institusi, keenam KPI belum tercapai.

| Kode | KPI | Target | Baseline |
|---|---|---|---|
| K1 | Tingkat kelulusan tepat waktu | ≥ 50% | 49,9% |
| K2 | Angka putus studi | ≤ 15% | 32,1% |
| K3 | Rata-rata nilai semester (skala 0–20) | ≥ 13,0 | 12,72 |
| K4 | Rasio kelulusan unit kurikuler | ≥ 75% | 73,1% |
| K5 | Mahasiswa tanpa tunggakan biaya kuliah | ≥ 90% | 88,1% |
| K6 | Mahasiswa aktif yang diprediksi berisiko putus studi | ≤ 15% | 53,4% |

| Berkas | Isi |
|---|---|
| `laporan/bagian2_objective_bsc_kpi.md` | Bagian 2 laporan: konteks, objective, pemilihan perspektif, sasaran strategis, KPI, dan dasar penetapan target |
| `laporan/gambar/bab2_peta_strategi.png` | Peta strategi: objective, lima sasaran strategis, dan KPI beserta baseline |
| `data/lookup/target_kpi.csv` | Definisi dan target K1–K6, ikut dimuat ke data warehouse |
| `scripts/03_gambar_peta_strategi.py` | Membuat ulang gambar peta strategi |

## Fase 2 — Akuisisi data dan EDA

| Data | Peran | Lisensi |
|---|---|---|
| [*Predict Students' Dropout and Academic Success*](https://archive.ics.uci.edu/dataset/697), UCI Machine Learning Repository #697 | Data utama: 4.424 mahasiswa × 37 kolom, angkatan 2008–2017 | CC BY 4.0 |
| Indikator World Bank untuk Portugal, 2005–2020 | Data pendukung 1: pengangguran, inflasi, dan pertumbuhan PDB per tahun angkatan | CC BY 4.0 |
| ISCED-F 2013, UNESCO Institute for Statistics | Data pendukung 2: pengelompokan 17 prodi ke 9 rumpun ilmu | – |

Temuan utama EDA:

- 32,1% mahasiswa putus studi, 49,9% lulus tepat waktu, dan 17,9% belum lulus.
- Angka putus studi jauh lebih tinggi pada mahasiswa yang menunggak biaya kuliah (86,6%, dibanding 24,7% yang lunas), masuk pada usia 26–30 tahun (59,8%, dibanding 21,0% pada usia 17–19 tahun), dan bukan penerima beasiswa (38,7%, dibanding 12,2% penerima).
- Kolom makro di dataset cocok dengan 10 tahun angkatan yang berbeda (2008–2017), sehingga data World Bank bisa dihubungkan per angkatan.
- 180 mahasiswa Desain Animasi dan Multimedia tidak punya data kurikuler. Nilainya dijadikan NULL dan diberi penanda.
- Temuan kualitas data dirumuskan menjadi 13 aturan transformasi ETL (Bagian 3 §3.7.3).

| Berkas | Isi |
|---|---|
| `data/raw/` | Unduhan asli: data utama, codebook UCI, dan indikator World Bank |
| `data/lookup/` | Tabel decode kode numerik ke label bahasa Indonesia |
| `data/pendukung/` | Data makro World Bank, pemetaan kolom makro ke tahun angkatan, dan pemetaan prodi ke ISCED-F 2013 |
| `data/README.md` | Asal-usul setiap berkas data |
| `scripts/01_siapkan_lookup.py`, `scripts/02_siapkan_makro_worldbank.py` | Menyiapkan tabel lookup dan data makro |
| `notebooks/01_eda.ipynb` | EDA: profil data, sembilan grafik, verifikasi pemetaan tahun angkatan, dan aturan transformasi |
| `laporan/bagian3_analisis_sumber_data.md` | Bagian 3 laporan, dengan grafik di `laporan/gambar/eda_*.png` |

## Fase 3 — Star schema dan DDL

Star schema diimplementasikan di PostgreSQL 18, database `dw_pendidikan` dengan schema `staging` dan `dw`:

- Tabel fakta `dw.fact_studi_mahasiswa` dengan grain satu mahasiswa pada satu pendaftaran (4.424 baris) dan 12 foreign key.
- Sembilan dimensi: waktu, program studi, mahasiswa, jalur masuk, pendidikan, pekerjaan, finansial, status akademik, dan kategori risiko. Dimensi pendidikan dan pekerjaan dipakai ulang (*role-playing*) untuk pendidikan sebelumnya, ayah, dan ibu lewat lima view.
- Tabel referensi `dw.ref_target_kpi` dan tujuh view, termasuk `dw.v_kpi` yang menghitung K1–K6.
- Database menegakkan 12 foreign key, 10 UNIQUE, dan 20 CHECK. Semua 29 uji constraint lulus.
- Uji muat penuh seluruh data asli dalam satu transaksi yang dibatalkan (ROLLBACK) menghasilkan KPI yang sama dengan baseline EDA.

| Berkas | Isi |
|---|---|
| `sql/00_buat_database.sql` | Membuat database `dw_pendidikan` |
| `sql/01_ddl_star_schema.sql` | Schema `staging` dan `dw`: tabel, primary key, foreign key, constraint, dan indeks |
| `sql/02_view_analitik.sql` | Tujuh view: lima view role-playing, `dw.v_studi_mahasiswa`, dan `dw.v_kpi` |
| `sql/03_uji_ddl.sql` | 29 uji constraint, diakhiri ROLLBACK |
| `sql/star_schema.dbml`, `laporan/gambar/bab4_star_schema.png` | Diagram star schema, dibuat dari katalog database oleh `scripts/04_gambar_star_schema.py` |
| `sql/log/` | Keluaran uji DDL, uji muat penuh, dan struktur database |
| `laporan/bagian4_star_schema.md` | Bagian 4 laporan. Screenshot pgAdmin di §4.11 belum ditambahkan |

## Menjalankan ulang

Dari folder proyek, dengan Python 3.13 beserta pandas, NumPy, SciPy, matplotlib, dan Jupyter:

```
python -I scripts/01_siapkan_lookup.py            # codebook UCI → data/lookup/*.csv dan tabel ISCED-F
python -I scripts/02_siapkan_makro_worldbank.py   # JSON World Bank → data/pendukung/makro_portugal_worldbank.csv
# buka notebooks/01_eda.ipynb lalu Run All        → gambar eda_*, pemetaan_makro_tahun.csv, target_kpi.csv
python scripts/03_gambar_peta_strategi.py         # gambar peta strategi Bagian 2

# PostgreSQL 18 dengan folder bin-nya di PATH. Di PowerShell jalankan dulu: $env:PGCLIENTENCODING = "UTF8"
psql -h localhost -U postgres -d postgres -f sql/00_buat_database.sql
psql -h localhost -U postgres -d dw_pendidikan -v ON_ERROR_STOP=1 -f sql/01_ddl_star_schema.sql   # membuat ulang dari nol: data lama terhapus
psql -h localhost -U postgres -d dw_pendidikan -v ON_ERROR_STOP=1 -f sql/02_view_analitik.sql
psql -h localhost -U postgres -d dw_pendidikan -f sql/03_uji_ddl.sql   # 29 uji, diakhiri ROLLBACK
python scripts/04_gambar_star_schema.py   # diagram Bagian 4 dan sql/star_schema.dbml dari katalog database
```
