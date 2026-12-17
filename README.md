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

## Menjalankan ulang

Dari folder proyek, dengan Python 3.13 beserta pandas, NumPy, SciPy, matplotlib, dan Jupyter:

```
python scripts/03_gambar_peta_strategi.py   # gambar peta strategi Bagian 2
```
