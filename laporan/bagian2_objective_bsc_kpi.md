# Bagian 2 — Perumusan Objective, Balanced Scorecard, dan KPI

> Draf v1 · 11 Desember 2026
> Sumber angka: `notebooks/01_eda.ipynb`. Target KPI tersimpan di `data/lookup/target_kpi.csv` dan ikut dimuat ke data warehouse.

---

## 2.1 Konteks studi kasus

Studi kasus ini memakai data sebuah institusi pendidikan tinggi di Portugal dengan **17 program studi sarjana** (15 kelas siang, 2 kelas malam) dari **9 rumpun ilmu**. Data mencakup **4.424 mahasiswa angkatan 2008–2017** (rincian sumber data ada di Bagian 3).

Status setiap mahasiswa dicatat pada akhir masa studi normal program studinya. Hasilnya menunjukkan masalah keberhasilan studi yang serius:

- **32,1%** mahasiswa putus studi (1.421 orang);
- hanya **49,9%** yang lulus tepat waktu (2.209 orang);
- **17,9%** sisanya masih belum lulus (794 orang).

## 2.2 Objective

> **"Meningkatkan keberhasilan studi mahasiswa dengan menekan angka putus studi melalui deteksi dini mahasiswa berisiko."**

Tabel 2.1 menguraikan tiga unsur objective tersebut beserta KPI yang mengukurnya.

**Tabel 2.1 Unsur objective dan KPI pengukurnya**

| Unsur objective | Makna | Diukur oleh |
|---|---|---|
| *Meningkatkan keberhasilan studi mahasiswa* | Mahasiswa lulus dalam durasi normal dengan capaian akademik yang baik | K1, K3, K4 |
| *menekan angka putus studi* | Mengurangi mahasiswa yang keluar sebelum lulus, termasuk karena kendala biaya | K2, K5 |
| *melalui deteksi dini mahasiswa berisiko* | Mengenali mahasiswa berisiko sejak semester awal agar sempat diintervensi | K6 (hasil data mining) |

## 2.3 Pemilihan perspektif Balanced Scorecard

Balanced Scorecard (Kaplan & Norton) menilai kinerja organisasi dari empat perspektif. Tabel 2.2 membandingkan keempatnya untuk studi kasus ini.

**Tabel 2.2 Perbandingan perspektif Balanced Scorecard**

| Perspektif | Pertanyaan kunci | Contoh ukuran di perguruan tinggi | Data yang tersedia | Keputusan |
|---|---|---|---|---|
| Keuangan | Bagaimana kinerja keuangan institusi? | Pendapatan per mahasiswa, biaya operasional | Tidak ada data keuangan institusi, hanya status tunggakan per mahasiswa | Tidak dipilih |
| **Pelanggan (Mahasiswa)** | **Seberapa berhasil institusi melayani mahasiswanya?** | **Kelulusan tepat waktu, angka putus studi, capaian nilai** | **Lengkap: status akhir, nilai dan unit kurikuler, kondisi finansial mahasiswa** | **Dipilih** |
| Proses Bisnis Internal | Proses apa yang harus unggul? | Rasio dosen–mahasiswa, lama layanan administrasi | Tidak ada data proses | Tidak dipilih |
| Pembelajaran & Pertumbuhan | Bagaimana organisasi terus berkembang? | Kualifikasi dosen, pelatihan, infrastruktur TI | Tidak ada data SDM dan infrastruktur | Tidak dipilih |

Perspektif **Pelanggan (Mahasiswa)** dipilih karena tiga alasan:

1. **Sesuai fokus studi kasus.** Contoh KPI pendidikan di panduan tugas besar (kelulusan tepat waktu, rata-rata nilai, angka putus studi, prediksi mahasiswa berisiko) semuanya berpusat pada mahasiswa.
2. **Didukung data.** Data terbuka di tingkat mahasiswa tersedia lengkap. Data untuk tiga perspektif lain tidak tersedia secara terbuka.
3. **Punya acuan nasional.** BAN-PT menilai kelulusan tepat waktu dan keberhasilan studi mahasiswa di instrumen akreditasi program studi (IAPS 4.0), sehingga sebagian target bisa mengacu standar resmi.

