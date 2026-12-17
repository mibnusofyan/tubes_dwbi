# Bagian 4 — Star Schema dan Implementasi DDL

> Draf v1 · 11 Desember 2026
> DDL: `sql/01_ddl_star_schema.sql` · View: `sql/02_view_analitik.sql` · Uji: `sql/03_uji_ddl.sql` · Diagram: `laporan/gambar/bab4_star_schema.png` (dibuat oleh `scripts/04_gambar_star_schema.py`) · Bukti eksekusi: `sql/log/`

---

## 4.1 Proses bisnis, grain, dan jenis tabel fakta

Rancangan mengikuti empat langkah desain dimensional Kimball: pilih proses bisnis, tetapkan grain, pilih dimensi, lalu tetapkan fakta.

**Tabel 4.1 Keputusan dasar rancangan**

| Langkah | Keputusan | Alasan |
|---|---|---|
| Proses bisnis | Perjalanan studi mahasiswa, dari pendaftaran sampai akhir masa studi normal | Semua KPI K1–K6 (Bagian 2) mengukur hasil proses ini |
| Grain | **1 baris fakta = 1 mahasiswa pada satu pendaftaran** (4.424 baris) | Data utama berisi satu baris per mahasiswa tanpa riwayat per semester, jadi ini grain paling rinci yang tersedia. Semua KPI berupa rasio atas jumlah mahasiswa atau jumlah unit kurikuler, sehingga bisa dihitung dari grain ini |
| Dimensi | 9 dimensi: waktu, program studi, mahasiswa, jalur masuk, pendidikan (3 peran), pekerjaan (2 peran), finansial, status akademik, kategori risiko | Menjawab "KPI perlu dipecah per apa" di dashboard: angkatan, prodi dan rumpun, profil mahasiswa, latar belakang keluarga, kondisi finansial, dan tingkat risiko |
| Fakta | 19 kolom measure dan penanda: jumlah mahasiswa, *flag* status, nilai saat masuk, unit dan nilai kurikuler semester 1–2, skor risiko | Pembilang dan penyebut setiap KPI disimpan apa adanya. Rasio KPI baru dihitung saat *query*, sehingga hasilnya benar di tingkat agregasi apa pun |

**Jenis tabel fakta.** Tabel fakta paling dekat dengan jenis *accumulating snapshot*. Satu baris merangkum seluruh tahapan studi seorang mahasiswa: data saat mendaftar, kinerja semester 1 dan 2, lalu status di akhir masa studi normal. Baris yang sama diperbarui sekali lagi saat skor risiko dari model data mining ditulis balik (Bagian 6). Bedanya, dataset tidak mencatat tanggal tiap tahap, jadi tahun angkatan menjadi satu-satunya kunci waktu.

**Grain dijaga oleh database.** Primary key tabel fakta adalah `sk_mahasiswa`, sehingga satu mahasiswa tidak mungkin punya dua baris fakta (diuji di §4.8).

Jika kelak tersedia fakta yang lebih rinci, misalnya nilai per semester atau per mata kuliah, `dim_waktu`, `dim_program_studi`, dan `dim_mahasiswa` dapat dipakai bersama (*conformed dimension*) tanpa mengubah rancangan ini.

## 4.2 Diagram star schema

![Gambar 4.1 Star schema data warehouse keberhasilan studi mahasiswa](gambar/bab4_star_schema.png)

*Gambar 4.1 Star schema data warehouse keberhasilan studi mahasiswa (schema `dw` di PostgreSQL). Tabel fakta di tengah terhubung ke 9 dimensi melalui 12 foreign key.*

- Diagram **tidak digambar manual**. Skrip `scripts/04_gambar_star_schema.py` membaca katalog PostgreSQL (kolom, tipe data, PK, UK, FK) dari database yang sudah dibuat. Karena itu diagram selalu sama dengan DDL dan bisa dibuat ulang setiap kali DDL berubah.
- Skrip yang sama menulis `sql/star_schema.dbml`. Isinya bisa ditempel ke dbdiagram.io untuk melihat versi interaktif diagram.
- `dim_pendidikan` menerima tiga garis relasi dan `dim_pekerjaan` dua garis, karena keduanya dimensi *role-playing* (§4.4).
- Relasi fakta ke `dim_mahasiswa` bersifat satu-satu, karena `sk_mahasiswa` sekaligus primary key fakta. Relasi lainnya banyak-ke-satu.
- `ref_target_kpi` adalah tabel referensi tanpa foreign key. Tabel ini digabung dengan hasil perhitungan KPI melalui `kode_kpi` di view `dw.v_kpi` (§4.7).

## 4.3 Tabel fakta `fact_studi_mahasiswa`

**Tabel 4.2 Kolom tabel fakta**

