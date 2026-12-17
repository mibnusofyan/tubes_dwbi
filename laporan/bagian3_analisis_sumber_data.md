# Bagian 3 — Analisis Sumber Data

> Draf v1 · 11 Desember 2026
> Notebook EDA: `notebooks/01_eda.ipynb` · Gambar: `laporan/gambar/` · Skrip penyiapan data: `scripts/`

---

## 3.1 Ringkasan sumber data

Data warehouse dibangun dari **satu data utama** dan **dua data pendukung**. Codebook data utama dipakai sebagai tabel referensi kode.

**Tabel 3.1 Sumber data**

| No | Sumber | Peran | Isi yang dipakai | Format dan ukuran | Lisensi | File di proyek |
|---|---|---|---|---|---|---|
| 1 | *Predict Students' Dropout and Academic Success*, UCI Machine Learning Repository #697 (Realinho dkk., 2021) | **Data utama** | 4.424 mahasiswa × 36 fitur + 1 target | CSV pemisah `;`, 533 KB | CC BY 4.0 | `data/raw/uci_697/data.csv` |
| 2 | Metadata dataset UCI #697 (API UCI) | Referensi kode | Deskripsi variabel dan arti kode pada kolom kategorikal | JSON → 8 tabel lookup CSV | CC BY 4.0 | `data/raw/uci_697_codebook/metadata.json` → `data/lookup/` |
| 3 | World Bank Open Data, indikator Portugal | **Data pendukung 1** | Tingkat pengangguran, inflasi, dan pertumbuhan PDB per tahun | JSON (API) → CSV, 16 tahun (2005–2020) | CC BY 4.0 | `data/raw/worldbank/` → `data/pendukung/makro_portugal_worldbank.csv` |
| 4 | ISCED-F 2013 (*ISCED Fields of Education and Training*), UNESCO Institute for Statistics | **Data pendukung 2** | 11 bidang luas pendidikan + "tidak diketahui" | CSV, disusun dari dokumen klasifikasi | – | `data/pendukung/isced_f2013_bidang_luas.csv`, `data/pendukung/pemetaan_prodi_isced.csv` |

Data pendukung dipilih untuk mengisi kekurangan data utama (Tabel 3.2).

**Tabel 3.2 Kekurangan data utama dan data pendukung yang melengkapinya**

| Kekurangan data utama | Dilengkapi oleh | Hasil di data warehouse |
|---|---|---|
| Tidak ada kolom tahun, sehingga tren antar-angkatan tidak bisa dianalisis | World Bank (dicocokkan dengan kolom makro dataset) | Tahun angkatan 2008–2017 + konteks ekonomi di `dim_waktu` |
| Tidak ada pengelompokan program studi | ISCED-F 2013 | Hierarki rumpun → prodi di `dim_program_studi` |
| Kolom kategorikal berupa kode angka | Codebook UCI | Label Bahasa Indonesia dan kelompok ringkas di tabel dimensi |

## 3.2 Data utama

### 3.2.1 Asal dan cakupan

- Dataset disusun dari beberapa basis data terpisah di sebuah institusi pendidikan tinggi di Portugal. Tujuannya mengurangi putus studi dan kegagalan akademik dengan machine learning, yaitu mengenali mahasiswa berisiko sejak awal studi. Proyek ini didanai program SATDAP (POCI-05-5762-FSE-000191).
- **Satu baris = satu mahasiswa.** Kolomnya berisi:
  - informasi yang sudah diketahui saat pendaftaran: jalur akademik, demografi, dan sosial-ekonomi;
  - kinerja akademik pada akhir semester 1 dan 2.
- **Target** adalah status mahasiswa pada akhir durasi normal program studinya: *Dropout* (putus studi), *Enrolled* (masih terdaftar/belum lulus), atau *Graduate* (lulus tepat waktu).
- Pembuat dataset sudah menangani anomali, *outlier* yang tidak bisa dijelaskan, dan *missing value*. Mereka juga menyarankan pembagian data latih dan uji 80:20.

### 3.2.2 Struktur variabel

**Tabel 3.3 Kelompok variabel data utama dan rencana pemakaiannya**

| Kelompok | Kolom asli | Tipe | Isi / rentang | Rencana di DW |
|---|---|---|---|---|
| Identitas | (tidak ada) | – | Tidak ada ID mahasiswa | ID dibuat dari nomor baris saat ETL |
| Demografi | `Marital status` | Kode (6) | Lajang, menikah, cerai mati, cerai hidup, hidup bersama tanpa nikah, pisah secara hukum | `dim_mahasiswa` |
| | `Nacionality` | Kode (21) | 21 kewarganegaraan; 97,5% Portugal | `dim_mahasiswa` (+ kawasan) |
| | `Gender` | Biner | 1 = laki-laki, 0 = perempuan | `dim_mahasiswa` |
| | `Age at enrollment` | Bilangan bulat | 17–70 tahun (median 20) | `dim_mahasiswa` (+ kelompok usia) |
| | `International`, `Displaced`, `Educational special needs` | Biner | Mahasiswa asing, perantau, berkebutuhan khusus | `dim_mahasiswa` |
| Jalur akademik saat masuk | `Application mode` | Kode (18) | Jalur pendaftaran | `dim_jalur_masuk` (+ 7 kategori) |
| | `Application order` | Bilangan bulat | 0–9; nilai 1 (pilihan pertama) = 68,4% | `dim_jalur_masuk` |
| | `Course` | Kode (17) | Program studi | `dim_program_studi` |
| | `Daytime/evening attendance` | Biner | Kelas siang/malam | Atribut `dim_program_studi` |
| | `Previous qualification` | Kode (17) | Pendidikan terakhir sebelum masuk | `dim_pendidikan` (peran: pendidikan sebelumnya) |
| | `Previous qualification (grade)`, `Admission grade` | Desimal | 95–190 (skala 0–200) | Measure fakta |
| Latar keluarga | `Mother's / Father's qualification` | Kode (29 / 34) | Pendidikan ibu / ayah | `dim_pendidikan` (peran: ibu, ayah) |
| | `Mother's / Father's occupation` | Kode (32 / 46) | Pekerjaan ibu / ayah | `dim_pekerjaan` (peran: ibu, ayah) |
| Finansial | `Debtor`, `Tuition fees up to date`, `Scholarship holder` | Biner | Debitur, biaya kuliah lunas, penerima beasiswa | `dim_finansial` (*junk dimension*) |
| Kinerja semester 1 dan 2 | `Curricular units 1st/2nd sem (credited, enrolled, evaluations, approved, grade, without evaluations)` | Bilangan bulat / desimal | 6 kolom per semester; nilai skala 0–20 | Measure fakta |
| Makroekonomi | `Unemployment rate`, `Inflation rate`, `GDP` | Desimal | 10, 9, dan 10 nilai unik | Diturunkan menjadi tahun angkatan → `dim_waktu` |
| Target | `Target` | Teks (3 kelas) | Dropout, Enrolled, Graduate | `dim_status_akademik` + *flag* di fakta |