Catatan: **K5 (tunggakan biaya kuliah)** tetap termasuk perspektif Pelanggan. KPI ini tidak mengukur pendapatan institusi, melainkan kemampuan mahasiswa membiayai studinya, yaitu kondisi mahasiswa yang menentukan apakah ia bisa melanjutkan studi.

## 2.4 Sasaran strategis dan peta strategi

Objective diturunkan menjadi lima sasaran strategis (SS) dalam tiga tingkat:

- **hasil (lagging)**: menggambarkan pencapaian objective secara langsung;
- **pendorong (leading)**: memengaruhi hasil dan bisa dipantau lebih awal;
- **pemungkin (enabler)**: memungkinkan intervensi tepat sasaran.

**Tabel 2.3 Sasaran strategis**

| Kode | Sasaran strategis | Tingkat | KPI | Bukti pendukung dari EDA (Bagian 3) |
|---|---|---|---|---|
| SS1 | Meningkatkan kelulusan tepat waktu | Hasil | K1 | Baseline 49,9%, sedikit di bawah standar BAN-PT 50% |
| SS2 | Menekan angka putus studi | Hasil | K2 | Baseline 32,1%, lebih dari dua kali batas 15% |
| SS3 | Meningkatkan capaian akademik | Pendorong | K3, K4 | Unit lulus semester 1–2 adalah fitur yang paling kuat berkorelasi dengan putus studi (ρ = −0,54 dan −0,60) |
| SS4 | Menjaga keberlanjutan finansial studi | Pendorong | K5 | 86,6% mahasiswa yang menunggak biaya kuliah akhirnya putus studi, sedangkan yang lunas 24,7% |
| SS5 | Mendeteksi dini mahasiswa berisiko | Pemungkin | K6 | Data pendaftaran dan semester 1 sudah memuat sinyal risiko yang kuat |

![Gambar 2.1 Peta strategi perspektif Pelanggan (Mahasiswa)](gambar/bab2_peta_strategi.png)

*Gambar 2.1 Peta strategi perspektif Pelanggan (Mahasiswa)*

Logika sebab-akibat pada peta strategi:

- **SS5 → SS3, SS4.** Deteksi dini memberi daftar mahasiswa yang perlu pendampingan akademik (SS3) atau bantuan biaya (SS4) sebelum mereka berhenti.
- **SS3 → SS1, SS2.** Mahasiswa yang meluluskan lebih banyak unit kurikuler lebih mungkin lulus tepat waktu dan lebih kecil kemungkinannya putus studi. Pada data, mahasiswa yang lulus tepat waktu meluluskan rata-rata 93% unit, sedangkan mahasiswa yang putus studi hanya 44% (semester 1) dan 34% (semester 2).
- **SS4 → SS2.** Tunggakan biaya adalah sinyal putus studi yang paling tajam di antara faktor non-akademik.
- **SS1, SS2 → Objective.** Kedua hasil ini mengukur keberhasilan studi secara langsung.

## 2.5 Definisi KPI

**Tabel 2.4 Definisi KPI**

| Kode | KPI | Formula | Satuan | Arah | Jenis |
|---|---|---|---|---|---|
| K1 | Tingkat kelulusan tepat waktu | Σ mahasiswa berstatus *lulus tepat waktu* (Graduate) ÷ Σ mahasiswa × 100% | % | Naik ↑ | Lagging |
| K2 | Angka putus studi | Σ mahasiswa berstatus *putus studi* (Dropout) ÷ Σ mahasiswa × 100% | % | Turun ↓ | Lagging |
| K3 | Rata-rata nilai semester | (Σ nilai rata-rata semester 1 + Σ nilai rata-rata semester 2) ÷ banyaknya nilai semester yang valid | Skala 0–20 | Naik ↑ | Leading |
| K4 | Rasio kelulusan unit kurikuler | (Σ unit lulus sem. 1 + sem. 2) ÷ (Σ unit diambil sem. 1 + sem. 2) × 100% | % | Naik ↑ | Leading |
| K5 | Mahasiswa tanpa tunggakan biaya kuliah | Σ mahasiswa dengan biaya kuliah lunas ÷ Σ mahasiswa × 100% | % | Naik ↑ | Leading |
| K6 | Mahasiswa aktif yang diprediksi berisiko putus studi | Σ mahasiswa *belum lulus* (Enrolled) yang diprediksi berisiko ÷ Σ mahasiswa *belum lulus* yang sudah dinilai model × 100% | % | Turun ↓ | Leading (prediktif) |

