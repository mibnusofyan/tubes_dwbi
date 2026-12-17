"""Menyusun tabel lookup (decode kode) dari codebook UCI #697 dan tabel referensi ISCED-F 2013.

Input : data/raw/uci_697_codebook/metadata.json   (unduhan API UCI, berisi deskripsi tiap variabel)
Output: data/lookup/*.csv                        (dipakai ETL Pentaho untuk mengisi tabel dimensi)
        data/pendukung/isced_*.csv / pemetaan_*   (data pendukung rumpun bidang studi)

Jalankan dari folder proyek:
    python -I scripts/01_siapkan_lookup.py
"""
import json
import re
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
META = ROOT / "data" / "raw" / "uci_697_codebook" / "metadata.json"
OUT_LOOKUP = ROOT / "data" / "lookup"
OUT_PENDUKUNG = ROOT / "data" / "pendukung"

# Pola "kode - label". Codebook UCI memakai tanda hubung, en dash, atau karakter rusak (U+FFFD).
POLA_KODE = re.compile(r"(?:(?<=\s)|^)(\d+)\s*[-–—�]\s+")


def urai_kode(deskripsi: str) -> pd.DataFrame:
    """Memecah deskripsi '1 - single 2 - married ...' menjadi tabel kode dan label."""
    teks = " ".join(deskripsi.split())
    cocok = list(POLA_KODE.finditer(teks))
    baris = []
    for i, m in enumerate(cocok):
        akhir = cocok[i + 1].start() if i + 1 < len(cocok) else len(teks)
        label = teks[m.end():akhir].strip().rstrip(";").strip().replace("�", "-")
        baris.append({"kode": int(m.group(1)), "label_en": label})
    return pd.DataFrame(baris)


def cek_lengkap(df: pd.DataFrame, kolom: str, nama: str) -> None:
    kosong = df[df[kolom].isna()]
    if not kosong.empty:
        raise ValueError(f"{nama}: kode tanpa pemetaan -> {kosong['kode'].tolist()}")


def simpan(df: pd.DataFrame, path: Path) -> None:
    df.to_csv(path, index=False, encoding="utf-8")
    print(f"  {path.relative_to(ROOT)}: {len(df)} baris")


# ---------------------------------------------------------------- pemetaan berbahasa Indonesia
LABEL_NIKAH = {
    1: "Lajang", 2: "Menikah", 3: "Cerai mati (duda/janda)", 4: "Cerai hidup",
    5: "Hidup bersama tanpa nikah", 6: "Pisah secara hukum",
}

JALUR = {  # kode: (label_id, kategori_id)
    1: ("Fase 1 - kontingen umum", "Seleksi reguler (fase 1-3)"),
    2: ("Peraturan No. 612/93", "Peraturan khusus"),
    5: ("Fase 1 - kontingen khusus Kep. Azores", "Kontingen khusus kepulauan"),
    7: ("Pemegang ijazah pendidikan tinggi lain", "Pemegang ijazah lain"),
    10: ("Peraturan No. 854-B/99", "Peraturan khusus"),
    15: ("Mahasiswa internasional (sarjana)", "Mahasiswa internasional"),
    16: ("Fase 1 - kontingen khusus Kep. Madeira", "Kontingen khusus kepulauan"),
    17: ("Fase 2 - kontingen umum", "Seleksi reguler (fase 1-3)"),
    18: ("Fase 3 - kontingen umum", "Seleksi reguler (fase 1-3)"),
    26: ("Peraturan No. 533-A/99 b2 (rencana studi berbeda)", "Peraturan khusus"),
    27: ("Peraturan No. 533-A/99 b3 (institusi lain)", "Peraturan khusus"),
    39: ("Usia di atas 23 tahun", "Jalur usia > 23 tahun"),
    42: ("Transfer", "Pindahan/alih program"),
    43: ("Pindah program studi", "Pindahan/alih program"),
    44: ("Pemegang diploma spesialisasi teknologi", "Pemegang ijazah lain"),
    51: ("Pindah institusi/program studi", "Pindahan/alih program"),
    53: ("Pemegang diploma siklus pendek", "Pemegang ijazah lain"),
    57: ("Pindah institusi/program studi (internasional)", "Pindahan/alih program"),
}

