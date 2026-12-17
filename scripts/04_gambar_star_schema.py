"""Menggambar diagram star schema langsung dari katalog PostgreSQL untuk laporan Bagian 4.

Diagram dibaca dari database yang berjalan (schema dw), bukan digambar manual, sehingga
selalu sama dengan DDL di sql/01_ddl_star_schema.sql.

Output : laporan/gambar/bab4_star_schema.png
         sql/star_schema.dbml  (tempel ke https://dbdiagram.io untuk melihat atau mengedit diagram)
Syarat : database dw_pendidikan sudah dibuat dengan sql/00_buat_database.sql dan sql/01_ddl_star_schema.sql.

Jalankan dari folder proyek:
    python scripts/04_gambar_star_schema.py
Koneksi memakai variabel lingkungan PostgreSQL standar (PGHOST, PGPORT, PGUSER, PGPASSWORD);
bawaannya localhost dan user postgres. Lokasi psql bisa diatur dengan --psql bila tidak ada di PATH.
"""
import argparse
import csv
import io
import math
import os
import shutil
import subprocess
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

ROOT = Path(__file__).resolve().parent.parent
OUT_PNG = ROOT / "laporan" / "gambar" / "bab4_star_schema.png"
OUT_DBML = ROOT / "sql" / "star_schema.dbml"
PSQL_WINDOWS = Path("C:/Program Files/PostgreSQL/18/bin/psql.exe")

INK, INK2, NETRAL = "#191919", "#666666", "#767676"
GARIS, ZEBRA = "#c2c2c2", "#f5f5f5"
plt.rcParams["font.family"] = ["Segoe UI", "DejaVu Sans"]

# Tata letak: urutan dimensi di tiap sisi mengikuti urutan kolom FK di tabel fakta.
# Dengan urutan ini garis relasi (siku) tidak ada yang bersilangan.
KIRI = ["dim_mahasiswa", "dim_waktu", "dim_jalur_masuk", "dim_kategori_risiko"]
TENGAH = ["fact_studi_mahasiswa", "ref_target_kpi"]
KANAN = ["dim_program_studi", "dim_pendidikan", "dim_pekerjaan", "dim_finansial", "dim_status_akademik"]
KETERANGAN = {
    "fact_studi_mahasiswa": "tabel fakta · 1 baris = 1 mahasiswa",
    "dim_mahasiswa": "profil demografis",
    "dim_waktu": "smart key = tahun · data pendukung World Bank",
    "dim_jalur_masuk": "jalur pendaftaran",
    "dim_kategori_risiko": "kategori dari model prediksi (data mining)",
    "dim_program_studi": "prodi + data pendukung ISCED-F 2013",
    "dim_pendidikan": "dimensi role-playing ×3",
    "dim_pekerjaan": "dimensi role-playing ×2",
    "dim_finansial": "junk dimension (8 kombinasi)",
    "dim_status_akademik": "status di akhir masa studi normal",
    "ref_target_kpi": "tabel referensi target KPI · tanpa relasi",
}
CATATAN = [
    "PK primary key · FK foreign key · UK natural key unik · UK* bagian dari natural key gabungan · "
    "di tabel fakta, kunci dimensi di atas garis tebal dan measure di bawahnya",
    "Garis relasi: kaki bercabang = sisi banyak, garis tegak = sisi satu · fakta ke dim_mahasiswa satu-satu "
    "karena grain 1 baris per mahasiswa",
    "Kunci 0 = anggota \"Tidak diketahui\" di semua dimensi kecuali dim_mahasiswa; di dim_kategori_risiko "
    "kunci 0 berarti \"Belum dinilai\"",
    "Digambar otomatis dari katalog PostgreSQL (database dw_pendidikan) sehingga sama dengan DDL "
    "sql/01_ddl_star_schema.sql · tabel staging tidak ditampilkan",
]

