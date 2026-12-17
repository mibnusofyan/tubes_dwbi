"""Mengubah unduhan API World Bank (JSON) menjadi satu CSV indikator makro Portugal per tahun,
lalu mengecek apakah kombinasi kolom makro di dataset utama cocok dengan tahun tertentu.

Input : data/raw/worldbank/PRT_<kode_indikator>.json
        data/raw/uci_697/data.csv
Output: data/pendukung/makro_portugal_worldbank.csv   (sumber dimensi waktu untuk ETL Pentaho)

Jalankan dari folder proyek:
    python -I scripts/02_siapkan_makro_worldbank.py
"""
import json
from pathlib import Path

import pandas as pd

ROOT = Path(__file__).resolve().parents[1]
WB = ROOT / "data" / "raw" / "worldbank"
DATA_UTAMA = ROOT / "data" / "raw" / "uci_697" / "data.csv"
OUT = ROOT / "data" / "pendukung" / "makro_portugal_worldbank.csv"

INDIKATOR = {
    "SL.UEM.TOTL.NE.ZS": "pengangguran_pct",      # Unemployment, total (% of labor force), national estimate
    "FP.CPI.TOTL.ZG": "inflasi_pct",              # Inflation, consumer prices (annual %)
    "NY.GDP.MKTP.KD.ZG": "pertumbuhan_pdb_pct",   # GDP growth (annual %)
}


def main() -> None:
    kolom = []
    for kode, nama in INDIKATOR.items():
        isi = json.loads((WB / f"PRT_{kode}.json").read_text(encoding="utf-8"))
        kolom.append(pd.Series({int(r["date"]): r["value"] for r in isi[1]}, name=nama))
    makro = pd.concat(kolom, axis=1).sort_index().rename_axis("tahun").reset_index()
    makro = makro.round(2)
    makro.to_csv(OUT, index=False, encoding="utf-8")
    print(f"{OUT.relative_to(ROOT)}: {len(makro)} baris ({makro.tahun.min()}-{makro.tahun.max()})")

    # Verifikasi cepat: kombinasi makro di data utama -> tahun World Bank terdekat
    df = pd.read_csv(DATA_UTAMA, sep=";", encoding="utf-8-sig")
    kombinasi = (df.groupby(["Unemployment rate", "Inflation rate", "GDP"]).size()
                   .reset_index(name="jumlah_mahasiswa"))
    hasil = []
    for _, k in kombinasi.iterrows():
        jarak = ((makro["pengangguran_pct"] - k["Unemployment rate"]).abs()
                 + (makro["inflasi_pct"] - k["Inflation rate"]).abs()
                 + (makro["pertumbuhan_pdb_pct"] - k["GDP"]).abs())
        urut = jarak.sort_values()
        hasil.append({
            "pengangguran": k["Unemployment rate"], "inflasi": k["Inflation rate"], "pdb": k["GDP"],
            "n": k["jumlah_mahasiswa"],
            "tahun_terdekat": int(makro.loc[urut.index[0], "tahun"]), "jarak": round(urut.iloc[0], 2),
            "tahun_kedua": int(makro.loc[urut.index[1], "tahun"]), "jarak_kedua": round(urut.iloc[1], 2),
        })
    hasil = pd.DataFrame(hasil).sort_values("tahun_terdekat")
    print("\nKombinasi makro di data utama vs tahun World Bank terdekat:")
    print(hasil.to_string(index=False))
    print("\nSemua kombinasi terpetakan ke tahun berbeda:", hasil["tahun_terdekat"].is_unique)


if __name__ == "__main__":
    main()