Ketentuan perhitungan:

- **K3.** Nilai semester di dataset adalah rata-rata nilai unit yang **lulus**. Buktinya, nilai di atas 0 hampir selalu ≥ 10 (batas lulus di Portugal), dengan satu pengecualian bernilai 9,8. Nilai 0 berarti mahasiswa tidak meluluskan satu unit pun, sehingga dianggap tidak ada nilai (NULL) dan tidak ikut dirata-rata. Akibatnya, **K3 mengukur mutu kelulusan**, sedangkan **K4 mengukur banyaknya unit yang lulus**.
- **K3 dan K4** hanya dihitung untuk mahasiswa yang data kurikulernya tercatat. Ada 180 mahasiswa (seluruhnya dari prodi Desain Animasi dan Multimedia) yang bernilai 0 di semua kolom kurikuler. Data ini diperlakukan sebagai tidak tercatat (lihat Bagian 3).
- **K6** memakai populasi mahasiswa berstatus *belum lulus*: 794 orang, 766 di antaranya bisa dinilai model karena data kurikulernya tercatat. Mahasiswa disebut "diprediksi berisiko" jika skor risikonya ≥ 0,40, yaitu ambang kategori Tinggi (Bagian 6 §6.4).

## 2.6 Target KPI

**Tabel 2.5 Target dan dasar penetapannya**

| Kode | Target | Dasar penetapan |
|---|---|---|
| K1 | **≥ 50%** | Matriks Penilaian IAPS 4.0 program sarjana BAN-PT: persentase kelulusan tepat waktu (PTW) ≥ 50% mendapat skor 4 (tertinggi). |
| K2 | **≤ 15%** | Butir keberhasilan studi pada matriks yang sama: persentase keberhasilan studi (PPS) ≥ 85% mendapat skor 4. Batas putus studi = 100% − 85%. *Belum lulus* tidak dihitung sebagai gagal karena mahasiswa tersebut masih bisa lulus. |
| K3 | **≥ 13,0** | Kuartil atas (P75) capaian 16 prodi berdata kurikuler lengkap = 12,80, dibulatkan ke atas ke bilangan bulat. |
| K4 | **≥ 75%** | P75 capaian 16 prodi berdata kurikuler lengkap = 74,4%, dibulatkan ke atas ke kelipatan 5. |
| K5 | **≥ 90%** | P75 capaian 17 prodi = 88,0%, dibulatkan ke atas ke kelipatan 5. |
| K6 | **≤ 15%** | Diselaraskan dengan K2. Jika lebih dari 15% mahasiswa aktif berisiko, target K2 untuk angkatan tersebut terancam. |

Aturan penetapan target:

1. **Acuan eksternal lebih dulu.** KPI yang punya standar resmi (K1, K2) memakai standar BAN-PT untuk skor tertinggi.
2. **Benchmark internal untuk KPI tanpa standar resmi.** Target K3–K5 adalah kuartil atas (P75) capaian antar-prodi, dibulatkan ke atas. Artinya target setara dengan capaian seperempat prodi terbaik: menantang, tetapi terbukti bisa dicapai di institusi yang sama. Prodi yang data kurikulernya kurang dari 50% tercatat (Desain Animasi dan Multimedia) tidak diikutkan dalam perhitungan P75 untuk K3 dan K4.
3. **KPI prediktif mengikuti KPI hasil yang dilindunginya.** K6 diselaraskan dengan K2.