BARIS = 0.205        # tinggi satu baris kolom (inci)
LEBAR_DIM = 3.05
LEBAR_FAKTA = 3.35
CELAH_KIRI = 1.25    # jarak fakta ke dimensi kiri (4 jalur garis)
CELAH_KANAN = 1.75   # jarak fakta ke dimensi kanan (8 jalur garis)
CELAH_V = 0.27       # jarak vertikal antar-tabel
TEPI, ATAS, BAWAH = 0.25, 0.85, 1.05

KATALOG = """
SELECT cl.relname AS tabel,
       a.attnum AS urutan,
       a.attname AS kolom,
       format_type(a.atttypid, a.atttypmod) AS tipe,
       a.attnotnull AS wajib,
       EXISTS (SELECT 1 FROM pg_constraint p
               WHERE p.conrelid = cl.oid AND p.contype = 'p' AND a.attnum = ANY (p.conkey)) AS pk,
       EXISTS (SELECT 1 FROM pg_constraint u
               WHERE u.conrelid = cl.oid AND u.contype = 'u' AND u.conkey = ARRAY[a.attnum]::int2[]) AS uk_tunggal,
       (SELECT string_agg(u.conname, ',') FROM pg_constraint u
         WHERE u.conrelid = cl.oid AND u.contype = 'u' AND cardinality(u.conkey) > 1
           AND a.attnum = ANY (u.conkey)) AS uk_gabungan,
       (SELECT rc.relname || '.' || ra.attname
          FROM pg_constraint f
          JOIN pg_class rc ON rc.oid = f.confrelid
          JOIN pg_attribute ra ON ra.attrelid = f.confrelid AND ra.attnum = f.confkey[1]
         WHERE f.conrelid = cl.oid AND f.contype = 'f' AND f.conkey[1] = a.attnum) AS fk_ke,
       col_description(cl.oid, a.attnum) AS komentar,
       obj_description(cl.oid, 'pg_class') AS komentar_tabel
FROM pg_class cl
JOIN pg_namespace n ON n.oid = cl.relnamespace
JOIN pg_attribute a ON a.attrelid = cl.oid AND a.attnum > 0 AND NOT a.attisdropped
WHERE n.nspname = 'dw' AND cl.relkind = 'r'
ORDER BY cl.relname, a.attnum
"""


def cari_psql(pilihan: str | None) -> str:
    for calon in (pilihan, shutil.which("psql"), PSQL_WINDOWS if PSQL_WINDOWS.exists() else None):
        if calon:
            return str(calon)
    raise SystemExit("psql tidak ditemukan. Tambahkan ke PATH atau pakai opsi --psql <lokasi psql.exe>.")


def ambil_katalog(psql: str, database: str) -> dict[str, list[dict]]:
    """Membaca kolom, tipe, PK, UK, dan FK semua tabel di schema dw lewat psql."""
    env = dict(os.environ, PGCLIENTENCODING="UTF8")
    env.setdefault("PGHOST", "localhost")
    env.setdefault("PGUSER", "postgres")
    hasil = subprocess.run([psql, "-X", "-w", "--csv", "-d", database, "-c", KATALOG],
                           capture_output=True, text=True, encoding="utf-8", env=env)
    if hasil.returncode != 0:
        raise SystemExit(f"psql gagal membaca katalog:\n{hasil.stderr}")
    tabel: dict[str, list[dict]] = {}
    for r in csv.DictReader(io.StringIO(hasil.stdout)):
        for kunci in ("wajib", "pk", "uk_tunggal"):
            r[kunci] = r[kunci] == "t"
        tabel.setdefault(r["tabel"], []).append(r)
    if not tabel:
        raise SystemExit("Schema dw kosong. Jalankan sql/01_ddl_star_schema.sql lebih dulu.")
    return tabel


def singkat(tipe: str) -> str:
    return tipe.replace("character varying", "varchar").replace("timestamp without time zone", "timestamp")