Angka dalam kurung pada tipe "Kode" adalah banyaknya kode yang benar-benar muncul di data.

## 3.3 Data pendukung

### 3.3.1 Data pendukung 1: indikator makroekonomi Portugal (World Bank)

**Tabel 3.4 Indikator World Bank yang dipakai**

| Indikator | Kode World Bank | Satuan | Padanan kolom dataset |
|---|---|---|---|
| Tingkat pengangguran (estimasi nasional) | `SL.UEM.TOTL.NE.ZS` | % angkatan kerja | `Unemployment rate` |
| Inflasi harga konsumen | `FP.CPI.TOTL.ZG` | % per tahun | `Inflation rate` |
| Pertumbuhan PDB | `NY.GDP.MKTP.KD.ZG` | % per tahun | `GDP` |

- Data diunduh lewat API World Bank (format JSON) untuk tahun 2005–2020, lalu digabung menjadi satu CSV oleh `scripts/02_siapkan_makro_worldbank.py`.
- Estimasi pengangguran versi model ILO (`SL.UEM.TOTL.ZS`) ikut diunduh sebagai pembanding. Untuk Portugal 2008–2017, nilainya identik dengan estimasi nasional.

**Cara menurunkan tahun angkatan.** Kolom makro di dataset hanya punya 10 kombinasi nilai. Setiap kombinasi dicocokkan dengan setiap tahun 2005–2020 memakai jarak absolut:

> jarak = |Δ pengangguran| + |Δ inflasi| + |Δ pertumbuhan PDB|

Tahun dengan jarak terkecil dipilih sebagai tahun angkatan. Hasilnya ada di Tabel 3.5.

**Tabel 3.5 Pemetaan kolom makro dataset → tahun angkatan**

| Pengangguran | Inflasi | PDB | Jumlah mahasiswa | Tahun angkatan | Jarak | Kandidat kedua (jarak) |
|---|---|---|---|---|---|---|
| 7,6 | 2,6 | 0,32 | 571 | 2008 | 0,06 | 2005 (0,80) |
| 9,4 | −0,8 | −3,12 | 533 | 2009 | 0,07 | 2016 (8,19) |
| 10,8 | 1,4 | 1,74 | 525 | 2010 | 0,03 | 2016 (1,31) |
| 12,7 | 3,7 | −1,70 | 419 | 2011 | 0,08 | 2012 (6,09) |
| 15,5 | 2,8 | −4,06 | 397 | 2012 | 0,05 | 2011 (5,98) |
| 16,2 | 0,3 | −0,92 | 362 | 2013 | 0,13 | 2014 (4,56) |
| 13,9 | −0,3 | 0,79 | 390 | 2014 | 0,09 | 2015 (3,09) |
| 12,4 | 0,5 | 1,79 | 445 | 2015 | 0,21 | 2016 (1,66) |
| 11,1 | 0,6 | 2,02 | 414 | 2016 | 0,07 | 2010 (1,41) |
| 8,9 | 1,4 | 3,51 | 368 | 2017 | 0,25 | 2018 (2,90) |

Pemetaan ini dinilai valid karena empat alasan:

1. **Unik.** Kesepuluh kombinasi jatuh ke sepuluh tahun yang berbeda.
2. **Berurutan.** Tahunnya membentuk deret 2008–2017 tanpa celah.
3. **Selisih jelas.** Jarak terbaik paling besar 0,25, sedangkan kandidat kedua paling kecil berjarak 0,80.
4. **Lengkap.** Seluruh 4.424 mahasiswa mendapat tahun angkatan.

Selisih kecil (≤ 0,25) wajar karena dataset membulatkan angka ke 1–2 desimal, dan sumber atau versi data makronya mungkin berbeda dari rilis World Bank saat ini.

Dua catatan untuk ETL:

- **Pencocokan wajib memakai ketiga indikator.** Tingkat pengangguran saja tidak cukup, karena nilai ±7,6% muncul di tahun 2005 maupun 2008.
- **Asumsi yang dipakai:** nilai makro di dataset mewakili tahun mahasiswa masuk. Dokumentasi dataset tidak menyebutkannya secara eksplisit, jadi asumsi ini dicatat sebagai keterbatasan (subbab 3.7.5).

Hasil pemetaan disimpan di `data/pendukung/pemetaan_makro_tahun.csv` dan dipakai ETL sebagai tabel lookup. Setiap tahun juga diberi atribut **periode ekonomi**:

- **2008–2010:** krisis finansial global;
- **2011–2014:** krisis utang dan program bantuan Troika (Komisi Eropa, ECB, dan IMF);
- **2015–2017:** pemulihan.

### 3.3.2 Data pendukung 2: rumpun bidang studi ISCED-F 2013

ISCED-F 2013 adalah klasifikasi bidang pendidikan dari UNESCO dengan tiga tingkat: bidang luas (2 digit), bidang sempit (3 digit), dan bidang rinci (4 digit). Tingkat **bidang luas** dipakai sebagai rumpun di atas program studi. Pemetaan disusun berdasarkan bidang rinci yang paling sesuai dengan nama prodi.

**Tabel 3.6 Pemetaan program studi → rumpun ISCED-F 2013**

