# Plan: perbaiki-deteksi-scan-qr

## Masalah
Saat scan QR, kode sering sulit terdeteksi bahkan kamera menampilkannya dengan jelas.

## Akar masalah
Di keempat layar scanner (`scan_screen`, `checkin_screen`, `kiosk_screen`, `sync_screen`), `scanWindow` diatur ke persegi tengah berukuran `size.width * 0.7`. MobileScanner hanya memproses QR yang berada di dalam `scanWindow`. QR yang terlihat jelas di pratinjau kamera tapi berada di luar persegi tengah (tepi layar) tidak akan pernah terdeteksi. Ini cocok dengan keluhan "terlihat jelas tapi sulit dicoret".

Penyebab pendukung kecil: `DetectionSpeed.noDuplicates` (mengagresif memangkas deteksi berulang) dan torch default mati (kontras rendah di tempat gelap masih terlihat jelas untuk mata tapi sulit untuk kamera tanpa flash).

## Pendekatan
Ubah `scanWindow` di keempat layar scanner agar mencakup seluruh bounds pratinjau kamera (`Rect.fromLTWH(0, 0, size.width, size.height)`), sehingga mana pun QR yang terlihat akan diproses. Pertahankan overlay sebagai panduan visual tetapi tidak lagi membatasi area deteksi.

File yang diubah:
- lib/presentation/screens/scan_screen.dart (build, hitung scanRect)
- lib/presentation/screens/checkin_screen.dart (build, hitung scanRect)
- lib/presentation/screens/kiosk_screen.dart (build, hitung scanRect)
- lib/presentation/screens/sync_screen.dart (build, hitung scanRect)

Setiap edit: ganti perhitungan `scanAreaSize = size.width * 0.7` + `Rect.fromLTWH(left, top, ...)` dengan `Rect.fromLTWH(0, 0, size.width, size.height)`. Tidak ada simbol baru. Tidak ada pemanggilan yang berubah. Overlay `_ScanOverlay(scanRect: scanRect)` tetap dipakai dengan scanRect bounds penuh agar deteksi konsisten dengan area yang diturunkan overlay (tanpa lubang deteksi yang menyesatkan).

Tidak ada relasi dengan `QrPayload`, enkripsi, atau repository — hanya batas deteksi kamera.

## Verifikasi
- `flutter analyze` → 0 issues.
- `flutter test` → semua tes lolos (335 tes).
- Uji manual: pasang QR di posisi tepi layar (kiri/kanan/atas/bawah) saat kamera menampilkannya jelas → harus terdeteksi dan membuka form / check-in.
- Uji manual: QR di tengah layar tetap terdeteksi (tidak regresi).

## Asumsi & kontingensi
- Jika full-bounds scanWindow membuat deteksi terlalu lambat / banyak false positive pada perangkat rendah, pertahankan `DetectionSpeed.noDuplicates` dan lebarin scanWindow secara progresif (0.85 → 1.0) bukan full seketika.