| Kelompok | Kolom | Tipe | Sifat agregasi | Dipakai untuk |
|---|---|---|---|---|
| Kunci dimensi (12) | `sk_mahasiswa` (PK sekaligus FK), `sk_waktu`, `sk_prodi`, `sk_jalur_masuk`, `sk_pend_sebelumnya`, `sk_pend_ibu`, `sk_pend_ayah`, `sk_pekerjaan_ibu`, `sk_pekerjaan_ayah`, `sk_finansial`, `sk_status`, `sk_kategori_risiko` | INTEGER/SMALLINT, NOT NULL | – | Relasi ke dimensi |
| Status | `jumlah_mahasiswa` (selalu 1) | SMALLINT | Aditif | Penyebut K1, K2, K5, K6 |
| | `flag_lulus_tepat_waktu` (0/1) | SMALLINT | Aditif | Pembilang K1 |
| | `flag_dropout` (0/1) | SMALLINT | Aditif | Pembilang K2 |
| Saat masuk | `nilai_pend_sebelumnya`, `nilai_masuk` (skala 0–200) | NUMERIC(4,1) | Non-aditif (dirata-rata) | Profil mahasiswa saat masuk, fitur model |
| Kurikuler | `kurikuler_tercatat` | BOOLEAN | Penanda | Cakupan data K3–K4 |
| | `unit_diambil_s1`, `unit_diambil_s2` | SMALLINT | Aditif | Penyebut K4 |
| | `unit_lulus_s1`, `unit_lulus_s2` | SMALLINT | Aditif | Pembilang K4 |
| | `unit_diakui_*`, `unit_dievaluasi_*`, `unit_tanpa_evaluasi_*` (semester 1 dan 2) | SMALLINT | Aditif | Analisis kinerja, fitur model |
| | `nilai_rata_s1`, `nilai_rata_s2` (skala 0–20) | NUMERIC(6,4) | Non-aditif (dirata-rata dari nilai yang terisi) | K3 |
| Data mining | `skor_risiko` (0–1) | NUMERIC(5,4) | Non-aditif | Dasar kategori risiko dan K6 |

Keputusan penting pada tabel fakta:

- **Flag status disimpan sebagai angka 0/1, bukan BOOLEAN**, agar bisa langsung dijumlahkan dengan `SUM` di SQL maupun di Power BI.
- **Rasio KPI tidak disimpan di fakta.** Fakta hanya menyimpan pembilang dan penyebut, lalu rasio dihitung saat *query*. Dengan cara ini hasilnya benar di tingkat mana pun (institusi, angkatan, prodi, atau kombinasi *slicer*). Sebaliknya, merata-ratakan rasio per prodi akan memberi angka institusi yang salah.
- **Nilai yang tidak bermakna disimpan sebagai NULL, bukan 0** (aturan ETL 7–8 di Bagian 3):
  - nilai semester NULL jika tidak ada unit yang lulus;
  - seluruh measure kurikuler NULL untuk 180 mahasiswa tanpa data kurikuler, dengan `kurikuler_tercatat = false`.

  Fungsi agregat SQL (`AVG`, `COUNT`) dan DAX otomatis melewati NULL, sehingga K3 tidak tertarik turun oleh nilai 0 yang sebenarnya berarti "tidak ada nilai".
- **Presisi tipe data mengikuti data.** Nilai masuk memakai 1 desimal. Nilai semester dibulatkan ke 4 desimal dari paling banyak 15 desimal di file sumber; K3 tetap 12,72. Skor risiko memakai 4 desimal.
- **Kolom hasil data mining sudah disiapkan sejak awal.** Sebelum model dijalankan, `skor_risiko` bernilai NULL dan `sk_kategori_risiko` bernilai 0 = "Belum dinilai" (nilai *default*). Dengan begitu fakta bisa dimuat tanpa menunggu data mining.

## 4.4 Tabel dimensi

**Tabel 4.3 Ringkasan tabel dimensi** (jumlah baris dari uji muat penuh §4.8.2, termasuk anggota "Tidak diketahui")

| Dimensi | 1 baris = | Baris | Atribut utama | Hierarki dan jenis khusus | Sumber |
|---|---|---|---|---|---|
| `dim_waktu` | 1 tahun angkatan | 11 | tahun angkatan, tahun akademik, periode ekonomi, pengangguran, inflasi, pertumbuhan PDB (World Bank), nilai makro versi dataset, jarak pemetaan | periode ekonomi → tahun · **smart key** | Data pendukung World Bank + pemetaan makro → tahun |
| `dim_program_studi` | 1 program studi | 18 | kode, nama prodi (Indonesia dan Inggris), waktu kuliah, kode dan nama rumpun ISCED (Indonesia dan Inggris) | rumpun ISCED → prodi | Data utama + data pendukung ISCED-F 2013 |
| `dim_mahasiswa` | 1 mahasiswa | 4.424 | jenis kelamin, usia masuk, kelompok usia, status pernikahan, kewarganegaraan, kawasan asal, internasional, perantau, kebutuhan khusus, urutan pilihan | kawasan → negara; kelompok usia → usia | Data utama + codebook |
| `dim_jalur_masuk` | 1 jalur pendaftaran | 19 | kode, nama jalur (Indonesia dan Inggris), kategori jalur (7 kategori) | kategori → jalur | Codebook |
| `dim_pendidikan` | 1 kualifikasi pendidikan | 36 | kode, nama kualifikasi (Inggris, sesuai codebook), jenjang (5 jenjang), urutan jenjang | jenjang → kualifikasi · **role-playing ×3** | Codebook |
| `dim_pekerjaan` | 1 pekerjaan | 50 | kode, nama pekerjaan (Inggris, sesuai codebook), kode dan nama kelompok pekerjaan (13 kelompok) | kelompok → pekerjaan · **role-playing ×2** | Codebook |
| `dim_finansial` | 1 kombinasi kondisi finansial | 9 | kode dan status debitur, biaya kuliah, beasiswa | **junk dimension** | Data utama |
| `dim_status_akademik` | 1 status akhir | 4 | kode (Dropout/Enrolled/Graduate), nama dalam Bahasa Indonesia, keterangan, urutan tampil | – | Data utama (kolom `Target`) |
| `dim_kategori_risiko` | 1 kategori risiko | 4 | kategori (Belum dinilai, Rendah, Sedang, Tinggi), urutan, batas skor minimum, penanda "dihitung berisiko", keterangan | – | Hasil data mining (Bagian 6) |