Panduan tugas besar mewajibkan setiap KPI di dashboard menampilkan status tercapai atau tidak tercapai. Status ditentukan dari arah KPI (Tabel 2.6).

**Tabel 2.6 Aturan status KPI di dashboard**

| Arah KPI | Tercapai | Tidak tercapai |
|---|---|---|
| Naik ↑ (K1, K3, K4, K5) | aktual ≥ target | aktual < target |
| Turun ↓ (K2, K6) | aktual ≤ target | aktual > target |

## 2.7 Baseline dan status awal

Baseline dihitung dari seluruh mahasiswa angkatan 2008–2017. Rincian K1–K5 per prodi dan per angkatan ada di Bagian 3. Nilai K6 berasal dari model data mining (Bagian 6).

**Tabel 2.7 Baseline KPI**

| Kode | KPI | Target | Baseline | Selisih | Status | Prodi tercapai | Angkatan tercapai |
|---|---|---|---|---|---|---|---|
| K1 | Tingkat kelulusan tepat waktu | ≥ 50% | 49,9% | −0,07 poin | Tidak tercapai | 6 dari 17 | 5 dari 10 |
| K2 | Angka putus studi | ≤ 15% | 32,1% | +17,1 poin | Tidak tercapai | 0 dari 17 | 0 dari 10 |
| K3 | Rata-rata nilai semester | ≥ 13,0 | 12,72 | −0,28 | Tidak tercapai | 2 dari 16 | 1 dari 10 |
| K4 | Rasio kelulusan unit kurikuler | ≥ 75% | 73,1% | −1,9 poin | Tidak tercapai | 4 dari 16 | 4 dari 10 |
| K5 | Mahasiswa tanpa tunggakan biaya | ≥ 90% | 88,1% | −1,9 poin | Tidak tercapai | 4 dari 17 | 4 dari 10 |
| K6 | Mahasiswa aktif diprediksi berisiko | ≤ 15% | 53,4% | +38,4 poin | Tidak tercapai | 0 dari 16 | 0 dari 10 |

Interpretasi:

- **Belum ada KPI yang tercapai** di tingkat institusi. Namun K1, K4, dan K5 tinggal kurang dari 2 poin dari target.
- **K2 adalah masalah utama.** Tidak satu pun prodi atau angkatan yang mencapai ≤ 15%. Yang paling dekat adalah Keperawatan (15,4%).
- **Angkatan 2014–2016 sudah memenuhi K1, K4, dan K5.** Jadi target ini realistis dan arah perbaikannya sudah ada.
- **Angkatan 2017 turun tajam di K5 (80,7%).** Ini sinyal peringatan finansial untuk angkatan terbaru.
- **K6 menguatkan pesan K2.** Lebih dari separuh mahasiswa aktif punya profil semester 1 yang mirip mahasiswa yang putus studi. Angka ini tanda peringatan, bukan ramalan (Bagian 6 §6.8).

## 2.8 Inisiatif strategis

Inisiatif disusun dari temuan EDA, lalu dipertajam dengan hasil data mining (Bagian 6 §6.10) menjadi rekomendasi eksekutif di Bagian 7.

**Tabel 2.8 Inisiatif per sasaran strategis**

