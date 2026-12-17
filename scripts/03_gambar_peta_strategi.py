"""Menggambar peta strategi BSC perspektif Pelanggan (Mahasiswa) untuk laporan Bagian 2.

Output : laporan/gambar/bab2_peta_strategi.png
Jalankan dari folder mana saja: python scripts/03_gambar_peta_strategi.py
Angka baseline diambil dari hasil EDA (notebooks/01_eda.ipynb); target dari data/lookup/target_kpi.csv.
"""
from pathlib import Path

import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, FancyBboxPatch

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "laporan" / "gambar" / "bab2_peta_strategi.png"

INK, INK2, NETRAL = "#191919", "#666666", "#767676"
ISI, GARIS = "#f3f3f3", "#c2c2c2"
plt.rcParams["font.family"] = ["Segoe UI", "DejaVu Sans"]

fig, ax = plt.subplots(figsize=(12, 7.6))
ax.set_xlim(0, 100)
ax.set_ylim(0, 100)
ax.axis("off")


def kotak(x0, x1, yc, tinggi, judul, baris, gelap=False):
    """Kotak sasaran strategis: judul tebal + baris KPI + baris keterangan (abu-abu)."""
    ax.add_patch(FancyBboxPatch((x0, yc - tinggi / 2), x1 - x0, tinggi,
                                boxstyle="round,pad=0,rounding_size=1.2",
                                facecolor=INK if gelap else ISI, edgecolor=INK if gelap else GARIS, linewidth=1))
    warna = "#ffffff" if gelap else INK
    if gelap:  # kotak objective: satu kalimat, rata tengah vertikal
        ax.text(x0 + 2, yc, judul, fontsize=11.5, fontweight="semibold", color=warna, va="center", linespacing=1.5)
        return
    y = yc + tinggi / 2 - 3.2
    ax.text(x0 + 2, y, judul, fontsize=11.5, fontweight="semibold", color=warna, va="center")
    for teks, abu in baris:
        y -= 3.6
        ax.text(x0 + 2, y, teks, fontsize=10, color=INK2 if abu else warna, va="center")


def panah(xy_dari, xy_ke):
    ax.add_patch(FancyArrowPatch(xy_dari, xy_ke, arrowstyle="-|>", mutation_scale=14,
                                 color=NETRAL, linewidth=1.4, shrinkA=0, shrinkB=0))


# Label tingkat (kiri)
for y, label in [(89, "Objective"), (62, "Hasil\n(lagging)"), (36, "Pendorong\n(leading)"), (11, "Pemungkin\n(enabler)")]:
    ax.text(0.5, y, label, fontsize=10, color=INK2, va="center", linespacing=1.3)

kotak(14, 100, 89, 11, "Meningkatkan keberhasilan studi mahasiswa dengan menekan angka putus studi\n"
      "melalui deteksi dini mahasiswa berisiko", [], gelap=True)
kotak(14, 55, 62, 15, "SS1 · Meningkatkan kelulusan tepat waktu",
      [("K1  Tingkat kelulusan tepat waktu  ≥ 50%", False), ("Baseline 49,9%", True)])
kotak(59, 100, 62, 15, "SS2 · Menekan angka putus studi",
      [("K2  Angka putus studi  ≤ 15%", False), ("Baseline 32,1%", True)])
kotak(14, 55, 36, 18.5, "SS3 · Meningkatkan capaian akademik",
      [("K3  Rata-rata nilai semester  ≥ 13,0 (skala 0–20)", False),
       ("K4  Rasio kelulusan unit kurikuler  ≥ 75%", False), ("Baseline K3 12,72 · K4 73,1%", True)])
kotak(59, 100, 36, 18.5, "SS4 · Menjaga keberlanjutan finansial studi",
      [("K5  Mahasiswa tanpa tunggakan biaya kuliah  ≥ 90%", False), ("Baseline 88,1%", True)])
kotak(36.5, 77.5, 11, 15, "SS5 · Mendeteksi dini mahasiswa berisiko",
      [("K6  Mahasiswa aktif yang diprediksi berisiko  ≤ 15%", False),
       ("Dihitung dari model data mining (Bagian 6)", True)])

# Hubungan sebab-akibat: pemungkin -> pendorong -> hasil -> objective
panah((50, 18.5), (34.5, 26.75))
panah((64, 18.5), (79.5, 26.75))
panah((34.5, 45.25), (34.5, 54.5))
panah((79.5, 45.25), (79.5, 54.5))
panah((48, 45.25), (66, 54.5))
panah((34.5, 69.5), (34.5, 83.5))
panah((79.5, 69.5), (79.5, 83.5))

ax.set_title("Peta strategi perspektif Pelanggan (Mahasiswa)", loc="left", fontsize=13.5,
             fontweight="semibold", color=INK, pad=6)
fig.text(0.125, 0.045, "Panah = hubungan sebab-akibat yang dihipotesiskan dan didukung temuan EDA (Bagian 3). "
         "Baseline = capaian seluruh mahasiswa angkatan 2008–2017.", fontsize=8.5, color=INK2)
OUT.parent.mkdir(parents=True, exist_ok=True)
fig.savefig(OUT, dpi=150, bbox_inches="tight")
print("Gambar ditulis:", OUT)