Beberapa dimensi memerlukan perlakuan khusus.

**`dim_waktu`: smart key dan data pendukung World Bank.** Data utama tidak punya kolom tahun. Tahun angkatan diturunkan dari kombinasi tiga kolom makro (pengangguran, inflasi, PDB) yang dicocokkan dengan data World Bank (Bagian 3 §3.3.1). Karena itu dimensi ini menyimpan dua versi angka makro:

- **versi dataset** (`pengangguran_dataset`, `inflasi_dataset`, `pdb_dataset`) sebagai kunci pencocokan ETL, dijaga unik oleh `uq_dim_waktu_kunci_makro`;
- **versi World Bank** (`pengangguran_pct`, `inflasi_pct`, `pertumbuhan_pdb_pct`) untuk analisis di dashboard;
- **`jarak_pemetaan`** (0,03–0,25) mencatat selisih kedua versi sebagai jejak audit pemetaan tahun.

Kuncinya adalah *smart key* berupa tahun (2008, …, 2017). Praktik ini umum di dimensi waktu karena mudah dibaca dan tidak berubah. Constraint `ck_dim_waktu_smart_key` memastikan kunci selalu sama dengan tahun angkatan.

**`dim_program_studi`: hierarki ISCED.** Data pendukung ISCED-F 2013 memberi hierarki rumpun → prodi untuk *drill-down* di dashboard. Atribut `waktu_kuliah` (siang/malam) disimpan di dimensi ini, bukan di fakta. Alasannya, waktu kuliah setiap mahasiswa 100% sama dengan waktu kuliah prodinya (aturan ETL 10).

**`dim_pendidikan` dan `dim_pekerjaan`: role-playing.** Kualifikasi sebelum masuk, pendidikan ibu, dan pendidikan ayah memakai daftar kode yang sama. Hal yang sama berlaku untuk pekerjaan ibu dan pekerjaan ayah. Karena itu cukup dibuat dua tabel fisik, bukan lima tabel yang isinya sama. Tabel fakta merujuk keduanya beberapa kali lewat kunci yang berbeda: `sk_pend_sebelumnya`, `sk_pend_ibu`, `sk_pend_ayah`, `sk_pekerjaan_ibu`, dan `sk_pekerjaan_ayah`. Power BI hanya mengizinkan satu relasi aktif antara dua tabel, jadi setiap peran disediakan sebagai view tersendiri dengan nama kolom yang jelas, misalnya `dw.v_dim_pend_ibu` (§4.7).

**`dim_finansial`: junk dimension.** Tiga atribut biner (debitur, biaya kuliah lunas, penerima beasiswa) digabung menjadi satu dimensi berisi 2 × 2 × 2 = 8 kombinasi. Dua alternatifnya kurang baik:

- tiga *flag* di fakta membuat fakta menyimpan atribut deskriptif, padahal fakta seharusnya berisi kunci dan measure;
- tiga dimensi kecil terpisah menambah tiga foreign key dan tiga join hanya untuk tabel berisi dua atau tiga baris.

K5 dihitung dari atribut `kode_biaya_lunas` di dimensi ini.

**`dim_kategori_risiko`: hasil data mining.** Kategori risiko disimpan sebagai dimensi, bukan teks di fakta, karena tiga alasan:

- kategori perlu urutan tampil (Rendah < Sedang < Tinggi) di dashboard;
- batas skor (`skor_min`) dan penentuan kategori mana yang dihitung berisiko pada K6 (`dihitung_berisiko`) cukup diubah di satu tempat jika ambang model berubah, tanpa mengubah view atau DAX;
- fakta bisa dimuat sebelum model tersedia (kunci 0 = "Belum dinilai").

Keempat baris dimensi ini diisi oleh prosedur di DDL. Kolom `skor_min` diisi saat hasil model ditulis balik (Bagian 6).

**`dim_mahasiswa`.** Berisi profil yang melekat pada mahasiswa. Atribut `urutan_pilihan` (pilihan ke berapa prodi ini saat mendaftar, 0–9) juga disimpan di sini (lihat §4.9).

**Tabel referensi `ref_target_kpi`.** Tabel ini bukan dimensi. Isinya perspektif BSC, sasaran strategis, nama, satuan, arah, target, dan dasar penetapan target K1–K6 dari `data/lookup/target_kpi.csv`. Dashboard dan `dw.v_kpi` memakainya untuk menentukan status Tercapai atau Tidak tercapai, sehingga perubahan target cukup dilakukan di satu tabel.

## 4.5 Kunci, anggota "Tidak diketahui", dan perubahan dimensi

**Surrogate key.** Setiap dimensi memakai *surrogate key* `sk_*` yang terpisah dari *natural key* sumber (kode di data utama). Natural key tetap disimpan dengan constraint UNIQUE dan dipakai sebagai kunci pencarian (*lookup*) oleh ETL.

**Tabel 4.4 Pembentukan kunci dimensi**

| Dimensi | Surrogate key | Natural key | Cara pembentukan |
|---|---|---|---|
| `dim_program_studi`, `dim_jalur_masuk`, `dim_pendidikan`, `dim_pekerjaan`, `dim_finansial`, `dim_status_akademik`, `dim_mahasiswa` | `sk_*` (SMALLINT; INTEGER untuk mahasiswa) | Kode sumber (`kode_prodi`, `kode_jalur`, dan seterusnya), `id_mahasiswa`, atau kombinasi tiga kode di `dim_finansial` | `GENERATED BY DEFAULT AS IDENTITY`: nomor urut otomatis, tetapi kunci 0 tetap bisa diisi manual |
| `dim_waktu` | `sk_waktu` = tahun angkatan | `tahun_angkatan` dan kombinasi tiga nilai makro dataset | *Smart key*, diisi oleh ETL |
| `dim_kategori_risiko` | 0–3, tetap | `kategori_risiko` | Diisi prosedur DDL karena isinya tetap |