| Kode | Program studi | Waktu kuliah | Rumpun (bidang luas) | Dasar pemetaan (bidang rinci/sempit) |
|---|---|---|---|---|
| 9853 | Pendidikan Dasar | Siang | 01 Pendidikan | 0113 Pendidikan guru tanpa spesialisasi mata pelajaran |
| 171 | Desain Animasi dan Multimedia | Siang | 02 Seni dan humaniora | 0211 Teknik audio-visual dan produksi media |
| 9070 | Desain Komunikasi | Siang | 02 Seni dan humaniora | 021 Seni (desain) |
| 9773 | Jurnalistik dan Komunikasi | Siang | 03 Ilmu sosial, jurnalistik dan informasi | 0321 Jurnalistik dan pelaporan |
| 9147 | Manajemen | Siang | 04 Bisnis, administrasi dan hukum | 0413 Manajemen dan administrasi |
| 9991 | Manajemen (kelas malam) | Malam | 04 Bisnis, administrasi dan hukum | 0413 Manajemen dan administrasi |
| 9670 | Manajemen Periklanan dan Pemasaran | Siang | 04 Bisnis, administrasi dan hukum | 0414 Pemasaran dan periklanan |
| 9119 | Teknik Informatika | Siang | 06 Teknologi informasi dan komunikasi | 0613 Pengembangan dan analisis perangkat lunak |
| 33 | Teknologi Produksi Biofuel | Siang | 07 Teknik, manufaktur dan konstruksi | 071 Teknik dan keteknikan |
| 9003 | Agronomi | Siang | 08 Pertanian, kehutanan, perikanan dan kedokteran hewan | 0811 Produksi tanaman dan peternakan |
| 9130 | Ekuinkultur (Peternakan Kuda) | Siang | 08 Pertanian, kehutanan, perikanan dan kedokteran hewan | 0811 Produksi tanaman dan peternakan |
| 9085 | Keperawatan Hewan | Siang | 08 Pertanian, kehutanan, perikanan dan kedokteran hewan | 0841 Kedokteran hewan |
| 9500 | Keperawatan | Siang | 09 Kesehatan dan kesejahteraan | 0913 Keperawatan dan kebidanan |
| 9556 | Kesehatan Gigi dan Mulut | Siang | 09 Kesehatan dan kesejahteraan | 0911 Studi kedokteran gigi |
| 9238 | Pekerjaan Sosial | Siang | 09 Kesehatan dan kesejahteraan | 0923 Pekerjaan sosial dan konseling |
| 8014 | Pekerjaan Sosial (kelas malam) | Malam | 09 Kesehatan dan kesejahteraan | 0923 Pekerjaan sosial dan konseling |
| 9254 | Pariwisata | Siang | 10 Jasa | 1015 Perjalanan, pariwisata dan rekreasi |

Hasilnya, 17 prodi terbagi ke **9 dari 11 rumpun**. Rumpun 05 (ilmu alam, matematika dan statistika) tidak punya prodi.

### 3.3.3 Tabel referensi kode (codebook)

Codebook di metadata UCI diurai oleh `scripts/01_siapkan_lookup.py` menjadi tabel lookup. Label diterjemahkan ke Bahasa Indonesia, dan kode yang terlalu rinci dikelompokkan supaya mudah dipakai di dashboard.

**Tabel 3.7 Tabel lookup hasil codebook**

| File | Baris | Atribut tambahan untuk DW |
|---|---|---|
| `program_studi.csv` | 17 | Nama prodi (Indonesia), waktu kuliah |
| `jalur_masuk.csv` | 18 | 7 kategori jalur: seleksi reguler, jalur usia > 23 tahun, pindahan/alih program, pemegang ijazah lain, peraturan khusus, kontingen khusus kepulauan, mahasiswa internasional |
| `pendidikan.csv` | 35 | 5 jenjang ringkas: dasar atau lebih rendah, menengah, pendidikan tinggi, pascasarjana, tidak diketahui |
| `pekerjaan.csv` | 49 | 13 kelompok pekerjaan (mengikuti kelompok besar ISCO) |
| `kewarganegaraan.csv` | 21 | Negara + 5 kawasan |
| `status_pernikahan.csv` | 6 | Label Indonesia |
| `kode_biner.csv` | 16 | Label untuk 8 kolom biner |
| `status_akademik.csv` | 3 | Label Indonesia + `flag_dropout`, `flag_lulus_tepat_waktu` |

Selain itu, `target_kpi.csv` (6 baris) menyimpan definisi dan target KPI dari Bagian 2.

## 3.4 EDA data utama

### 3.4.1 Profil data

- **4.424 baris × 37 kolom** (36 fitur + 1 target), **tanpa duplikat dan tanpa *missing value***.
- Semua fitur bertipe angka. Sembilan kolom kategorikal disimpan sebagai **kode nominal**, sehingga harus di-*decode* sebelum dianalisis.
- Kolom makro hanya punya 9–10 nilai unik. Ini petunjuk bahwa kolom tersebut adalah penanda kelompok (tahun), bukan atribut individu (dibuktikan di subbab 3.3.1).

### 3.4.2 Kualitas data

**Tabel 3.8 Hasil pemeriksaan kualitas data**

