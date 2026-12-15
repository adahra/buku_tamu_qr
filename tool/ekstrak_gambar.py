import fitz  # PyMuPDF
import os
import re

# --- SETTING, GANTI NENG KENE ---
PDF_PATH = "83e-11f1-9014-af24f9360c92.pdf"  # ganti jeneng PDF-mu
OUTPUT_DIR = "hasil_kartu"  # folder hasil-e
DPI = 250  # makin gede makin tajem, 250 wes cukup gawe print
# ---------------------------------

os.makedirs(OUTPUT_DIR, exist_ok=True)

def bersihkan_nama(nama):
    # Ben jeneng file aman, ora ono karakter aneh koyo / : .
    nama = nama.strip()
    nama = re.sub(r'[^A-Za-z0-9_ ]', '', nama)
    nama = nama.replace(" ", "_")
    if not nama:
        nama = "UNKNOWN"
    return nama

doc = fitz.open(PDF_PATH)
print(f"Total halaman: {len(doc)}")

total_kartu = 0

for pno in range(len(doc)):
    page = doc[pno]

    # 1. GOLEK KOTAK GARIS PUTUS-PUTUS (dashed)
    # Neng PDF-mu, saben kartu dikasih garis putus-putus
    # get_drawings() bakal ngebalekke kabeh garis/kotak
    # sing ono dashes-e = garis putus-putus = border kartu
    draws = [d for d in page.get_drawings() if d.get('dashes')]

    # Nek PDF liyo ora ono garis putus-putus, fallback gawe grid 2x5
    if not draws:
        print(f"Halaman {pno+1}: ora nemu garis putus-putus, pake mode grid 2x5")
        r = page.rect
        # Ukuran A4 dibagi 2 kolom, 5 baris
        for row in range(5):
            for col in range(2):
                x0 = r.x0 + col * (r.width / 2)
                x1 = r.x0 + (col + 1) * (r.width / 2)
                y0 = r.y0 + row * (r.height / 5)
                y1 = r.y0 + (row + 1) * (r.height / 5)
                draws.append({'rect': fitz.Rect(x0, y0, x1, y1)})
        # draws saiki isine dict palsu, tapi rect-e wes bener

    # 2. AMBIL KABEH TEKS NENG HALAMAN IKI
    dct = page.get_text("dict")
    texts = []
    for b in dct["blocks"]:
        if b["type"] == 0:  # 0 = teks, 1 = gambar
            for line in b["lines"]:
                for span in line["spans"]:
                    texts.append((span["bbox"], span["text"]))

    # 3. POTONG PER KARTU
    for d in draws:
        rect = d['rect']

        # Golek teks sing posisine neng njero kotak iki
        # Teks pertama = jeneng, teks kedua = divisi (TOV / COMPUTA / liyo)
        inside = []
        for bbox, txt in texts:
            # Cek nek bbox teks neng njero rect (+ toleransi 2 poin)
            if bbox[0] >= rect.x0 - 2 and bbox[1] >= rect.y0 - 2 \
               and bbox[2] <= rect.x1 + 2 and bbox[3] <= rect.y1 + 2:
                inside.append(txt)

        nama = inside[0] if len(inside) > 0 else "UNKNOWN"
        # divisi = inside[1] if len(inside) > 1 else ""

        total_kartu += 1
        nama_bersih = bersihkan_nama(nama)
        out_path = os.path.join(OUTPUT_DIR, f"kartu_{total_kartu:03d}_{nama_bersih}.jpg")

        # Kasih padding 2 poin ben garis putus-putus-e ora kepotong
        clip = fitz.Rect(rect.x0 - 2, rect.y0 - 2, rect.x1 + 2, rect.y1 + 2)

        # Render mung area clip tok, dadi 1 kartu = 1 JPG
        pix = page.get_pixmap(dpi=DPI, clip=clip)
        pix.save(out_path)
        print(f"{total_kartu:03d} | {nama} -> {out_path}")

print(f"\nSELESAI! Total {total_kartu} kartu neng folder '{OUTPUT_DIR}'")