PRODI = {  # kode: (nama_prodi_id, waktu_kuliah_program)
    33: ("Teknologi Produksi Biofuel", "Siang"),
    171: ("Desain Animasi dan Multimedia", "Siang"),
    8014: ("Pekerjaan Sosial (kelas malam)", "Malam"),
    9003: ("Agronomi", "Siang"),
    9070: ("Desain Komunikasi", "Siang"),
    9085: ("Keperawatan Hewan", "Siang"),
    9119: ("Teknik Informatika", "Siang"),
    9130: ("Ekuinkultur (Peternakan Kuda)", "Siang"),
    9147: ("Manajemen", "Siang"),
    9238: ("Pekerjaan Sosial", "Siang"),
    9254: ("Pariwisata", "Siang"),
    9500: ("Keperawatan", "Siang"),
    9556: ("Kesehatan Gigi dan Mulut", "Siang"),
    9670: ("Manajemen Periklanan dan Pemasaran", "Siang"),
    9773: ("Jurnalistik dan Komunikasi", "Siang"),
    9853: ("Pendidikan Dasar", "Siang"),
    9991: ("Manajemen (kelas malam)", "Malam"),
}

# Jenjang ringkas untuk kode pendidikan (dipakai bersama: kualifikasi sebelumnya, ibu, ayah)
JENJANG = {
    "Tidak diketahui": (0, [34]),
    "Dasar atau lebih rendah": (1, [11, 19, 26, 29, 30, 35, 36, 37, 38]),
    "Menengah": (2, [1, 9, 10, 12, 13, 14, 15, 18, 20, 22, 25, 27, 31, 33, 39]),
    "Pendidikan tinggi (diploma/sarjana)": (3, [2, 3, 6, 40, 41, 42]),
    "Pascasarjana": (4, [4, 5, 43, 44]),
}

# Kelompok besar pekerjaan (struktur ISCO-08 yang dipakai klasifikasi Portugal)
KELOMPOK_PEKERJAAN = {
    0: "Pelajar/mahasiswa",
    1: "Pimpinan, direktur dan manajer",
    2: "Tenaga profesional/ahli",
    3: "Teknisi dan asisten profesional",
    4: "Tenaga tata usaha",
    5: "Tenaga jasa, keamanan dan penjualan",
    6: "Petani dan pekerja terampil pertanian/perikanan",
    7: "Pekerja terampil industri, konstruksi dan kerajinan",
    8: "Operator mesin dan perakit",
    9: "Pekerja tidak terampil",
    10: "Angkatan bersenjata",
    90: "Situasi lain",
    99: "Tidak diisi",
}


