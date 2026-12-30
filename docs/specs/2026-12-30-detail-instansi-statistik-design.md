# Detail Tamu per Instansi pada Statistik Kehadiran — Desain

Tanggal: 2026-12-30

## Intent & kenapa

Di layar Statistik Kehadiran, bagian "Statistik per Instansi" hanya menampilkan
angka `Total / Hadir / Tidak` dan persentase. Panitia perlu mengetahui **siapa
saja** tamu dari tiap instansi yang sudah hadir dan yang belum, tanpa keluar dari
layar statistik.

## Goals

- Tap satu baris instansi membuka bottom sheet berisi daftar tamu **Hadir** dan
  **Tidak Hadir** untuk instansi tersebut.
- Tiap tamu menampilkan **nama** dan **no. meja** (bila ada).
- Detail bersifat baca saja, ringkas, dan mengikuti gaya bottom sheet aplikasi.

## Non-goals

- Ekspor detail per instansi.
- Pencarian di dalam detail.
- Mengubah cara pengelompokan atau angka statistik yang sudah ada.

## Pendekatan

Dipilih **A: tap baris → bottom sheet** (alternatif inline expand ditolak karena
kartu jadi panjang dan mengganggu saat banyak instansi).

## Rancangan

### Data

- Tambah method repository `getGuestsByInstansi(String instansi)`:
  - `instansi == "Tanpa Instansi"` → cocokkan baris dengan `instansi` null/kosong
    (sama seperti pengelompokan di `getStatsByInstansi`).
  - lainnya → cocokkan `instansi` case-insensitive persis (selaras dengan
    `instansiFilter`).
  - Hasil diurutkan: nama A→Z.
- Tambah provider `instansiGuestsProvider = FutureProvider.family<List<GuestModel>, String>`
  yang memanggil method di atas.

### UI (`stats_screen.dart`)

- Baris instansi di dalam kartu "Statistik per Instansi" dibungkus `InkWell`, tap
  memanggil `showModalBottomSheet`.
- Isi bottom sheet:
  - Judul: nama instansi.
  - Bagian **Hadir (n)**: daftar nama + no. meja; `kosong` → "Belum ada yang hadir".
  - Bagian **Tidak Hadir (n)**: daftar nama + no. meja; `kosong` → "Semua sudah hadir".
  - Memakai provider detail (loading/error state sederhana) dan dapat di-scroll.

### Tes

- Repository: `getGuestsByInstansi` mengembalikan tamu yang benar untuk instansi
  biasa, case-insensitive, dan kelompok "Tanpa Instansi".
- Widget: tap baris instansi membuka bottom sheet dan menampilkan nama tamu hadir
  dan tidak hadir.

## Keputusan builder

- Info tamu: **nama + no. meja** (no. meja disembunyikan bila kosong).
- Detail **baca saja** (tanpa ekspor/cari).