def penanda(k: dict) -> str:
    bagian = []
    if k["pk"]:
        bagian.append("PK")
    if k["fk_ke"]:
        bagian.append("FK")
    if not k["pk"]:
        if k["uk_tunggal"]:
            bagian.append("UK")
        elif k["uk_gabungan"]:
            bagian.append("UK*")
    return " ".join(bagian)


def gambar_tabel(ax, nama: str, kolom: list[dict], x: float, y: float, w: float) -> None:
    fakta, referensi = nama.startswith("fact_"), nama.startswith("ref_")
    kepala = INK if fakta else ("#8a8a8a" if referensi else "#4d4d4d")
    tinggi_kepala = 2 * BARIS
    ax.add_patch(Rectangle((x, y), w, tinggi_kepala, facecolor=kepala, edgecolor="none", zorder=2))
    ax.text(x + 0.08, y + 0.70 * BARIS, nama, color="white", fontsize=9.2, fontweight="bold", va="center", zorder=3)
    ax.text(x + 0.08, y + 1.45 * BARIS, KETERANGAN.get(nama, ""), color="#e6e6e6", fontsize=7.1, va="center", zorder=3)
    for i, k in enumerate(kolom):
        yy = y + tinggi_kepala + i * BARIS
        ax.add_patch(Rectangle((x, yy), w, BARIS, facecolor=ZEBRA if i % 2 else "white", edgecolor="none", zorder=1))
        ax.text(x + 0.07, yy + BARIS / 2, penanda(k), fontsize=6.4, color=INK2, fontweight="bold", va="center", zorder=3)
        ax.text(x + 0.50, yy + BARIS / 2, k["kolom"], fontsize=8.2, color=INK, va="center", zorder=3,
                fontweight="bold" if k["pk"] else "normal")
        ax.text(x + w - 0.07, yy + BARIS / 2, singkat(k["tipe"]), fontsize=7.1, color=INK2, va="center",
                ha="right", zorder=3)
    if fakta:  # pemisah antara kunci dimensi dan measure
        n_kunci = sum(1 for k in kolom if k["fk_ke"])
        y_pisah = y + tinggi_kepala + n_kunci * BARIS
        ax.plot([x, x + w], [y_pisah, y_pisah], color=INK2, lw=0.9, zorder=3)
    ax.add_patch(Rectangle((x, y), w, tinggi_kepala + len(kolom) * BARIS, facecolor="none",
                           edgecolor=INK if fakta else GARIS, lw=1.3 if fakta else 0.9,
                           linestyle=(0, (4, 2)) if referensi else "-", zorder=4))


def ujung_banyak(ax, x0, y0, x1, y1, panjang=0.14, lebar=0.065):
    """Kaki gagak (sisi banyak) di titik (x0, y0), menghadap ke (x1, y1)."""
    d = math.hypot(x1 - x0, y1 - y0)
    ux, uy = (x1 - x0) / d, (y1 - y0) / d
    nx, ny = -uy, ux
    qx, qy = x0 + ux * panjang, y0 + uy * panjang
    for s in (-1, 0, 1):
        ax.plot([qx, x0 + nx * lebar * s], [qy, y0 + ny * lebar * s], color=NETRAL, lw=0.9, zorder=0.6)


def ujung_satu(ax, x1, y1, x0, y0, jarak=0.10, lebar=0.06):
    """Garis tegak (sisi satu) di dekat titik (x1, y1)."""
    d = math.hypot(x0 - x1, y0 - y1)
    ux, uy = (x0 - x1) / d, (y0 - y1) / d
    nx, ny = -uy, ux
    cx, cy = x1 + ux * jarak, y1 + uy * jarak
    ax.plot([cx - nx * lebar, cx + nx * lebar], [cy - ny * lebar, cy + ny * lebar], color=NETRAL, lw=0.9, zorder=0.6)