**Anggota "Tidak diketahui".** Tujuh dimensi berkode (semua dimensi kecuali `dim_mahasiswa` dan `dim_kategori_risiko`) punya satu baris berkunci 0 berlabel "Tidak diketahui". Natural key baris ini dipilih agar tidak mungkin sama dengan kode asli:

- −1 untuk dimensi berkode angka (−1, −1, −1 di `dim_finansial`);
- teks "Tidak diketahui" di `dim_status_akademik`;
- tahun kosong (NULL) di `dim_waktu`.

Jika ETL menemukan kode yang tidak ada di tabel lookup, baris fakta diarahkan ke kunci 0, tidak dibuang dan tidak diisi NULL. Dengan cara ini:

- semua kolom FK di fakta bisa NOT NULL, dan total mahasiswa di dashboard selalu 4.424;
- kode yang tidak dikenal tetap terlihat di dashboard sebagai kategori "Tidak diketahui".

Baris kunci 0 diisi prosedur `dw.pr_isi_baris_bawaan()`, yang aman dipanggil berulang (`ON CONFLICT DO NOTHING`). Pada uji muat penuh tidak ada satu pun baris fakta yang jatuh ke kunci 0.

Dua dimensi diperlakukan berbeda. `dim_mahasiswa` tidak memerlukan anggota ini karena setiap baris fakta selalu membawa baris mahasiswanya sendiri. Di `dim_kategori_risiko`, kunci 0 berarti "Belum dinilai".

**Perubahan atribut dimensi (SCD).** Semua dimensi memakai **SCD tipe 1**: nilai lama ditimpa jika berubah. Alasannya:

- data utama adalah potret satu kali tanpa riwayat perubahan atribut;
- atribut dimensi berkode berupa label dan pengelompokan yang tidak berubah;
- KPI tidak membutuhkan versi historis atribut.

Jika kelak data dimuat berkala dari sistem akademik, `dim_mahasiswa` (misalnya status pernikahan) menjadi kandidat pertama untuk SCD tipe 2.

## 4.6 Pemetaan measure ke KPI

Rumus final mengikuti Tabel 2.9 (Bagian 2) dengan nama kolom akhir. Rumus ini diimplementasikan di view `dw.v_kpi` dan nantinya diterjemahkan ke DAX di Power BI.

**Tabel 4.5 Rumus KPI di data warehouse** (`f` = fakta, `fi` = `dim_finansial`, `s` = `dim_status_akademik`, `kr` = `dim_kategori_risiko`)

| KPI | Rumus SQL | Tabel | Mahasiswa yang dihitung |
|---|---|---|---|
| K1 Tingkat kelulusan tepat waktu (%) | `100 × SUM(f.flag_lulus_tepat_waktu) / SUM(f.jumlah_mahasiswa)` | Fakta | Semua |
| K2 Angka putus studi (%) | `100 × SUM(f.flag_dropout) / SUM(f.jumlah_mahasiswa)` | Fakta | Semua |
| K3 Rata-rata nilai semester (skala 0–20) | `(SUM(f.nilai_rata_s1) + SUM(f.nilai_rata_s2)) / (COUNT(f.nilai_rata_s1) + COUNT(f.nilai_rata_s2))` | Fakta | Nilai semester yang terisi (ada unit lulus); cakupan dihitung dari mahasiswa yang data kurikulernya tercatat |
| K4 Rasio kelulusan unit kurikuler (%) | `100 × (SUM(f.unit_lulus_s1) + SUM(f.unit_lulus_s2)) / (SUM(f.unit_diambil_s1) + SUM(f.unit_diambil_s2))` | Fakta | Yang data kurikulernya tercatat |
| K5 Mahasiswa tanpa tunggakan biaya kuliah (%) | `100 × SUM(f.jumlah_mahasiswa) FILTER (WHERE fi.kode_biaya_lunas = 1) / SUM(f.jumlah_mahasiswa)` | Fakta + `dim_finansial` | Semua |
| K6 Mahasiswa aktif yang diprediksi berisiko putus studi (%) | `100 × SUM(f.jumlah_mahasiswa) FILTER (WHERE s.kode_status = 'Enrolled' AND kr.dihitung_berisiko)` ÷ `SUM(f.jumlah_mahasiswa) FILTER (WHERE s.kode_status = 'Enrolled' AND f.skor_risiko IS NOT NULL)` | Fakta + `dim_status_akademik` + `dim_kategori_risiko` | Mahasiswa *Enrolled* yang sudah dinilai model |

- **Status KPI** adalah "Tercapai" jika nilai aktual memenuhi target di `ref_target_kpi` sesuai arahnya (≥ atau ≤). Perbandingan memakai nilai sebelum dibulatkan.
- **Aturan cakupan data.** Jika sebuah KPI hanya bisa dihitung dari kurang dari 50% mahasiswa dalam kelompoknya, statusnya "Data tidak lengkap", bukan Tercapai atau Tidak tercapai. Aturan ini sejalan dengan Bagian 2 §2.6 dan tanda ⚠ di Tabel 3.15. Saat ini aturan tersebut hanya mengenai K3–K4 prodi Desain Animasi dan Multimedia, yang cakupannya 16,3%. Cakupan di tingkat institusi 95,9%, dan per angkatan paling rendah 94,4%.
- **Definisi "berisiko" pada K6** ditentukan oleh kategori dengan `dihitung_berisiko = TRUE`, yaitu saat ini hanya kategori Tinggi. Ambang skornya ditetapkan di Bagian 6.

