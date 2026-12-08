#!/usr/bin/env python3
"""
Transform PEMBAGIAN MEJA.csv to app's expected import format.

App expects: id,nama,instansi,noMeja,kehadiran
"""

import csv
import sys
from pathlib import Path

SOURCE_CSV = Path("PEMBAGIAN MEJA.csv")
OUTPUT_CSV = Path("import_ready.csv")


def clean(s: str) -> str:
    return s.strip()


def parse_source(source_path: Path):
    """Parse the complex multi-block CSV into flat records."""
    with open(source_path, encoding="utf-8") as f:
        reader = csv.reader(f)
        rows = list(reader)

    records = []

    # Track MEJA per block index (0=left, 4=middle, 8=right)
    meja_per_block = {0: None, 4: None, 8: None}
    block_suffix = {0: "L", 4: "M", 8: "R"}

    for row_idx, row in enumerate(rows):
        if len(row) < 3:
            continue

        # Check for MEJA header in each block
        for block_start in [0, 4, 8]:
            if block_start < len(row):
                cell = clean(row[block_start])
                if cell.upper().startswith("MEJA"):
                    meja_per_block[block_start] = cell

        # Process data rows in each block
        for block_start in [0, 4, 8]:
            if block_start + 2 >= len(row):
                continue

            no_cell = clean(row[block_start])
            nama_cell = clean(row[block_start + 1])
            instansi_cell = clean(row[block_start + 2]) if block_start + 2 < len(row) else ""

            # Skip headers and empty rows
            if not no_cell or not nama_cell:
                continue
            if no_cell.upper().startswith("MEJA"):
                continue
            if nama_cell.upper() in ("PEMBAGIAN MEJA", "ACARA TUTUP TAHUN", "RTC - COMPUTA - ARTECH - TOV", "02 JANUARI 2024"):
                continue

            # Validate no_cell is a number
            try:
                seat_no = int(no_cell)
            except ValueError:
                continue

            meja_for_block = meja_per_block[block_start]

            # Build unique ID: MEJA-{meja_num}{block_suffix}{seat_no}
            meja_num = meja_for_block.replace("MEJA", "").strip() if meja_for_block else "?"
            unique_id = f"MEJA{meja_num}{block_suffix[block_start]}{seat_no}"

            records.append({
                "id": unique_id,
                "nama": nama_cell,
                "instansi": instansi_cell if instansi_cell else "",
                "noMeja": meja_for_block if meja_for_block else "",
                "kehadiran": "Tidak"  # Default, can be changed manually later
            })

    return records


def write_output(records, output_path: Path):
    """Write records in app's expected CSV format."""
    headers = ["id", "nama", "instansi", "noMeja", "kehadiran"]

    with open(output_path, "w", encoding="utf-8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=headers)
        writer.writeheader()
        for r in records:
            writer.writerow(r)

    print(f"Written {len(records)} records to {output_path}")


def main():
    if not SOURCE_CSV.exists():
        print(f"Source not found: {SOURCE_CSV}")
        sys.exit(1)

    records = parse_source(SOURCE_CSV)
    write_output(records, OUTPUT_CSV)

    # Show sample
    print("\nSample records:")
    for r in records[:10]:
        print(f"  {r['id']} | {r['nama']} | {r['instansi']} | {r['noMeja']} | {r['kehadiran']}")

    total_meja = len(set(r["noMeja"] for r in records))
    print(f"\nTotal unique meja: {total_meja}")
    print(f"Total guests: {len(records)}")


if __name__ == "__main__":
    main()