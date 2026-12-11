# Skill Mining Backlog (draft)

- **Tanggal**: 2026-12-10
- **Status**: Draft — belum dibuat menjadi skill aktif
- **Sumber bukti**: 2 sesi free-pi proyek `buku_tamu_qr` (102 pesan). Sesi native proyek lain dari scanner dibuang.
- **Metode**: `scan_sessions.py --export` lalu review manual terhadap pesan user asli. Cluster luas (`publish`, `debug`, `frontend`, dll.) ditolak karena didominasi `<system-reminder>` dan blok `<skill>`.

## Catatan bukti
Output scanner bersifat indikatif. Pesan user asli didominasi permintaan pendek berbahasa Indonesia dan jawaban approval ("Opsi A", "Iya", "Ok, lanjut"). Pola "agent menawarkan opsi → user memilih" adalah interaksi, bukan kandidat skill.

---

## Kandidat 1: `flutter-pdf-export-verification`

- **Skor**: 3/5
- **Arah**: Personal (jangan publik dulu)
- **Bukti**: 3 kemunculan dalam satu sesi
  1. "cek hasil ekspor PDF berikut @429-..."
  2. "Untuk kode QR terlalu kecil, buat 3x lebih besar."
  3. "Di hasil generate QR berikut @441-... apa bisa kita tambahkan gambar background sesuai tema?"
- **Trigger**: "cek hasil ekspor PDF", "QR-nya kebaca?", "background tidak muncul di PDF", "QR terlalu kecil"
- **Workflow**:
  1. Cari file PDF, cek `pdfinfo` (halaman, ukuran) dan `pdftotext -layout`.
  2. Render dengan `pdftoppm -png -r 72|200|400`.
  3. Ukur geometri (bbox kartu, ukuran QR) dari piksel dengan Python/PIL.
  4. Decode QR dengan `cv2.QRCodeDetector().detectAndDecodeMulti`.
  5. Bandingkan isi QR dengan kode eksportir (payload, enkripsi, field).
  6. Perbaiki kode, generate ulang, ulangi verifikasi.
- **Bundled resource yang dibutuhkan**: skrip kecil Python untuk ukur + decode (deterministik).
- **Validation prompts**:
  - Direct: "cek hasil ekspor PDF ini"
  - Shorthand: "QR-nya kebaca?"
  - Neighbor (harus senyap): "buka file PDF biasa" / "baca isi dokumen ini"
- **Risiko**: bukti tipis (3 contoh, satu sesi). Belum pantas menjadi skill publik atau aktif.

## Kandidat 2: `split-commits-by-topic`

- **Skor**: 3/5
- **Arah**: Personal
- **Bukti**:
  1. "Pisah per topik" (dua kali dalam sesi ini)
  2. Dua rangkaian commit yang saya pecah manual: docs vs badge vs QR PDF vs ISSUE-008.
- **Trigger**: "pisah per topik", "commit yang ini dulu", "jangan campur"
- **Workflow**:
  1. Kelompokkan file/hunk per topik.
  2. Untuk file yang dipakai beberapa topik: simpan versi final ke `/tmp`.
  3. Kembalikan sementara bagian topik lain di file tersebut.
  4. Commit topik A, jalankan tes.
  5. Pulihkan file final, commit topik B, jalankan tes.
- **Bundled resource**: tidak ada.
- **Validation prompts**:
  - Direct: "pisahkan perubahan jadi 3 commit per topik"
  - Shorthand: "jangan campur"
  - Neighbor (harus senyap): "commit semua perubahan"
- **Risiko**: teknik revert-sementara harus hati-hati agar tidak kehilangan perubahan; selalu verifikasi dengan tes tiap tahap.

---

## Yang sengaja tidak dibuat

| Kandidat | Skor | Alasan |
|---|---|---|
| `repo-docs-reconciliation` (AGENTS.md/README/checkbox) | 2 | Sudah ditangani `init-agents` dan `buat-readme`; sisanya lebih tepat jadi catatan proyek. |
| Loop "opsi A/B/C → lanjut" | 1 | Pola interaksi, bukan workflow yang bisa dipaketkan. |
| `flutter-launch-checklist-execution` | 2 | Terlalu spesifik proyek; `LAUNCH_ISSUES.md` sudah menjadi catatannya. |

## Syarat promosi (backlog → skill)
- Kandidat 1: minimal satu sesi lain yang menunjukkan kebutuhan verifikasi PDF/QR serupa.
- Kandidat 2: satu kasus lagi dengan file yang bertabrakan antar topik, atau permintaan eksplisit dari user.