## 4.7 Implementasi DDL di PostgreSQL

**Lingkungan.** PostgreSQL 18.1 (Windows, 64-bit) di `localhost:5432` dengan database `dw_pendidikan` (encoding UTF8). Objek dipisah ke dua schema:

- `staging` berisi tabel pendaratan `stg_mahasiswa`: salinan data utama per baris sumber dengan nama kolom yang sudah dirapikan. Tipe datanya sengaja longgar agar nilai asli tersimpan apa adanya.
- `dw` berisi star schema (9 dimensi, 1 fakta, 1 tabel referensi), 7 view, dan 1 prosedur.

**Tabel 4.6 Skrip dan urutan eksekusi**

| Urutan | File | Isi | Sifat |
|---|---|---|---|
| 1 | `sql/00_buat_database.sql` | Membuat database `dw_pendidikan` (UTF8) jika belum ada | Aman dijalankan ulang |
| 2 | `sql/01_ddl_star_schema.sql` | Schema `staging` dan `dw`, 12 tabel, seluruh constraint, 11 index FK, prosedur baris bawaan, komentar setiap tabel dan kolom | Membuat ulang dari nol (isi lama terhapus) |
| 3 | `sql/02_view_analitik.sql` | 5 view role-playing, `v_studi_mahasiswa`, `v_kpi` | Aman dijalankan ulang |
| 4 | `sql/03_uji_ddl.sql` | 29 kasus uji constraint; semua perubahan dibatalkan dengan ROLLBACK | Tidak mengubah data |
| – | `scripts/04_gambar_star_schema.py` | Gambar 4.1 dan `sql/star_schema.dbml` dari katalog database | Hanya membaca |

Perintah dari folder proyek di PowerShell, dengan folder `bin` PostgreSQL sudah ada di PATH:

```powershell
$env:PGCLIENTENCODING = "UTF8"
psql -h localhost -U postgres -d postgres -f sql/00_buat_database.sql
psql -h localhost -U postgres -d dw_pendidikan -v ON_ERROR_STOP=1 -f sql/01_ddl_star_schema.sql
psql -h localhost -U postgres -d dw_pendidikan -v ON_ERROR_STOP=1 -f sql/02_view_analitik.sql
psql -h localhost -U postgres -d dw_pendidikan -f sql/03_uji_ddl.sql
python scripts/04_gambar_star_schema.py
```

Di pgAdmin, file 01–03 cukup dibuka di Query Tool database `dw_pendidikan` lalu dijalankan (*Execute*). Untuk file 00, jalankan perintah `CREATE DATABASE` di dalamnya tanpa baris `\gexec`, karena `\gexec` hanya dikenal oleh psql.

**Tabel 4.7 Ringkasan constraint di schema `dw`** (dihitung dari katalog `pg_constraint`; rincian di `sql/log/struktur_dw.txt`)

| Jenis | Jumlah | Fungsi | Contoh |
|---|---|---|---|
| PRIMARY KEY | 11 | Identitas baris; di tabel fakta sekaligus penjaga grain | `pk_fact_studi_mahasiswa (sk_mahasiswa)` |
| FOREIGN KEY | 12 | Integritas relasi fakta → dimensi | `fk_fakta_pend_ibu` → `dim_pendidikan` |
| UNIQUE | 10 | Natural key tidak boleh ganda; menjadi kunci lookup ETL | `uq_dim_finansial_kombinasi`, `uq_dim_waktu_kunci_makro` |
| CHECK | 20 | Aturan bisnis dan aturan ETL ditegakkan di database | `ck_fakta_flag_status`, `ck_fakta_kurikuler_konsisten` |
| NOT NULL | 81 | Kolom wajib: semua kunci fakta, semua label dimensi | – |
| Index FK | 11 | Mempercepat join fakta–dimensi (`sk_mahasiswa` sudah ter-index lewat PK) | `ix_fakta_sk_prodi` |

Constraint CHECK terpenting ada di tabel fakta:

- `ck_fakta_flag_status`: *flag* hanya 0 atau 1, dan seorang mahasiswa tidak bisa sekaligus putus studi dan lulus tepat waktu.
- `ck_fakta_unit_s1_valid` dan `ck_fakta_unit_s2_valid`: hitungan unit tidak negatif, dan unit lulus tidak melebihi unit yang diambil.
- `ck_fakta_nilai_s1_rentang` dan `ck_fakta_nilai_s2_rentang`: nilai semester lebih dari 0 dan paling tinggi 20. Nilai 0 harus disimpan sebagai NULL.
- `ck_fakta_nilai_s1_null_tanpa_lulus` dan `ck_fakta_nilai_s2_null_tanpa_lulus`: nilai semester terisi **jika dan hanya jika** ada unit yang lulus (aturan ETL 7).
- `ck_fakta_kurikuler_konsisten`: jika `kurikuler_tercatat = false`, ke-12 measure kurikuler harus NULL; jika `true`, ke-10 hitungan unit wajib terisi (aturan ETL 8).
- `ck_fakta_skor_risiko_rentang`: skor risiko 0–1.

Dengan constraint ini, aturan ETL tidak hanya tertulis di laporan tetapi juga ditegakkan oleh database. Job ETL yang lupa menerapkan aturan 7 atau 8 akan gagal saat memuat data. Sebaliknya, hubungan yang tidak selalu benar di data tidak dijadikan constraint. Contohnya, unit tanpa evaluasi melebihi unit yang diambil pada 3 baris semester 2, sehingga hubungan itu tidak dibatasi.