def gambar_diagram(tabel: dict[str, list[dict]], path: Path) -> None:
    tata = {"kiri": KIRI, "tengah": TENGAH, "kanan": KANAN}
    diharapkan = set(KIRI + TENGAH + KANAN)
    if set(tabel) != diharapkan:
        raise SystemExit(f"Tabel di database berbeda dengan tata letak diagram: {sorted(set(tabel) ^ diharapkan)}")

    def tinggi(nama):
        return (2 + len(tabel[nama])) * BARIS

    def tinggi_tumpuk(daftar):
        return sum(tinggi(n) for n in daftar) + CELAH_V * (len(daftar) - 1)

    tinggi_kolom = max(tinggi_tumpuk(d) for d in tata.values())
    x_sisi = {"kiri": TEPI, "tengah": TEPI + LEBAR_DIM + CELAH_KIRI,
              "kanan": TEPI + LEBAR_DIM + CELAH_KIRI + LEBAR_FAKTA + CELAH_KANAN}
    lebar_sisi = {"kiri": LEBAR_DIM, "tengah": LEBAR_FAKTA, "kanan": LEBAR_DIM}
    W = x_sisi["kanan"] + LEBAR_DIM + TEPI
    H = ATAS + tinggi_kolom + BAWAH

    fig = plt.figure(figsize=(W, H))
    ax = fig.add_axes([0, 0, 1, 1])
    ax.set_xlim(0, W)
    ax.set_ylim(H, 0)
    ax.axis("off")

    kotak = {}
    for sisi, daftar in tata.items():
        y = ATAS + (tinggi_kolom - tinggi_tumpuk(daftar)) / 2
        for nama in daftar:
            kotak[nama] = (x_sisi[sisi], y, lebar_sisi[sisi])
            y += tinggi(nama) + CELAH_V
    for nama, (x, y, w) in kotak.items():
        gambar_tabel(ax, nama, tabel[nama], x, y, w)

    # Relasi FK sebagai garis siku: keluar mendatar dari baris FK di fakta, naik/turun di jalur vertikalnya
    # sendiri, lalu masuk mendatar ke baris PK dimensi. Relasi yang baris FK-nya paling bawah memakai jalur
    # paling dekat ke fakta, sehingga tidak ada garis yang bersilangan.
    xf, yf, wf = kotak["fact_studi_mahasiswa"]
    garis = {True: [], False: []}  # kunci: dimensi ada di kiri fakta?
    for i, k in enumerate(tabel["fact_studi_mahasiswa"]):
        if not k["fk_ke"]:
            continue
        dim = k["fk_ke"].split(".")[0]
        xd, yd, wd = kotak[dim]
        i_pk = next(j for j, kd in enumerate(tabel[dim]) if kd["pk"])
        di_kiri = xd < xf
        garis[di_kiri].append((yf + 2 * BARIS + (i + 0.5) * BARIS,      # y baris FK di fakta
                               yd + 2 * BARIS + (i_pk + 0.5) * BARIS,   # y baris PK di dimensi
                               xd + wd if di_kiri else xd,              # x tepi dimensi
                               k["pk"]))                                # FK sekaligus PK fakta = satu-satu
    for di_kiri, daftar in garis.items():
        daftar.sort(key=lambda g: -g[0])
        x_fakta = xf if di_kiri else xf + wf
        celah = CELAH_KIRI if di_kiri else CELAH_KANAN
        arah = -1 if di_kiri else 1
        for n, (ys, yt, x_dim, satu_satu) in enumerate(daftar):
            x_jalur = x_fakta + arah * celah * (n + 1) / (len(daftar) + 1)
            ax.plot([x_fakta, x_jalur, x_jalur, x_dim], [ys, ys, yt, yt], color=NETRAL, lw=0.9,
                    zorder=0.5, solid_joinstyle="miter")
            if satu_satu:
                ujung_satu(ax, x_fakta, ys, x_jalur, ys)
            else:
                ujung_banyak(ax, x_fakta, ys, x_jalur, ys)
            ujung_satu(ax, x_dim, yt, x_jalur, yt)
    n_relasi = sum(len(d) for d in garis.values())

    n_dim = sum(1 for n in tabel if n.startswith("dim_"))
    ax.text(TEPI, 0.32, "Star schema data warehouse keberhasilan studi mahasiswa", fontsize=13.5,
            fontweight="bold", color=INK, va="center")
    ax.text(TEPI, 0.60, f"Schema dw di PostgreSQL · 1 tabel fakta, {n_dim} tabel dimensi, 1 tabel referensi, "
            f"{n_relasi} relasi foreign key", fontsize=9.5, color=INK2, va="center")
    for i, teks in enumerate(CATATAN):
        ax.text(TEPI, H - 0.25 - 0.2 * (len(CATATAN) - 1 - i), teks, fontsize=7.8, color=INK2, va="center")

    path.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(path, dpi=200, facecolor="white")
    plt.close(fig)