| Aspek | Hasil pemeriksaan | Tindak lanjut di ETL |
|---|---|---|
| Format file | Ada BOM UTF-8 di awal file, karakter tab tersembunyi di nama kolom `Daytime/evening attendance`, typo `Nacionality`, dan angka desimal panjang (mis. 12,285714…) | Baca dengan encoding UTF-8 (BOM dibuang), *trim* dan ganti nama kolom, simpan nilai sebagai `NUMERIC` berpresisi tetap |
| Referensi kode | Tidak ada kode di luar codebook pada 9 kolom berkode | Decode lewat tabel lookup; sediakan anggota "Tidak diketahui" untuk kode baru |
| Logika unit kurikuler | Unit lulus tidak pernah melebihi unit yang diambil | Tidak perlu koreksi |
| Nilai semester 0 | Nilai 0 **selalu** berarti tidak ada unit lulus (718 baris di semester 1, 870 di semester 2). Nilai di atas 0 hampir selalu ≥ 10, kecuali satu nilai 9,8 | Nilai 0 dengan unit lulus 0 → `NULL` |
| Data kurikuler tidak tercatat | 180 mahasiswa bernilai 0 di **seluruh 12 kolom kurikuler**, termasuk unit yang diambil. Semuanya dari prodi Desain Animasi dan Multimedia (83,7% dari 215 mahasiswanya), padahal 75 di antaranya lulus tepat waktu | Measure kurikuler → `NULL` dan `kurikuler_tercatat = false`; K3–K4 prodi ini diberi catatan "data tidak lengkap" |
| Konsistensi antar-kolom | Waktu kuliah 100% konsisten dengan prodi (kode 8014 dan 9991 = kelas malam); status internasional 100% konsisten dengan kewarganegaraan | Simpan sebagai atribut dimensi, bukan di tabel fakta |
| Urutan pilihan | Codebook menyebut 0 = pilihan pertama, tetapi nilai 0 dan 9 masing-masing hanya muncul sekali, sedangkan nilai 1 mencakup 68,4% data. Artinya 1 = pilihan pertama | Dipakai apa adanya (dampaknya hanya 2 baris) |
| Usia > 40 tahun | 225 mahasiswa (maksimum 70 tahun) | Bukan kesalahan data karena ada jalur khusus usia > 23 tahun. Tetap dipakai dan dikelompokkan |

Kesimpulannya, kualitas data utama **baik**. Pekerjaan ETL terutama berupa *decode*, penamaan ulang, konversi nilai 0 → NULL, dan penurunan atribut baru.

### 3.4.3 Distribusi status akhir

![Gambar 3.1 Status akhir mahasiswa](gambar/eda_01_distribusi_status.png)

*Gambar 3.1 Status akhir mahasiswa*

- **Lulus tepat waktu: 2.209 (49,9%)**, **putus studi: 1.421 (32,1%)**, **belum lulus: 794 (17,9%)**.
- Ketiga kelas tidak seimbang. Untuk data mining, model dilatih pada *Dropout* vs *Graduate* (1.421 : 2.209 ≈ 39 : 61). Ketidakseimbangan sebesar ini sedang dan cukup ditangani dengan *stratified split* dan penyesuaian ambang klasifikasi (Bagian 6 §6.4).

### 3.4.4 Distribusi fitur numerik

![Gambar 3.2 Distribusi fitur numerik utama](gambar/eda_02_histogram_numerik.png)

*Gambar 3.2 Distribusi fitur numerik utama*

**Tabel 3.9 Statistik deskriptif fitur numerik utama**

| Fitur | n | Rata-rata | Simpangan baku | Min | Median | Maks |
|---|---|---|---|---|---|---|
| Usia saat masuk (tahun) | 4.424 | 23,27 | 7,59 | 17 | 20 | 70 |
| Nilai masuk (0–200) | 4.424 | 126,98 | 14,48 | 95,0 | 126,1 | 190,0 |
| Unit diambil sem. 1 | 4.244 | 6,54 | 2,16 | 1 | 6 | 26 |
| Unit lulus sem. 1 | 4.244 | 4,91 | 3,00 | 0 | 5 | 26 |
| Nilai rata-rata sem. 1 (0–20) | 4.244 | 11,09 | 4,41 | 0 | 12,33 | 18,88 |
| Unit diambil sem. 2 | 4.244 | 6,50 | 1,82 | 1 | 6 | 23 |
| Unit lulus sem. 2 | 4.244 | 4,62 | 2,93 | 0 | 5 | 20 |
| Nilai rata-rata sem. 2 (0–20) | 4.244 | 10,66 | 4,87 | 0 | 12,33 | 18,57 |

Kolom kurikuler dihitung tanpa 180 mahasiswa yang data kurikulernya tidak tercatat (n = 4.244).

- **Usia saat masuk menceng ke kanan.** Mayoritas lulusan sekolah menengah (median 20 tahun), tetapi kuartil atasnya 25 tahun. Kelompok mahasiswa dewasa cukup besar.
- **Nilai masuk mendekati distribusi normal.**
- **Nilai semester bimodal.** Ada batang di angka 0 (538 mahasiswa di semester 1 dan 690 di semester 2 tanpa unit lulus) dan puncak utama di 11–14. Karena 0 bukan nilai sebenarnya, rata-rata nilai mentah semester 1 (11,09) jauh di bawah rata-rata nilai yang valid (12,70).

### 3.4.5 Status akhir per program studi

![Gambar 3.3 Komposisi status akhir per program studi](gambar/eda_03_status_per_prodi.png)

*Gambar 3.3 Komposisi status akhir per program studi*

**Tabel 3.10 Status akhir per program studi (diurutkan dari putus studi tertinggi)**

| Program studi | n | Putus studi | Belum lulus | Lulus tepat waktu |
|---|---|---|---|---|
| Teknologi Produksi Biofuel | 12 | 66,7% | 25,0% | 8,3% |
| Ekuinkultur (Peternakan Kuda) | 141 | 55,3% | 14,9% | 29,8% |
| Teknik Informatika | 170 | 54,1% | 37,6% | 8,2% |
| Manajemen (kelas malam) | 268 | 50,7% | 20,1% | 29,1% |
| Pendidikan Dasar | 192 | 44,3% | 26,0% | 29,7% |
| Agronomi | 210 | 41,0% | 17,6% | 41,4% |
| Kesehatan Gigi dan Mulut | 86 | 38,4% | 19,8% | 41,9% |
| Desain Animasi dan Multimedia | 215 | 38,1% | 17,2% | 44,7% |
| Pariwisata | 252 | 38,1% | 16,3% | 45,6% |
| Manajemen Periklanan dan Pemasaran | 268 | 35,4% | 17,9% | 46,6% |
| Manajemen | 380 | 35,3% | 28,4% | 36,3% |
| Pekerjaan Sosial (kelas malam) | 215 | 33,0% | 9,8% | 57,2% |
| Jurnalistik dan Komunikasi | 331 | 30,5% | 10,3% | 59,2% |
| Keperawatan Hewan | 337 | 26,7% | 22,3% | 51,0% |
| Desain Komunikasi | 226 | 22,6% | 18,6% | 58,8% |
| Pekerjaan Sosial | 355 | 18,3% | 11,8% | 69,9% |
| Keperawatan | 766 | 15,4% | 13,1% | 71,5% |