| Sasaran | Inisiatif | KPI terdampak | Dasar temuan |
|---|---|---|---|
| SS1 | Pemantauan kemajuan studi tiap semester dan pendampingan dosen wali bagi mahasiswa yang tertinggal unit, diprioritaskan pada prodi dengan proporsi *belum lulus* tinggi | K1 | Teknik Informatika: 37,6% belum lulus dan hanya 8,2% lulus tepat waktu; Manajemen: 28,4% belum lulus |
| SS2 | Program retensi untuk kelompok paling rentan: kelas malam dan mahasiswa dewasa (jadwal fleksibel, kelas daring, mentor) | K2 | Putus studi kelas malam 42,9% (siang 30,8%); jalur usia > 23 tahun 55,4%; usia masuk 26–30 tahun 59,8% |
| SS2 | Prioritas program studi dan rumpun dengan putus studi tertinggi | K2 | Ekuinkultur 55,3%, Teknik Informatika 54,1%, Manajemen malam 50,7%; rumpun Bisnis, administrasi dan hukum menyumbang ±365 mahasiswa putus studi |
| SS3 | Remedial dan tutor sebaya untuk unit semester 1, dengan peringatan otomatis bila rasio unit lulus semester 1 di bawah 50% | K3, K4 | Mahasiswa yang putus studi rata-rata hanya meluluskan 44% unit di semester 1; 36,7% tidak lulus satu unit pun |
| SS4 | Skema cicilan, bantuan biaya berbasis kebutuhan, perluasan beasiswa, dan peringatan dini saat mahasiswa mulai menunggak | K5, K2 | Menunggak: 86,6% putus studi; penerima beasiswa: 12,2%; K5 angkatan 2017 turun ke 80,7% |
| SS5 | Menjalankan model prediksi risiko setiap akhir semester 1 dan meneruskan daftar mahasiswa berisiko ke dosen wali serta unit konseling | K6 | Prediktor terkuat sudah tersedia di akhir semester 1 (rasio unit lulus, status biaya, program studi, beasiswa) |

## 2.9 Keterlacakan KPI ke data

Semua KPI dapat dihitung dari data utama dan hasil model. Nama measure di kolom ketiga sudah final. Rumus SQL lengkapnya, termasuk aturan cakupan data, ada di Bagian 4 §4.6 (Tabel 4.5).

**Tabel 2.9 Sumber data dan rencana perhitungan KPI di data warehouse**

| KPI | Kolom sumber (dataset) | Rencana perhitungan di DW | Dimensi analisis |
|---|---|---|---|
| K1 | `Target` = Graduate | `SUM(flag_lulus_tepat_waktu) / SUM(jumlah_mahasiswa)` | Angkatan, prodi/rumpun, waktu kuliah, mahasiswa, jalur masuk, finansial |
| K2 | `Target` = Dropout | `SUM(flag_dropout) / SUM(jumlah_mahasiswa)` | Sama dengan K1 |
| K3 | `Curricular units 1st/2nd sem (grade)`, `(approved)` | `(SUM(nilai_rata_s1) + SUM(nilai_rata_s2)) / (COUNT(nilai_rata_s1) + COUNT(nilai_rata_s2))`; nilai NULL tidak dihitung | Sama dengan K1 |
| K4 | `Curricular units 1st/2nd sem (approved)`, `(enrolled)` | `(SUM(unit_lulus_s1) + SUM(unit_lulus_s2)) / (SUM(unit_diambil_s1) + SUM(unit_diambil_s2))` | Sama dengan K1 |
| K5 | `Tuition fees up to date` | `SUM(jumlah_mahasiswa)` dengan `dim_finansial.kode_biaya_lunas = 1` ÷ `SUM(jumlah_mahasiswa)` | Sama dengan K1 |
| K6 | `Target` = Enrolled + skor risiko hasil model | Jumlah mahasiswa *belum lulus* yang kategori risikonya dihitung berisiko (`dim_kategori_risiko.dihitung_berisiko`, yaitu `skor_risiko` ≥ ambang) ÷ jumlah mahasiswa *belum lulus* yang sudah dinilai model | Angkatan, prodi/rumpun, kategori risiko |

---

## Referensi

- Kaplan, R. S., & Norton, D. P. (1996). *The Balanced Scorecard: Translating Strategy into Action*. Harvard Business School Press.
- BAN-PT (2019). Lampiran 6a Peraturan BAN-PT No. 5 Tahun 2019 tentang Instrumen Akreditasi Program Studi (IAPS 4.0): Matriks Penilaian Program Sarjana. https://www.banpt.or.id/wp-content/uploads/2019/10/Lampiran-6a-PerBAN-PT-5-2019-tentang-IAPS-Matriks-Penilaian-Program-Sarjana.pdf
- Realinho, V., Vieira Martins, M., Machado, J., & Baptista, L. (2021). *Predict Students' Dropout and Academic Success* [Dataset]. UCI Machine Learning Repository. https://doi.org/10.24432/C5MC89
