# Folder `data/`

Asal-usul setiap file data. Semua unduhan dilakukan pada 11 Desember 2026. Uraian lengkap ada di `laporan/bagian3_analisis_sumber_data.md`.

## `raw/` — unduhan asli (jangan diubah)

| File | Isi | Sumber |
|---|---|---|
| `uci_697/data.csv` | **Data utama**: 4.424 mahasiswa × 37 kolom, pemisah `;`, UTF-8 dengan BOM | UCI Machine Learning Repository #697, https://archive.ics.uci.edu/dataset/697 (CC BY 4.0) |
| `uci_697/predict_students_dropout.zip` | Arsip unduhan asli yang berisi `data.csv` | Sama dengan di atas |
| `uci_697_codebook/metadata.json` | Metadata dataset dan deskripsi variabel (codebook) | API UCI, dataset id 697 |
| `worldbank/PRT_<kode>.json` | Indikator Portugal 2005–2020: `SL.UEM.TOTL.NE.ZS` (pengangguran), `FP.CPI.TOTL.ZG` (inflasi), `NY.GDP.MKTP.KD.ZG` (pertumbuhan PDB), dan `SL.UEM.TOTL.ZS` (pengangguran versi model ILO, hanya pembanding) | API World Bank (CC BY 4.0) |

## `lookup/` — tabel referensi kode (input ETL)

Dibuat oleh `scripts/01_siapkan_lookup.py` dari `metadata.json`, kecuali `target_kpi.csv` yang ditulis notebook EDA.

| File | Baris | Isi |
|---|---|---|
| `program_studi.csv` | 17 | Kode prodi → nama Indonesia, waktu kuliah |
| `jalur_masuk.csv` | 18 | Kode jalur pendaftaran → label + 7 kategori |
| `pendidikan.csv` | 35 | Kode kualifikasi pendidikan → label + 5 jenjang ringkas |
| `pekerjaan.csv` | 49 | Kode pekerjaan → label + 13 kelompok |
| `kewarganegaraan.csv` | 21 | Kode negara → nama + 5 kawasan |
| `status_pernikahan.csv` | 6 | Kode → label Indonesia |
| `kode_biner.csv` | 16 | Label untuk 8 kolom biner (0/1) |
| `status_akademik.csv` | 3 | Dropout/Enrolled/Graduate → label + `flag_dropout`, `flag_lulus_tepat_waktu`, `urutan` (urutan tampil di dashboard) |
| `target_kpi.csv` | 6 | Definisi dan target KPI K1–K6 (Bagian 2 laporan) |

## `pendukung/` — data pendukung (input ETL)

| File | Isi | Dibuat oleh |
|---|---|---|
| `makro_portugal_worldbank.csv` | Pengangguran, inflasi, pertumbuhan PDB Portugal 2005–2020 | `scripts/02_siapkan_makro_worldbank.py` |
| `pemetaan_makro_tahun.csv` | 10 kombinasi kolom makro dataset → tahun angkatan 2008–2017 (+ jarak kecocokan) | `notebooks/01_eda.ipynb` |
| `isced_f2013_bidang_luas.csv` | 11 bidang luas ISCED-F 2013 + "tidak diketahui" | `scripts/01_siapkan_lookup.py` |
| `pemetaan_prodi_isced.csv` | Kode prodi → kode bidang luas ISCED-F 2013 | `scripts/01_siapkan_lookup.py` |

## `hasil_model/` — keluaran data mining

Ditulis oleh `notebooks/02_data_mining.ipynb` (Bagian 6 laporan). CSV dengan pemisah koma, titik desimal, dan baris judul. Jangan diubah manual: jalankan ulang notebook-nya.

| File | Baris | Kolom | Dipakai oleh |
|---|---|---|---|
| `skor_risiko.csv` | 766 | `id_mahasiswa`, `skor_risiko` (0–1, 4 desimal), `kategori_risiko` (Rendah/Sedang/Tinggi) | `etl/t04_writeback_prediksi.ktr` |
| `ambang_risiko.csv` | 3 | `kategori_risiko`, `skor_min` (batas bawah skor; Rendah = 0) | `etl/t04_writeback_prediksi.ktr` |
| `metrik_model.csv` | 6 | `metrik`, `nilai`, `batas_bawah_95`, `batas_atas_95`, `keterangan` (kinerja pada data uji) | Dashboard |
| `faktor_risiko.csv` | 8 | `urutan`, `faktor`, `kelompok`, `penurunan_auc`, `simpangan_baku`, `perubahan_yang_menaikkan_risiko`, `rasio_odds` (kosong untuk program studi) | Dashboard |

## Membuat ulang

Jalankan dari folder proyek:

```
python -I scripts/01_siapkan_lookup.py
python -I scripts/02_siapkan_makro_worldbank.py
```

Setelah itu buka `notebooks/01_eda.ipynb` dan jalankan *Run All*. Isi `hasil_model/` dibuat setelah data warehouse terisi: jalankan job ETL `etl/j00_main.kjb`, lalu *Run All* `notebooks/02_data_mining.ipynb`.