Cuplikan DDL tabel fakta (lengkap di `sql/01_ddl_star_schema.sql`):

```sql
CREATE TABLE dw.fact_studi_mahasiswa (
    -- kunci dimensi
    sk_mahasiswa            INTEGER       NOT NULL,
    sk_waktu                SMALLINT      NOT NULL,
    sk_prodi                SMALLINT      NOT NULL,
    -- ... 8 kunci dimensi lainnya ...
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
    -- ... enam kolom yang sama untuk semester 2 ...
    skor_risiko             NUMERIC(5,4),

    CONSTRAINT pk_fact_studi_mahasiswa PRIMARY KEY (sk_mahasiswa),
    CONSTRAINT fk_fakta_mahasiswa FOREIGN KEY (sk_mahasiswa) REFERENCES dw.dim_mahasiswa (sk_mahasiswa),
    CONSTRAINT fk_fakta_pend_ibu  FOREIGN KEY (sk_pend_ibu)  REFERENCES dw.dim_pendidikan (sk_pendidikan),
    -- ... 10 foreign key lainnya ...
    CONSTRAINT ck_fakta_jumlah_mahasiswa CHECK (jumlah_mahasiswa = 1),
    CONSTRAINT ck_fakta_flag_status CHECK (
        flag_dropout IN (0, 1) AND flag_lulus_tepat_waktu IN (0, 1)
        AND flag_dropout + flag_lulus_tepat_waktu <= 1),
    -- Aturan ETL 7: nilai semester NULL jika (dan hanya jika) tidak ada unit yang lulus.
    CONSTRAINT ck_fakta_nilai_s1_null_tanpa_lulus CHECK (
        (nilai_rata_s1 IS NOT NULL) = (COALESCE(unit_lulus_s1, 0) > 0))
    -- ... CHECK lainnya ...
);
```

Cuplikan DDL *junk dimension* `dim_finansial`:

```sql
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
```

**Tabel 4.8 View analitik** (`sql/02_view_analitik.sql`)

| View | Isi | Dipakai oleh |
|---|---|---|
| `v_dim_pend_sebelumnya`, `v_dim_pend_ibu`, `v_dim_pend_ayah` | Tiga peran `dim_pendidikan`, dengan nama kolom sesuai peran | Model Power BI (satu relasi aktif per peran) |
| `v_dim_pekerjaan_ibu`, `v_dim_pekerjaan_ayah` | Dua peran `dim_pekerjaan` | Model Power BI |
| `v_studi_mahasiswa` | 1 baris per mahasiswa: semua measure ditambah atribut semua dimensi (61 kolom) | Data mining (Bagian 6) dan cadangan Looker Studio |
| `v_kpi` | Nilai aktual, target, cakupan data, dan status K1–K6 untuk tingkat Institusi, Angkatan, Program studi, dan Rumpun ISCED | Validasi ETL dan pembanding angka dashboard |

Semua tabel beserta kolomnya (144 kolom), view, dan prosedur diberi komentar (`COMMENT ON`) dalam Bahasa Indonesia, sehingga kamus data bisa dibaca langsung di pgAdmin. Untuk koneksi dashboard, sebaiknya dipakai *role* database khusus yang hanya punya hak baca (`SELECT`) pada schema `dw`. Role ini dibahas di Bagian 7.

## 4.8 Pengujian

### 4.8.1 Uji constraint

Skrip `sql/03_uji_ddl.sql` menjalankan 29 kasus uji. Setiap kasus menjalankan satu perintah SQL (umumnya INSERT, UPDATE, atau DELETE), lalu membandingkan kode SQLSTATE yang muncul dengan kode yang diharapkan. Nama constraint yang menolak perintah ikut dicatat, sehingga bisa dipastikan penolakan datang dari constraint yang dimaksud. Arti kode SQLSTATE:

- 00000: perintah diterima;
- 23505: melanggar UNIQUE atau PRIMARY KEY;
- 23503: melanggar FOREIGN KEY;
- 23502: melanggar NOT NULL;
- 23514: melanggar CHECK.

Semua uji berjalan dalam satu transaksi yang diakhiri ROLLBACK, sehingga database tidak berubah.

**Tabel 4.9 Hasil uji constraint** (log lengkap: `sql/log/hasil_uji_ddl.txt`)

| Kelompok uji | Jumlah | Yang diuji | Hasil |
|---|---|---|---|
| Baris bawaan | 2 | Anggota "Tidak diketahui" ada di 7 dimensi berkode, 4 kategori risiko tersedia, dan nilai *default* fakta berlaku | Lulus |
| Grain | 1 | Mahasiswa yang sama tidak bisa punya dua baris fakta (`pk_fact_studi_mahasiswa`) | Lulus |
| Foreign key | 4 | Kunci yang tidak ada di dimensi ditolak, termasuk peran `sk_pend_ibu`; baris dimensi yang masih dipakai fakta tidak bisa dihapus | Lulus |
| NOT NULL | 1 | Kunci dimensi di fakta wajib terisi | Lulus |
| CHECK measure | 9 | Jumlah = 1; *flag* 0/1; tidak putus studi dan lulus sekaligus; nilai masuk 0–200; unit lulus ≤ unit diambil; unit tidak negatif; nilai semester > 0 dan ≤ 20; skor risiko 0–1 | Lulus |
| Aturan ETL 7 | 2 | Nilai semester terisi jika dan hanya jika ada unit lulus | Lulus |
| Aturan ETL 8 | 3 | Mahasiswa tanpa data kurikuler diterima; penanda `kurikuler_tercatat` harus konsisten dengan isi measure kurikuler | Lulus |
| Dimensi | 6 | *Smart key* `dim_waktu`, kelengkapan indikator makro, natural key ganda, kode biner, rentang usia | Lulus |
| Referensi | 1 | Arah target hanya `>=` atau `<=` | Lulus |
| **Total** | **29** | | **29 lulus, 0 gagal** |