- Angka putus studi berkisar dari **15,4% (Keperawatan, prodi terbesar)** sampai **55,3% (Ekuinkultur)** dan **54,1% (Teknik Informatika)**. Biofuel (66,7%) hanya punya 12 mahasiswa, jadi angkanya kurang stabil.
- **Teknik Informatika punya masalah ganda.** Hanya 8,2% yang lulus tepat waktu, dan 37,6% masih belum lulus di akhir masa studi normal.
- **Kelas malam lebih rentan** daripada kelas siang di bidang yang sama: Manajemen 50,7% vs 35,3%, Pekerjaan Sosial 33,0% vs 18,3%.

### 3.4.6 Faktor mahasiswa

![Gambar 3.4 Persentase putus studi per faktor mahasiswa](gambar/eda_04_putus_studi_per_faktor.png)

*Gambar 3.4 Persentase putus studi per faktor mahasiswa (garis putus-putus = rata-rata 32,1%)*

**Tabel 3.11 Persentase putus studi per faktor**

| Faktor | Kategori berisiko | Pembanding | Catatan |
|---|---|---|---|
| Biaya kuliah | Menunggak: **86,6%** (n = 528) | Lunas: 24,7% | Hanya 29 dari 2.209 lulusan tepat waktu yang menunggak |
| Status utang | Debitur: **62,0%** (n = 503) | Bukan debitur: 28,3% | 46,6% mahasiswa yang menunggak juga debitur |
| Beasiswa | Bukan penerima: 38,7% | Penerima: **12,2%** (n = 1.099) | 76,0% penerima beasiswa lulus tepat waktu |
| Usia saat masuk | 26–30 tahun: **59,8%**; > 30 tahun: 53,6% | 17–19 tahun: 21,0% | Naik tajam setelah usia 22 |
| Jalur masuk | Usia > 23 tahun: **55,4%** (n = 785) | Seleksi reguler: 23,9% (n = 2.704) | Kontingen kepulauan 13,0%, mahasiswa internasional 16,7% |
| Gender | Laki-laki: **45,1%** (n = 1.556) | Perempuan: 25,1% (n = 2.868) | – |
| Waktu kuliah | Malam: **42,9%** (n = 483) | Siang: 30,8% | Median usia kelas malam 32 tahun, kelas siang 20 tahun |
| Perantau | Bukan perantau: 37,6% | Perantau: 27,6% | Bias usia; pada usia ≤ 22 tahun bedanya hilang (bukan perantau 22,3%, perantau 22,9%) |
| Status pernikahan | Menikah: 47,2% (n = 379) | Lajang: 30,2% | Bias usia; pada usia ≥ 26 tahun justru lajang lebih tinggi (lajang 62,0%, menikah 48,7%) |
| Pendidikan orang tua | Tidak diketahui: **74,0%** (n = 100) | Jenjang lain: 30–32% | Selain kategori "tidak diketahui", jenjang pendidikan orang tua hampir tidak membedakan |
| Mahasiswa internasional | Internasional: 29,1% (n = 110) | Domestik: 32,2% | Tidak berpengaruh |

Temuan penting:

1. **Faktor finansial adalah sinyal terkuat** di luar kinerja akademik.
2. **Usia adalah faktor dasar.** Usia menjelaskan sebagian besar perbedaan pada jalur masuk, kelas malam, status pernikahan, dan status perantau. Perantau dan status pernikahan tampak berpengaruh, tetapi efeknya hilang atau berbalik setelah usia dikendalikan. Karena itu, analisis di dashboard perlu selalu bisa dipecah per kelompok usia.
3. Kategori **"tidak diketahui"** pada pendidikan orang tua dipertahankan sebagai anggota dimensi tersendiri, tidak diubah menjadi NULL, karena kategori ini justru membawa informasi risiko.

### 3.4.7 Kinerja akademik semester 1 dan 2

![Gambar 3.5 Kinerja akademik semester 1 dan 2 per status akhir](gambar/eda_05_kinerja_akademik.png)

*Gambar 3.5 Kinerja akademik semester 1 dan 2 per status akhir*

**Tabel 3.12 Kinerja akademik per status akhir (4.244 mahasiswa dengan data kurikuler tercatat)**

| Status akhir | Nilai rata-rata sem. 1 / sem. 2 | Unit lulus dari unit diambil sem. 1 / sem. 2 | Tanpa unit lulus sem. 1 / sem. 2 |
|---|---|---|---|
| Putus studi | 12,12 / 12,08 | 43,8% / 33,6% | 36,7% / 48,4% |
| Belum lulus | 12,22 / 12,16 | 72,4% / 68,3% | 5,6% / 5,2% |
| Lulus tepat waktu | 13,10 / 13,14 | 93,4% / 93,2% | 0,1% / 0,0% |
| Semua | 12,70 / 12,73 | 75,1% / 71,2% | – |

Nilai rata-rata hanya dihitung untuk mahasiswa yang punya unit lulus.

- **Nilai rata-rata hampir tidak membedakan status akhir.** Selisih antara lulus tepat waktu dan putus studi hanya sekitar 1 poin dari skala 20. Ini wajar karena nilai semester hanya dihitung dari unit yang lulus.
- **Yang membedakan adalah banyaknya unit yang berhasil diluluskan.** Mahasiswa yang putus studi rata-rata hanya meluluskan 44% unit di semester 1, lalu turun menjadi 34% di semester 2. Lebih dari sepertiganya tidak lulus satu unit pun di semester 1.
- Implikasi:
  - **K4 lebih tajam sebagai indikator dini** daripada K3.
  - Data semester 1 sudah cukup untuk skenario *early warning* di Bagian 6.

### 3.4.8 Korelasi dengan putus studi

![Gambar 3.6 Korelasi 15 fitur terkuat dengan status putus studi](gambar/eda_06_korelasi_putus_studi.png)

*Gambar 3.6 Korelasi Spearman 15 fitur terkuat dengan status putus studi*