def kelompok_pekerjaan(kode: int) -> int:
    if kode < 100:
        return kode  # kode 0-10, 90, 99 sudah berupa kelompok besar
    if kode < 110:
        return 10  # 101-103 = angkatan bersenjata
    return (kode // 10) % 10  # 112 -> 1, 125 -> 2, ..., 195 -> 9


NEGARA = {  # kode: (negara_id, kawasan_id)
    1: ("Portugal", "Portugal"),
    2: ("Jerman", "Eropa lain"),
    6: ("Spanyol", "Eropa lain"),
    11: ("Italia", "Eropa lain"),
    13: ("Belanda", "Eropa lain"),
    14: ("Inggris", "Eropa lain"),
    17: ("Lituania", "Eropa lain"),
    21: ("Angola", "Afrika berbahasa Portugis"),
    22: ("Tanjung Verde", "Afrika berbahasa Portugis"),
    24: ("Guinea", "Afrika berbahasa Portugis"),
    25: ("Mozambik", "Afrika berbahasa Portugis"),
    26: ("Sao Tome dan Principe", "Afrika berbahasa Portugis"),
    32: ("Turki", "Lainnya"),
    41: ("Brasil", "Amerika Latin"),
    62: ("Rumania", "Eropa lain"),
    100: ("Moldova", "Eropa lain"),
    101: ("Meksiko", "Amerika Latin"),
    103: ("Ukraina", "Eropa lain"),
    105: ("Rusia", "Eropa lain"),
    108: ("Kuba", "Amerika Latin"),
    109: ("Kolombia", "Amerika Latin"),
}

BINER = {  # nama variabel di codebook: (nama kolom di data.csv, {kode: label_id})
    "Daytime/evening attendance": ("Daytime/evening attendance", {1: "Siang", 0: "Malam"}),
    "Displaced": ("Displaced", {1: "Ya (perantau)", 0: "Tidak"}),
    "Educational special needs": ("Educational special needs", {1: "Ya", 0: "Tidak"}),
    "Debtor": ("Debtor", {1: "Ya (punya utang)", 0: "Tidak"}),
    "Tuition fees up to date": ("Tuition fees up to date", {1: "Lunas", 0: "Menunggak"}),
    "Gender": ("Gender", {1: "Laki-laki", 0: "Perempuan"}),
    "Scholarship holder": ("Scholarship holder", {1: "Penerima beasiswa", 0: "Bukan penerima"}),
    "International": ("International", {1: "Ya", 0: "Tidak"}),
}

ISCED_BIDANG = [  # ISCED-F 2013, bidang luas (broad field)
    ("00", "Generic programmes and qualifications", "Program dan kualifikasi umum"),
    ("01", "Education", "Pendidikan"),
    ("02", "Arts and humanities", "Seni dan humaniora"),
    ("03", "Social sciences, journalism and information", "Ilmu sosial, jurnalistik dan informasi"),
    ("04", "Business, administration and law", "Bisnis, administrasi dan hukum"),
    ("05", "Natural sciences, mathematics and statistics", "Ilmu alam, matematika dan statistika"),
    ("06", "Information and Communication Technologies", "Teknologi informasi dan komunikasi"),
    ("07", "Engineering, manufacturing and construction", "Teknik, manufaktur dan konstruksi"),
    ("08", "Agriculture, forestry, fisheries and veterinary", "Pertanian, kehutanan, perikanan dan kedokteran hewan"),
    ("09", "Health and welfare", "Kesehatan dan kesejahteraan"),
    ("10", "Services", "Jasa"),
    ("99", "Field unknown", "Tidak diketahui"),
]

PRODI_KE_ISCED = {
    33: "07", 171: "02", 8014: "09", 9003: "08", 9070: "02", 9085: "08", 9119: "06", 9130: "08",
    9147: "04", 9238: "09", 9254: "10", 9500: "09", 9556: "09", 9670: "04", 9773: "03", 9853: "01",
    9991: "04",
}

STATUS = [  # kode di kolom Target; urutan = urutan tampil di dashboard (Sort by column)
    ("Dropout", "Putus studi", 1, 0, "Keluar sebelum menyelesaikan studi", 1),
    ("Enrolled", "Belum lulus (masih terdaftar)", 0, 0, "Masih terdaftar setelah masa studi normal berakhir", 2),
    ("Graduate", "Lulus tepat waktu", 0, 1, "Lulus dalam masa studi normal", 3),
]


def main() -> None:
    OUT_LOOKUP.mkdir(parents=True, exist_ok=True)
    OUT_PENDUKUNG.mkdir(parents=True, exist_ok=True)
    meta = json.loads(META.read_text(encoding="utf-8"))
    deskripsi = {v["name"]: v["description"] for v in meta["data"]["variables"]}
    kode = {nama: urai_kode(deskripsi[nama]) for nama in [
        "Marital Status", "Application mode", "Course", "Previous qualification", "Nacionality",
        "Mother's qualification", "Father's qualification", "Mother's occupation", "Father's occupation",
        *BINER.keys(),
    ]}
    print("Jumlah kode hasil urai codebook:")
    for nama, t in kode.items():
        print(f"  {nama}: {len(t)}")

    print("\nMenulis file lookup:")
    t = kode["Marital Status"].assign(label_id=lambda d: d["kode"].map(LABEL_NIKAH))
    cek_lengkap(t, "label_id", "status pernikahan")
    simpan(t, OUT_LOOKUP / "status_pernikahan.csv")

    t = kode["Application mode"].assign(
        label_id=lambda d: d["kode"].map(lambda k: JALUR.get(k, (None, None))[0]),
        kategori_id=lambda d: d["kode"].map(lambda k: JALUR.get(k, (None, None))[1]),
    )
    cek_lengkap(t, "kategori_id", "jalur masuk")
    simpan(t, OUT_LOOKUP / "jalur_masuk.csv")

    t = kode["Course"].assign(
        nama_prodi_id=lambda d: d["kode"].map(lambda k: PRODI.get(k, (None, None))[0]),
        waktu_kuliah_program=lambda d: d["kode"].map(lambda k: PRODI.get(k, (None, None))[1]),
    )
    cek_lengkap(t, "nama_prodi_id", "program studi")
    simpan(t, OUT_LOOKUP / "program_studi.csv")

    # Pendidikan: satu tabel untuk tiga peran (kualifikasi sebelumnya, ibu, ayah)
    q_ibu, q_ayah, q_prev = (kode[n] for n in ["Mother's qualification", "Father's qualification", "Previous qualification"])
    t = pd.concat([q_ibu, q_ayah, q_prev]).drop_duplicates("kode", keep="first").sort_values("kode")
    beda = q_prev.merge(q_ibu, on="kode", suffixes=("_prev", "_ortu"))
    beda = beda[beda["label_en_prev"].str.lower() != beda["label_en_ortu"].str.lower()]
    peta = {k: (nama, urut) for nama, (urut, daftar) in JENJANG.items() for k in daftar}
    t = t.assign(
        jenjang_id=lambda d: d["kode"].map(lambda k: peta.get(k, (None, None))[0]),
        urutan_jenjang=lambda d: d["kode"].map(lambda k: peta.get(k, (None, None))[1]),
    )
    cek_lengkap(t, "jenjang_id", "pendidikan")
    simpan(t, OUT_LOOKUP / "pendidikan.csv")

    # Pekerjaan: satu tabel untuk dua peran (ibu, ayah)
    p_ibu, p_ayah = kode["Mother's occupation"], kode["Father's occupation"]
    t = pd.concat([p_ayah, p_ibu]).drop_duplicates("kode", keep="first").sort_values("kode")
    beda_kerja = p_ibu.merge(p_ayah, on="kode", suffixes=("_ibu", "_ayah"))
    beda_kerja = beda_kerja[beda_kerja["label_en_ibu"].str.lower() != beda_kerja["label_en_ayah"].str.lower()]
    t = t.assign(kode_kelompok=lambda d: d["kode"].map(kelompok_pekerjaan))
    t = t.assign(kelompok_id=lambda d: d["kode_kelompok"].map(KELOMPOK_PEKERJAAN))
    cek_lengkap(t, "kelompok_id", "pekerjaan")
    simpan(t, OUT_LOOKUP / "pekerjaan.csv")

    t = kode["Nacionality"].assign(
        negara_id=lambda d: d["kode"].map(lambda k: NEGARA.get(k, (None, None))[0]),
        kawasan_id=lambda d: d["kode"].map(lambda k: NEGARA.get(k, (None, None))[1]),
    )
    cek_lengkap(t, "negara_id", "kewarganegaraan")
    simpan(t, OUT_LOOKUP / "kewarganegaraan.csv")

    bagian = []
    for nama, (kolom, label) in BINER.items():
        b = kode[nama].assign(variabel=kolom, label_id=lambda d: d["kode"].map(label))
        cek_lengkap(b, "label_id", nama)
        bagian.append(b[["variabel", "kode", "label_en", "label_id"]])
    simpan(pd.concat(bagian), OUT_LOOKUP / "kode_biner.csv")

    t = pd.DataFrame(STATUS, columns=["kode", "label_id", "flag_dropout", "flag_lulus_tepat_waktu", "keterangan", "urutan"])
    simpan(t, OUT_LOOKUP / "status_akademik.csv")

    print("\nMenulis data pendukung ISCED-F 2013:")
    simpan(pd.DataFrame(ISCED_BIDANG, columns=["kode_isced", "bidang_en", "bidang_id"]),
           OUT_PENDUKUNG / "isced_f2013_bidang_luas.csv")
    simpan(pd.DataFrame(sorted(PRODI_KE_ISCED.items()), columns=["kode_prodi", "kode_isced"]),
           OUT_PENDUKUNG / "pemetaan_prodi_isced.csv")
    if set(PRODI_KE_ISCED) != set(kode["Course"]["kode"]):
        raise ValueError("Pemetaan ISCED tidak mencakup semua program studi")

    print("\nLabel berbeda antara 'Previous qualification' dan 'Mother's qualification' (kode sama):")
    print(beda.to_string(index=False) if not beda.empty else "  (tidak ada)")
    print("\nLabel berbeda antara pekerjaan ibu dan ayah (kode sama):")
    print(beda_kerja.to_string(index=False) if not beda_kerja.empty else "  (tidak ada)")


if __name__ == "__main__":
    main()