### 4.8.2 Uji muat penuh

Uji ini memastikan dua hal:

- DDL menerima seluruh data asli tanpa melanggar constraint;
- view KPI menghasilkan angka yang sama dengan EDA.

Data utama (4.424 baris) dimuat ke `staging.stg_mahasiswa`. Data itu lalu diolah bersama 9 tabel lookup dan 4 file data pendukung menjadi dimensi dan fakta, mengikuti aturan transformasi di Tabel 3.17. Pemuatan memakai SQL di dalam satu transaksi yang kemudian dibatalkan (ROLLBACK), sehingga data warehouse tetap kosong sampai ETL dijalankan. Keluaran uji disimpan di `sql/log/hasil_uji_muat_penuh.txt`.

Uji ini **bukan** implementasi ETL. ETL resmi dibuat dengan Pentaho di Bagian 5, dan pemeriksaan yang sama akan diulang oleh `sql/04_validasi_etl.sql` setelah job Pentaho dijalankan.

**Tabel 4.10 Hasil uji muat penuh**

| Pemeriksaan | Hasil di data warehouse | Pembanding | Status |
|---|---|---|---|
| Baris fakta | 4.424 | 4.424 baris sumber | Sama |
| Baris dimensi | waktu 11 · prodi 18 · mahasiswa 4.424 · jalur masuk 19 · pendidikan 36 · pekerjaan 50 · finansial 9 · status 4 · kategori risiko 4 · target KPI 6 | Dimensi berkode: jumlah kode sumber + 1 baris "Tidak diketahui" (contoh: prodi 17 + 1). `dim_mahasiswa`: jumlah baris sumber | Sesuai |
| Pelanggaran constraint | 0 | – | Lulus |
| Baris fakta yang jatuh ke kunci 0 | 0 | – | Semua kode dikenali |
| Mahasiswa tanpa data kurikuler | 180 | 180 (EDA) | Sama |
| Nilai semester yang terisi | 3.706 (semester 1) · 3.554 (semester 2) | Jumlah nilai > 0 di sumber | Sama |
| Total unit diambil / lulus, semester 1 | 27.741 / 20.822 | Sumber | Sama |
| Total unit diambil / lulus, semester 2 | 27.571 / 19.624 | Sumber | Sama |
| Rata-rata nilai masuk | 126,98 | Sumber | Sama |
| Status akhir | Dropout 1.421 · Enrolled 794 · Graduate 2.209 | EDA | Sama |
| KPI institusi (`v_kpi`) | K1 49,93% · K2 32,12% · K3 12,72 · K4 73,12% · K5 88,07% (K6 baru terisi setelah data mining, Bagian 6) | Baseline EDA: 49,9% · 32,1% · 12,72 · 73,1% · 88,1% (Tabel 3.15) | Sama |
| KPI per angkatan dan per prodi | 10 angkatan, 17 prodi | Tabel 3.16 dan Tabel 3.15 | Semua sama setelah pembulatan |
| Status K3–K4 prodi Desain Animasi dan Multimedia | "Data tidak lengkap" (cakupan 16,3%) | Tanda ⚠ di Tabel 3.15 | Sesuai |

## 4.9 Perubahan dari rancangan awal

Rancangan final mengembangkan draf star schema di rencana kerja dan Bagian 3 §3.7.2. Perubahannya:

**Tabel 4.11 Perubahan dari draf rancangan**

| No | Draf awal | Rancangan final | Alasan |
|---|---|---|---|
| 1 | `urutan_pilihan` di `dim_jalur_masuk` | Dipindah ke `dim_mahasiswa` | Urutan pilihan adalah sifat pendaftaran tiap mahasiswa, bukan sifat jalur masuk. Jika digabung, `dim_jalur_masuk` berubah dari daftar 18 kode codebook menjadi 57 kombinasi jalur × urutan yang bergantung pada data dan lebih sulit di-*lookup* |
| 2 | `kategori_risiko` berupa kolom teks di fakta | Dimensi baru `dim_kategori_risiko` dengan FK `sk_kategori_risiko` (*default* 0 = Belum dinilai) | Fakta hanya berisi kunci dan measure. Kategori perlu urutan tampil, dan ambang serta definisi "berisiko" untuk K6 cukup disimpan di satu tempat |
| 3 | "Setiap dimensi berkode punya anggota Tidak diketahui" | Diperjelas: 7 dimensi berkode punya kunci 0, `dim_mahasiswa` tidak, dan di `dim_kategori_risiko` kunci 0 berarti "Belum dinilai" | `dim_mahasiswa` dibentuk dari baris sumber itu sendiri, sehingga tidak mungkin ada mahasiswa yang tidak dikenali |
| 4 | Cara pembentukan kunci belum ditentukan | Identity untuk dimensi berkode, *smart key* tahun untuk `dim_waktu`, kunci tetap 0–3 untuk `dim_kategori_risiko` | Lihat §4.5 |
| 5 | `dim_waktu` berisi tahun, tahun akademik, indikator makro, dan periode ekonomi | Ditambah nilai makro versi dataset (kunci pencocokan unik) dan jarak pemetaan | Lookup ETL bisa langsung memakai dimensi ini, dan kualitas pemetaan tahun dapat ditelusuri |
| 6 | – | Kolom urutan tampil: `urutan` (`dim_status_akademik`, ditambahkan juga ke `data/lookup/status_akademik.csv`), `urutan_periode`, `urutan_kelompok_usia`, `urutan_jenjang` | Agar kategori di dashboard tampil dalam urutan logis (fitur *Sort by column* Power BI), bukan urutan abjad |
| 7 | – | 7 view analitik (§4.7) | Kebutuhan Power BI (*role-playing*), data mining, dan validasi KPI |