- **Lima fitur terkuat semuanya berlawanan arah dengan putus studi:** unit lulus semester 2 (ρ = −0,60), unit lulus semester 1 (−0,54), nilai semester 2 (−0,52), nilai semester 1 (−0,45), dan biaya kuliah lunas (−0,43).
- **Fitur yang searah dengan putus studi:** usia saat masuk (+0,28), debitur (+0,23), dan laki-laki (+0,20). Penerima beasiswa berlawanan arah (−0,25).
- **Korelasi nilai sebagian besar berasal dari nilai 0.** Jika mahasiswa tanpa unit lulus dikeluarkan, korelasinya turun ke −0,25 (semester 1, n = 3.706) dan −0,24 (semester 2, n = 3.554). Ini konsisten dengan temuan 3.4.7.
- **Indikator makro hampir tidak berkorelasi di tingkat individu** (|ρ| ≤ 0,06). Karena itu, indikator makro tidak dijadikan prediktor utama model, tetapi tetap dipakai sebagai konteks di `dim_waktu`.

## 3.5 EDA data pendukung

### 3.5.1 Tren per angkatan dan konteks ekonomi (World Bank)

![Gambar 3.7 Persentase putus studi dan lulus tepat waktu per tahun angkatan](gambar/eda_07_tren_per_angkatan.png)

*Gambar 3.7 Tren status akhir per angkatan dan tingkat pengangguran Portugal*

**Tabel 3.13 Status akhir per angkatan dan indikator makro World Bank**

| Angkatan | n | Putus studi | Belum lulus | Lulus tepat waktu | Pengangguran | Inflasi | Pertumbuhan PDB |
|---|---|---|---|---|---|---|---|
| 2008 | 571 | 35,4% | 20,8% | 43,8% | 7,55% | 2,59% | 0,32% |
| 2009 | 533 | 32,6% | 20,5% | 46,9% | 9,43% | −0,84% | −3,12% |
| 2010 | 525 | 34,7% | 17,1% | 48,2% | 10,77% | 1,40% | 1,74% |
| 2011 | 419 | 33,7% | 15,0% | 51,3% | 12,72% | 3,65% | −1,71% |
| 2012 | 397 | 35,0% | 17,4% | 47,6% | 15,51% | 2,77% | −4,05% |
| 2013 | 362 | 38,4% | 12,7% | 48,9% | 16,24% | 0,27% | −0,98% |
| 2014 | 390 | 30,3% | 16,4% | 53,3% | 13,88% | −0,28% | 0,74% |
| 2015 | 445 | 24,0% | 20,2% | 55,7% | 12,40% | 0,49% | 1,59% |
| 2016 | 414 | 28,3% | 16,2% | 55,6% | 11,06% | 0,61% | 2,00% |
| 2017 | 368 | 27,7% | 20,9% | 51,4% | 8,88% | 1,37% | 3,31% |

- **Trennya membaik.** Putus studi memuncak di angkatan 2013 (38,4%), lalu turun ke 24,0% (2015) dan 27,7% (2017). Lulus tepat waktu naik dari 43,8% (2008) menjadi 55,7% (2015).
- **Puncak putus studi 2013 bertepatan dengan puncak pengangguran** (16,2%) pada masa program Troika. Namun, korelasi di tingkat angkatan lemah dan tidak signifikan (n = 10 angkatan, α = 5%). Korelasi dengan persentase putus studi: pengangguran r = 0,26 (p = 0,46), inflasi r = 0,29 (p = 0,41), dan pertumbuhan PDB r = −0,57 (p = 0,09; ρ Spearman = −0,58, p = 0,08).

  Paling jauh, hasil ini hanya indikasi bahwa angkatan yang masuk saat ekonomi tumbuh lemah lebih rentan putus studi. Hasil ini tidak cukup untuk menyimpulkan sebab-akibat.

### 3.5.2 Rumpun bidang studi (ISCED-F 2013)

![Gambar 3.8 Komposisi status akhir per rumpun bidang studi](gambar/eda_08_status_per_rumpun.png)

*Gambar 3.8 Komposisi status akhir per rumpun bidang studi (ISCED-F 2013)*

**Tabel 3.14 Status akhir per rumpun**

| Rumpun ISCED-F 2013 | n | Putus studi | Belum lulus | Lulus tepat waktu | Jumlah putus studi |
|---|---|---|---|---|---|
| 07 Teknik, manufaktur dan konstruksi | 12 | 66,7% | 25,0% | 8,3% | 8 |
| 06 Teknologi informasi dan komunikasi | 170 | 54,1% | 37,6% | 8,2% | 92 |
| 01 Pendidikan | 192 | 44,3% | 26,0% | 29,7% | 85 |
| 04 Bisnis, administrasi dan hukum | 916 | 39,8% | 22,9% | 37,2% | 365 |
| 10 Jasa | 252 | 38,1% | 16,3% | 45,6% | 96 |
| 08 Pertanian, kehutanan, perikanan dan kedokteran hewan | 688 | 36,9% | 19,3% | 43,8% | 254 |
| 03 Ilmu sosial, jurnalistik dan informasi | 331 | 30,5% | 10,3% | 59,2% | 101 |
| 02 Seni dan humaniora | 441 | 30,2% | 17,9% | 51,9% | 133 |
| 09 Kesehatan dan kesejahteraan | 1.422 | 20,2% | 12,7% | 67,2% | 287 |

- **Kesehatan dan kesejahteraan** adalah rumpun terbaik (putus studi 20,2%). **Teknologi informasi dan komunikasi** adalah yang terburuk di antara rumpun dengan jumlah mahasiswa memadai (putus studi 54,1%, lulus tepat waktu 8,2%).
- **Bisnis, administrasi dan hukum menyumbang jumlah mahasiswa putus studi terbanyak** (±365 orang, 26% dari seluruh mahasiswa putus studi). Perbaikan di rumpun ini paling besar dampaknya terhadap K2 institusi.
- Rumpun menjadi level *drill-down* di atas prodi di dashboard.

## 3.6 Baseline KPI

![Gambar 3.9 Capaian KPI per angkatan](gambar/eda_09_kpi_per_angkatan.png)