def kutip(teks: str | None) -> str:
    return " ".join((teks or "").split()).replace("\\", "\\\\").replace("'", "\\'")


def tulis_dbml(tabel: dict[str, list[dict]], path: Path) -> None:
    urutan = TENGAH[:1] + KIRI + KANAN + TENGAH[1:]
    baris = ["// Dibuat otomatis dari katalog PostgreSQL oleh scripts/04_gambar_star_schema.py.",
             "// Tempel ke https://dbdiagram.io untuk melihat atau mengedit diagram. Sumber kebenaran tetap",
             "// sql/01_ddl_star_schema.sql; jalankan ulang skrip ini setiap kali DDL berubah.", ""]
    referensi = []
    for nama in urutan:
        kolom = tabel[nama]
        baris.append(f"Table dw.{nama} [note: '{kutip(kolom[0]['komentar_tabel'])}'] {{")
        gabungan: dict[str, list[str]] = {}
        for k in kolom:
            tipe = singkat(k["tipe"])
            tipe = f'"{tipe}"' if ("," in tipe or " " in tipe) else tipe
            atribut = []
            if k["pk"]:
                atribut.append("pk")
            elif k["wajib"]:
                atribut.append("not null")
            if k["uk_tunggal"] and not k["pk"]:
                atribut.append("unique")
            atribut.append(f"note: '{kutip(k['komentar'])}'")
            baris.append(f"  {k['kolom']} {tipe} [{', '.join(atribut)}]")
            for nama_uk in filter(None, (k["uk_gabungan"] or "").split(",")):
                gabungan.setdefault(nama_uk, []).append(k["kolom"])
            if k["fk_ke"]:
                relasi = "-" if k["pk"] else ">"   # '-' satu-satu, '>' banyak-ke-satu
                referensi.append(f"Ref: dw.{nama}.{k['kolom']} {relasi} dw.{k['fk_ke']}")
        if gabungan:
            baris.append("")
            baris.append("  indexes {")
            for nama_uk, kol in gabungan.items():
                baris.append(f"    ({', '.join(kol)}) [unique, name: '{nama_uk}']")
            baris.append("  }")
        baris.append("}")
        baris.append("")
    baris.extend(referensi)
    path.write_text("\n".join(baris) + "\n", encoding="utf-8")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--psql", help="lokasi psql.exe (bawaan: dari PATH atau instalasi PostgreSQL 18)")
    parser.add_argument("--db", default=os.environ.get("PGDATABASE", "dw_pendidikan"), help="nama database")
    args = parser.parse_args()

    tabel = ambil_katalog(cari_psql(args.psql), args.db)
    gambar_diagram(tabel, OUT_PNG)
    tulis_dbml(tabel, OUT_DBML)
    n_kolom = sum(len(k) for k in tabel.values())
    print(f"{len(tabel)} tabel, {n_kolom} kolom dibaca dari schema dw.")
    print(f"Diagram : {OUT_PNG.relative_to(ROOT)}")
    print(f"DBML    : {OUT_DBML.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