## 4.10 Implikasi untuk ETL (Bagian 5)

- **Urutan pemuatan:** staging → dimensi → `CALL dw.pr_isi_baris_bawaan();` → fakta → *write-back* hasil model → validasi.
- **Dimensi** dimuat dengan langkah *Insert / update* Pentaho berdasarkan natural key (SCD tipe 1). Surrogate key tidak dikirim karena dibuat otomatis oleh *identity*, sehingga kunci yang sudah dipakai fakta tetap stabil saat job dijalankan ulang. Pengecualiannya `dim_waktu`: `sk_waktu` diisi dengan tahun angkatan.
- **`dim_finansial`** dibentuk dari perkalian kartesius tiga variabel biner di `data/lookup/kode_biner.csv` (langkah *Join Rows (cartesian product)*), lalu dimuat dengan *Insert / update*. Langkah *Combination lookup/update* tidak dipakai karena hanya mengisi kolom kunci, sedangkan kolom label di dimensi ini wajib terisi (NOT NULL).
- **Fakta** dimuat ulang penuh (kosongkan, lalu isi) karena sumbernya satu snapshot. Setiap kode di-*lookup* ke surrogate key-nya: `dim_pendidikan` tiga kali dan `dim_pekerjaan` dua kali, masing-masing dengan kolom sumber yang berbeda. Kode yang tidak ditemukan diganti 0.
- **Aturan ETL 7 dan 8** wajib diterapkan sebelum *Table output*. Jika terlewat, constraint CHECK akan menolak baris (§4.7).
- **Write-back hasil model** (Bagian 6) memperbarui `skor_risiko` dan `sk_kategori_risiko` di fakta serta `skor_min` di `dim_kategori_risiko`. Langkah ini dijalankan setelah fakta dimuat di job yang sama, agar skor risiko tidak hilang saat job diulang.

## 4.11 Bukti implementasi di PostgreSQL

DDL lengkap (`sql/01_ddl_star_schema.sql`) dimuat di Lampiran A. Bukti teks juga sudah tersimpan:

- `sql/log/struktur_dw.txt` berisi daftar schema, tabel, view, prosedur, struktur tabel fakta, 12 foreign key, jumlah constraint per jenis, dan isi baris bawaan;
- `sql/log/hasil_uji_ddl.txt` berisi hasil 29 uji constraint;
- `sql/log/hasil_uji_muat_penuh.txt` berisi keluaran uji muat penuh (§4.8.2).

Screenshot berikut diambil dari pgAdmin 4, yang terpasang bersama PostgreSQL:

![Gambar 4.2 Skema dw dan staging di pgAdmin](gambar/bab4_02_pgadmin_object_explorer.png)

*Gambar 4.2 Skema `dw` dan `staging` di database `dw_pendidikan` (Object Explorer pgAdmin 4)*

> **[Screenshot belum ada]** *Object Explorer*: Servers → PostgreSQL 18 → Databases → `dw_pendidikan` → Schemas. Buka `dw` sampai terlihat 11 tabel, 7 view, dan 1 prosedur, serta `staging` dengan 1 tabel (ditambah 1 view validasi setelah ETL Bagian 5 dijalankan).

![Gambar 4.3 ERD database dw_pendidikan dari pgAdmin](gambar/bab4_03_pgadmin_erd.png)

*Gambar 4.3 ERD database `dw_pendidikan` dari pgAdmin 4, menunjukkan relasi foreign key star schema*

> **[Screenshot belum ada]** Klik kanan database `dw_pendidikan` → *ERD For Database*. Rapikan agar `fact_studi_mahasiswa` di tengah, lalu ambil screenshot sebagai bukti bahwa relasi benar-benar ada di database.

![Gambar 4.4 Hasil uji DDL di pgAdmin](gambar/bab4_04_pgadmin_uji_ddl.png)

*Gambar 4.4 Hasil `sql/03_uji_ddl.sql` di Query Tool pgAdmin 4: 29 uji lulus, 0 gagal*

> **[Screenshot belum ada]** Query Tool: buka dan jalankan `sql/03_uji_ddl.sql`. Ambil screenshot hasil terakhir: `jumlah_uji 29 | lulus 29 | gagal 0`.

---

*Catatan penyusunan (hapus sebelum dikumpulkan):*

- *Tempatkan Gambar 4.1 di halaman landscape agar teks kolom tetap terbaca saat dicetak.*
- *Lampirkan DDL lengkap (`sql/01_ddl_star_schema.sql`) di lampiran laporan, atau cantumkan link ke folder proyek.*
- *Ambil screenshot Gambar 4.2–4.4.*

## Referensi

- Kimball, R., & Ross, M. (2013). *The Data Warehouse Toolkit: The Definitive Guide to Dimensional Modeling* (3rd ed.). Wiley.
- The PostgreSQL Global Development Group. *PostgreSQL 18 Documentation*: CREATE TABLE, Constraints, Identity Columns. https://www.postgresql.org/docs/18/