*Gambar 3.9 Capaian KPI K1–K5 per angkatan terhadap target (penanda terisi = tercapai)*

**Tabel 3.15 Baseline KPI per program studi** (**tebal ✓** = tercapai, ⚠ = data kurikuler tidak lengkap sehingga tidak dinilai)

| Program studi | n | K1 (%) | K2 (%) | K3 | K4 (%) | K5 (%) |
|---|---|---|---|---|---|---|
| *Target* | | *≥ 50* | *≤ 15* | *≥ 13,0* | *≥ 75* | *≥ 90* |
| Keperawatan | 766 | **71,5** ✓ | 15,4 | **13,40** ✓ | **82,4** ✓ | **96,1** ✓ |
| Pekerjaan Sosial | 355 | **69,9** ✓ | 18,3 | 12,36 | **79,6** ✓ | **92,4** ✓ |
| Desain Komunikasi | 226 | **58,8** ✓ | 22,6 | 12,77 | **81,1** ✓ | **90,7** ✓ |
| Keperawatan Hewan | 337 | **51,0** ✓ | 26,7 | **13,19** ✓ | 71,9 | 87,2 |
| Jurnalistik dan Komunikasi | 331 | **59,2** ✓ | 30,5 | 12,91 | **78,9** ✓ | 86,1 |
| Pekerjaan Sosial (kelas malam) | 215 | **57,2** ✓ | 33,0 | 12,40 | 72,9 | 87,0 |
| Manajemen | 380 | 36,3 | 35,3 | 11,92 | 65,4 | 86,8 |
| Manajemen Periklanan dan Pemasaran | 268 | 46,6 | 35,4 | 12,77 | 70,6 | 86,2 |
| Pariwisata | 252 | 45,6 | 38,1 | 12,15 | 67,0 | 85,7 |
| Desain Animasi dan Multimedia | 215 | 44,7 | 38,1 | 12,75 ⚠ | 89,7 ⚠ | 86,5 |
| Kesehatan Gigi dan Mulut | 86 | 41,9 | 38,4 | 12,62 | 66,6 | **91,9** ✓ |
| Agronomi | 210 | 41,4 | 41,0 | 12,79 | 67,6 | 78,1 |
| Pendidikan Dasar | 192 | 29,7 | 44,3 | 12,44 | 72,7 | 88,0 |
| Manajemen (kelas malam) | 268 | 29,1 | 50,7 | 12,10 | 63,3 | 82,5 |
| Teknik Informatika | 170 | 8,2 | 54,1 | 12,72 | 44,4 | 83,5 |
| Ekuinkultur (Peternakan Kuda) | 141 | 29,8 | 55,3 | 12,85 | 57,8 | 80,9 |
| Teknologi Produksi Biofuel | 12 | 8,3 | 66,7 | 12,42 | 56,3 | 75,0 |
| **Institusi** | **4.424** | **49,9** | **32,1** | **12,72** | **73,1** | **88,1** |

**Tabel 3.16 Baseline KPI per angkatan**

| Angkatan | n | K1 (%) | K2 (%) | K3 | K4 (%) | K5 (%) |
|---|---|---|---|---|---|---|
| 2008 | 571 | 43,8 | 35,4 | 12,36 | 66,9 | **92,1** ✓ |
| 2009 | 533 | 46,9 | 32,6 | 12,51 | 71,6 | 85,9 |
| 2010 | 525 | 48,2 | 34,7 | 12,53 | 70,2 | 84,4 |
| 2011 | 419 | **51,3** ✓ | 33,7 | 12,69 | 71,2 | 87,6 |
| 2012 | 397 | 47,6 | 35,0 | 12,69 | 73,5 | 86,9 |
| 2013 | 362 | 48,9 | 38,4 | 12,78 | 70,2 | 89,5 |
| 2014 | 390 | **53,3** ✓ | 30,3 | 12,97 | **77,5** ✓ | **90,0** ✓ |
| 2015 | 445 | **55,7** ✓ | 24,0 | 12,85 | **78,2** ✓ | **92,1** ✓ |
| 2016 | 414 | **55,6** ✓ | 28,3 | **13,11** ✓ | **78,3** ✓ | **90,6** ✓ |
| 2017 | 368 | **51,4** ✓ | 27,7 | 12,93 | **76,4** ✓ | 80,7 |

- **Belum ada KPI yang tercapai di tingkat institusi.** K1, K4, dan K5 tinggal kurang dari 2 poin dari target.
- **K2 tidak tercapai di prodi dan angkatan mana pun.** Ini masalah utama yang menjadi fokus model prediksi.
- **Angkatan 2014–2016 memenuhi K1, K4, dan K5.** Angkatan 2017 turun tajam di K5 (80,7%).
- K6 tidak bisa dihitung dari data sumber saja karena membutuhkan model data mining. Hasilnya ada di Bagian 6 (53,4%, tidak tercapai).

## 3.7 Kesimpulan dan implikasi

### 3.7.1 Temuan utama

1. **Data utama bersih** (tanpa *missing value* dan duplikat). Masalah utamanya ada tiga:
   - kode numerik yang harus di-*decode*;
   - nilai 0 yang berarti "tidak ada nilai";
   - 180 baris data kurikuler yang tidak tercatat di satu prodi.
2. **Data pendukung terbukti bisa diintegrasikan.** World Bank menurunkan **tahun angkatan 2008–2017**, dan ISCED-F 2013 menambah hierarki **rumpun → prodi**.
3. **Faktor yang paling terkait dengan putus studi:**
   - sedikitnya unit yang lulus di semester 1–2;
   - tunggakan biaya dan status debitur;
   - tidak menerima beasiswa;
   - usia masuk yang lebih tua (termasuk jalur usia > 23 tahun dan kelas malam);
   - gender laki-laki.

   Hipotesis awal di plan pengerjaan terbukti.
4. **Semua KPI belum tercapai di tingkat institusi.** K2 adalah masalah terbesar, sementara angkatan terbaru menunjukkan perbaikan pada K1, K4, dan K5.

### 3.7.2 Implikasi untuk desain data warehouse (Bagian 4)

- **Grain** fakta = 1 mahasiswa (4.424 baris). Semua measure kurikuler bersifat *nullable*.
- `dim_waktu` berisi tahun angkatan, ketiga indikator makro, dan periode ekonomi.
- `dim_program_studi` berisi prodi, waktu kuliah, dan rumpun ISCED (hierarki *drill-down*).
- `dim_pendidikan` dan `dim_pekerjaan` adalah **dimensi *role-playing***. Setiap dimensi dipakai tiga dan dua kali oleh tabel fakta, dengan atribut jenjang atau kelompok yang ringkas.
- `dim_finansial` adalah *junk dimension* untuk tiga kolom biner finansial.
- Anggota **"Tidak diketahui"** disediakan di setiap dimensi berkode.
- Tabel referensi KPI (`target_kpi.csv`) ikut dimuat ke DW.

### 3.7.3 Aturan transformasi untuk ETL Pentaho (Bagian 5)

**Tabel 3.17 Aturan transformasi ETL**

| No | Aturan | Langkah Pentaho |
|---|---|---|
| 1 | Baca CSV dengan pemisah `;` dan encoding UTF-8 (BOM dibuang), lalu *trim* nama kolom | CSV file input |
| 2 | Ganti nama kolom ke `snake_case` Bahasa Indonesia, termasuk typo `Nacionality` → `kewarganegaraan` | Select values |
| 3 | Tambahkan ID mahasiswa (nomor baris) sebagai *natural key* | Add sequence |
| 4 | Decode semua kode memakai `data/lookup/*.csv`; kode yang tidak dikenal masuk ke anggota "Tidak diketahui" | Stream lookup (label dimensi) dan Database lookup (surrogate key di fakta) |
| 5 | Turunkan **tahun angkatan** dari kombinasi pengangguran + inflasi + PDB (`data/pendukung/pemetaan_makro_tahun.csv`). Bulatkan ketiga kunci ke 2 desimal dulu agar pencocokan tidak gagal karena presisi angka | Calculator (round) → Database lookup ke `dim_waktu` (3 kunci) |
| 6 | Turunkan **rumpun ISCED** dari kode prodi (`data/pendukung/pemetaan_prodi_isced.csv`) | Stream lookup |
| 7 | Nilai semester 0 dengan unit lulus 0 → `NULL` | Null if |
| 8 | Jika seluruh 12 kolom kurikuler bernilai 0 → measure kurikuler `NULL` dan `kurikuler_tercatat = false` | Filter rows → Set field value to a constant (NULL) + Add constants |
| 9 | Turunkan kelompok usia, jenjang pendidikan, kelompok pekerjaan orang tua, dan kategori jalur masuk | Number range + Value mapper (usia); kolom codebook (lainnya) |
| 10 | Simpan waktu kuliah dan status internasional sebagai atribut dimensi, bukan di tabel fakta | Desain dimensi |
| 11 | Buat `flag_dropout` dan `flag_lulus_tepat_waktu` dari status akhir (`data/lookup/status_akademik.csv`) | Stream lookup |
| 12 | Muat target KPI dari `data/lookup/target_kpi.csv` | CSV file input → Table output |
| 13 | Validasi: baris fakta = 4.424, tidak ada FK kosong, total unit dan rata-rata nilai sama dengan hasil EDA | SQL (`sql/04_validasi_etl.sql`) + transformasi `t05_validasi` |

### 3.7.4 Implikasi untuk data mining (Bagian 6)

- Latih model pada *Dropout* vs *Graduate* (rasio 39 : 61) dengan *stratified split* 80:20. Bandingkan `class_weight` dengan penyesuaian ambang klasifikasi.
- Keluarkan 180 baris tanpa data kurikuler dari pelatihan, atau beri fitur penanda, karena nilai 0-nya bukan nilai sebenarnya.
- **Fitur *early warning* yang paling menjanjikan:**
  - unit lulus dan rasio unit lulus semester 1;
  - status biaya kuliah, debitur, dan beasiswa;
  - usia, gender, dan jalur masuk.
- Indikator makro lemah di tingkat individu, sehingga cukup dipakai sebagai fitur tambahan atau tidak dipakai.

### 3.7.5 Keterbatasan data

- **Tahun angkatan adalah hasil derivasi.** Nilainya bergantung pada asumsi bahwa kolom makro mewakili tahun masuk. Hubungan makro dengan putus studi juga hanya diuji pada 10 angkatan, sehingga kekuatan ujinya rendah.
- **Data berasal dari satu institusi di Portugal.** Skala nilai (0–20), unit kurikuler, dan jalur masuknya berbeda dari sistem SKS dan jalur masuk di Indonesia. Target internal K3–K5 hanya berlaku untuk institusi ini.
- **Status *Enrolled* bukan status akhir.** Mahasiswa tersebut belum lulus di akhir masa studi normal, tetapi masih mungkin lulus atau putus studi kemudian.
- **Kinerja akademik hanya tersedia untuk semester 1 dan 2**, dan tidak tercatat untuk 180 mahasiswa Desain Animasi dan Multimedia.
- **Tidak ada ID mahasiswa maupun data per semester berikutnya.** Analisis bersifat potret per mahasiswa, bukan riwayat lengkap.

---

## Referensi

- Realinho, V., Vieira Martins, M., Machado, J., & Baptista, L. (2021). *Predict Students' Dropout and Academic Success* [Dataset]. UCI Machine Learning Repository. https://doi.org/10.24432/C5MC89
- Martins, M. V., Tolledo, D., Machado, J., Baptista, L. M. T., & Realinho, V. (2021). Early prediction of student's performance in higher education: a case study. *Trends and Applications in Information Systems and Technologies*, Advances in Intelligent Systems and Computing. Springer. https://doi.org/10.1007/978-3-030-72657-7_16
- World Bank. World Development Indicators: SL.UEM.TOTL.NE.ZS, FP.CPI.TOTL.ZG, NY.GDP.MKTP.KD.ZG (Portugal). https://data.worldbank.org/country/portugal
- UNESCO Institute for Statistics (2014). *ISCED Fields of Education and Training 2013 (ISCED-F 2013)*. Montreal: UIS.
