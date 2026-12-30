// Centralized UI strings for Hadir app.
// Replace hardcoded strings with these constants for consistency and easier maintenance.

class AppStrings {
  // General
  static const appName = 'Hadir';
  static const ok = 'OK';
  static const cancel = 'Batal';
  static const save = 'Simpan';
  static const delete = 'Hapus';
  static const edit = 'Edit';
  static const close = 'Tutup';
  static const loading = 'Memuat...';
  static const error = 'Error';
  static const success = 'Berhasil';
  static const warning = 'Peringatan';
  static const confirm = 'Konfirmasi';

  // Navigation / Tabs
  static const tabGuests = 'Tamu';
  static const tabStats = 'Statistik';
  static const tabMore = 'Lainnya';

  // Home Screen
  static const noGuests = 'Belum ada tamu terdaftar';
  static const tapToAddGuest = 'Tekan tombol scan untuk menambah tamu';
  static const allGuests = 'Semua';
  static const filterHadir = 'Hadir';
  static const filterTidakHadir = 'Tidak Hadir';
  static const filterHasMeja = 'Punya Meja';
  static const filterNoMeja = 'Tanpa Meja';
  static const sortAsc = 'A→Z';
  static const sortDesc = 'Z→A';
  static const clearAllTitle = 'Kosongkan Semua Data?';
  static const clearAllConfirmLabel = 'Hapus Semua';
  static const clearAllMessage =
      'Tindakan ini akan menghapus SEMUA data tamu dan tidak dapat dibatalkan.';
  static const clearAllDeleted = 'Semua data tamu telah dihapus';
  static const pullToRefresh = 'Tarik untuk refresh';
  static const guestCount = 'Tamu: ';

  // Form Screen
  static const formTitle = 'Form Registrasi';
  static const labelNama = 'Nama *';
  static const hintNama = 'Masukkan nama lengkap';
  static const labelInstansi = 'Instansi';
  static const hintInstansi = 'Masukkan nama instansi (opsional)';
  static const labelNoMeja = 'No. Meja';
  static const hintNoMeja = 'Masukkan nomor meja (opsional)';
  static const labelKehadiran = 'Kehadiran';
  static const optionHadir = 'Ya';
  static const optionTidakHadir = 'Tidak';
  static const validateNamaRequired = 'Nama wajib diisi';
  static const validateNamaMin = 'Nama minimal 2 karakter';
  static const validateKehadiranRequired = 'Kehadiran wajib dipilih';
  static const saveSuccess = 'Tamu berhasil disimpan';
  static const recheckinSuccess = 'Re-check-in: ';
  static const kioskSaveSuccess =
      'Tamu berhasil disimpan — siap scan berikutnya';
  static const kioskRecheckin = 'Re-check-in: ';
  static const saveError = 'Error: ';

  // Scan / Kiosk
  static const scanTitle = 'Scan QR Code';
  static const kioskTitle = 'Mode Kiosk - Scan Mandiri';
  static const cameraPermissionDenied =
      'Izin kamera ditolak. Aktifkan di pengaturan.';

  // Import Screen
  static const importTitle = 'Import CSV QR Code';
  static const downloadTemplate = 'Download Template';
  static const pickCsv = 'Pilih File CSV';
  static const parsingCsv = 'Memproses CSV...';
  static const csvParsed = 'CSV berhasil diparse: ';
  static const csvError = 'Gagal memproses CSV: ';
  static const duplicateCount = 'Duplikat: ';
  static const importSuccess = 'Berhasil: ';
  static const importFailed = 'Gagal: ';
  static const generateAllQr = 'Generate Semua QR';
  static const exportQrPdf = 'Ekspor QR PDF';
  static const savingAll = 'Menyimpan...';
  static const saveAll = 'Simpan Semua ke Database';
  static const qrPreviewTitle = 'Preview QR Code';
  static const allQrTitle = 'Semua QR Code';

  // Badge Designer
  static const badgeTitle = 'Desain Badge';
  static const badgeExportQr = 'Ekspor QR PDF';
  static const badgeExportBadge = 'Ekspor Badge PDF';
  static const badgeExporting = 'Mengekspor...';
  static const badgeExportSuccess = 'PDF berhasil diekspor';
  static const badgeExportError = 'Gagal ekspor PDF: ';
  static const eventNameLabel = 'Nama Acara';
  static const eventDateLabel = 'Tanggal Acara';
  static const eventLocationLabel = 'Lokasi / Catatan';
  static const qrSizeLabel = 'Ukuran QR';
  static const showNama = 'Tampilkan Nama';
  static const showInstansi = 'Tampilkan Instansi';
  static const showNoMeja = 'Tampilkan No. Meja';
  static const showKehadiran = 'Tampilkan Kehadiran';
  static const logoLabel = 'Logo Acara';
  static const selectLogo = 'Pilih Logo';
  static const removeLogo = 'Hapus Logo';
  static const backgroundLabel = 'Background';
  static const selectBackground = 'Pilih Background';
  static const removeBackground = 'Hapus Background';
  static const qrColorLabel = 'Warna QR';
  static const textColorLabel = 'Warna Teks';
  static const primaryColorLabel = 'Warna Primer';
  static const cardColorLabel = 'Warna Kartu';

  // Stats / PDF Export
  static const statsTitle = 'Statistik Kehadiran';
  static const exportStatsPdf = 'Ekspor PDF Statistik';
  static const reportTitle = 'Laporan Kehadiran';
  static const statsByInstansi = 'Statistik per Instansi';
  static const instansi = 'Instansi';
  static const total = 'Total';
  static const hadir = 'Hadir';
  static const tidakHadir = 'Tidak Hadir';
  static const rate = 'Rate (%)';
  static const peakHour = 'Jam Puncak Kedatangan';
  static const timeline = 'Timeline Kedatangan per Jam';
  static const hour = 'Jam';
  static const scanCount = 'Jumlah Scan';

  // Guest Detail
  static const detailTitle = 'Detail Tamu';
  static const qrPayloadLabel = 'Payload QR';
  static const scannedAtLabel = 'Waktu Scan';
  static const createdAtLabel = 'Waktu Terdaftar';

  // PIN
  static const pinTitle = 'Masukkan PIN';
  static const pinChangeTitle = 'Ubah PIN';
  static const pinCurrent = 'PIN Saat Ini';
  static const pinNew = 'PIN Baru (min 6 digit)';
  static const pinConfirm = 'Konfirmasi PIN Baru';
  static const pinChanged = 'PIN berhasil diubah';
  static const pinIncorrect = 'PIN salah';
  static const pinTooShort = 'PIN minimal 6 digit';
  static const pinMismatch = 'PIN baru tidak cocok';

  // Help
  static const helpTitle = 'Bantuan & Feedback';
  static const helpVersion = 'Versi';
  static const helpSendFeedback = 'Kirim Feedback';
  static const helpReportBug = 'Lapor Bug';
  static const helpFeatureRequest = 'Minta Fitur';
  static const helpEmailSubject = '[Hadir] Feedback dari Pengguna';

  // Menu Alat
  static const toolsTitle = 'Alat';
  static const toolsSection = 'Alat & Utilitas';
  static const toolsSubtitle = 'Konversi CSV & ekstrak gambar kartu';
  static const toolsCsvTitle = 'Konversi CSV';
  static const toolsCsvSubtitle = 'Daftar tempat duduk / CSV lain → CSV impor';
  static const toolsPdfTitle = 'Ekstrak Gambar Kartu';
  static const toolsPdfSubtitle = 'Potong PDF kartu menjadi JPG per kartu';

  static const toolsPickFile = 'Pilih Berkas CSV';
  static const toolsReadFailed = 'Gagal membaca berkas';
  static const toolsNoRows = 'Tidak ada baris valid';
  static const toolsNoRowsHint =
      'Tidak ada baris yang bisa dikonversi dari berkas ini';
  static const toolsWriteFailed = 'Gagal menulis berkas';
  static const toolsSaved = 'Berkas disimpan';
  static const toolsFormatSeating = 'Format tempat duduk terdeteksi';
  static const toolsFormatGeneric = 'Format umum — pilih kolom';
  static const toolsPickNamaColumn = 'Pilih kolom nama dulu';
  static const toolsExportShare = 'Ekspor & Bagikan';
  static const toolsSaveToFolder = 'Simpan ke folder';
  static const toolsOpenImport = 'Buka Impor CSV';
  static const toolsRowsFound = ' baris siap diimpor';
  static const toolsCsvShareText = 'CSV impor Hadir';
  static const toolsIdPrefix = 'Prefix ID';

  static const toolsPickPdf = 'Pilih Berkas PDF';
  static const toolsPdfOpenFailed = 'Gagal membuka PDF';
  static const toolsPdfDpi = 'DPI';
  static const toolsPdfRows = 'Baris';
  static const toolsPdfCols = 'Kolom';
  static const toolsPdfPrefix = 'Prefix nama';
  static const toolsPdfPrefixManual = 'Manual';
  static const toolsPdfPrefixAuto = 'Otomatis';
  static const toolsPdfPrefixAutoHint =
      'Nama diambil dari teks pada tiap kartu (butuh teks asli di PDF)';
  static const toolsPdfPrefixMode = 'Sumber nama berkas';
  static const toolsPdfCutAll = 'Potong Semua';
  static const toolsPdfCancel = 'Batal';
  static const toolsPdfShareAll = 'Bagikan semua';
  static const toolsPdfPages = 'halaman';
  static const toolsPdfCards = 'kartu';
  static const toolsPdfSkipped = 'dilewati';
  static const toolsPdfBlankSkipped = 'sel kosong dilewati';
  static const toolsPdfShareText = 'Kartu hasil ekstraksi';
  static const toolsPdfNoCards = 'Belum ada kartu';

  // Backup / Restore
  static const backupTitle = 'Backup & Restore';
  static const restoreTitle = 'Restore Data';
  static const restoreConfirmMessage =
      'Semua data tamu dan pengaturan saat ini akan DIHAPUS lalu diganti isi file backup. Lanjut?';
  static const restoreConfirmLabel = 'Lanjut';
  static const backupSuccess = 'Backup berhasil';
  static const backupError = 'Gagal backup: ';
  static const restoreSuccess = 'Restore berhasil';
  static const restoreError = 'Gagal restore: ';
  static const invalidBackupFile = 'File backup tidak valid';
  static const backupContains = 'Backup berisi: ';
  static const guestsCount = ' tamu, ';
  static const settingsCount = ' pengaturan';

  // Printer / Cetak
  static const printerSection = 'Perangkat';
  static const printerSectionSubtitle = 'Atur printer thermal dan lebar kertas';
  static const printerSettingsTitle = 'Pengaturan Printer';
  static const printerDevicesLabel = 'Printer Terpasang';
  static const printerDeviceEmpty =
      'Belum ada printer Bluetooth yang dipasangkan. Pasangkan printer di '
      'pengaturan Bluetooth Android, lalu muat ulang.';
  static const printerRefresh = 'Muat ulang';
  static const requestPermission = 'Minta izin Bluetooth';

  static const paperWidthLabel = 'Lebar Kertas';
  static const testPrint = 'Cetak Halaman Uji';
  static const printBadge = 'Cetak badge';
  static const printSuccess = 'Badge terkirim ke printer';
  static const printNeedDevice = 'Pilih printer dulu di Pengaturan Printer';
  static const printNoPrinter =
      'Printer belum terhubung. Pasangkan printer Bluetooth lalu pilih di '
      'Pengaturan Printer.';

  // Check-in Cepat
  static const checkinTitle = 'Check-in';
  static const checkinLabel = 'Check-in Cepat';
  static const checkinCounterPrefix = 'Hadir ';
  static const checkinHadir = 'Hadir';
  static const checkinAlready = 'Sudah check-in';
  static const checkinNotFound = 'Tamu tidak ditemukan';
  static const checkinRegister = 'Daftarkan Tamu';
  static const checkinContinue = 'Lanjut Scan';
  static const checkinMejaPrefix = 'Meja ';
  static const checkinStatusSeparator = ' • ';
  static const checkinGuide = 'Arahkan QR code ke area scanning';
  static const checkinPermissionRequired =
      'Izin kamera diperlukan untuk scan QR';
  static const checkinPermissionTitle = 'Izin kamera diperlukan';
  static const checkinRequestPermission = 'Minta Izin Kamera';
  static const checkinInvalidId = 'QR tidak valid: ID kosong';
  static const checkinInvalidFormat = 'QR tidak valid: Format JSON salah';
  static const checkinTorchOn = 'Matikan flash';
  static const checkinTorchOff = 'Nyalakan flash';
  static const checkinSwitchCamera = 'Ganti kamera';

  // Sinkronisasi Data (P2P)
  static const syncTitle = 'Sinkronisasi Data';
  static const syncLabel = 'Sinkronisasi';
  static const syncSubtitle = 'Tukar data tamu antar HP lewat hotspot';
  static const syncHostMode = 'Tuan Rumah';
  static const syncJoinMode = 'Gabung';
  static const syncHostDescription =
      'Jadikan HP ini pusat data. Tunjukkan QR agar HP lain bisa bergabung.';
  static const syncJoinDescription =
      'Scan QR dari HP tuan rumah untuk menukar data tamu.';
  static const syncHostChoose = 'Jadi Tuan Rumah';
  static const syncJoinChoose = 'Mulai Gabung';
  static const syncHostInstructions =
      'Nyalakan hotspot di HP ini, lalu minta HP satunya bergabung ke hotspot tersebut.';
  static const syncHostAddressLabel = 'Alamat untuk HP lain:';
  static const syncStart = 'Mulai';
  static const syncWaiting = 'Menunggu HP lain…';
  static const syncStop = 'Hentikan';
  static const syncScanQr = 'Scan QR Tuan Rumah';
  static const syncResultPrefix = 'Tambah ';
  static const syncResultUpdated = 'Perbarui ';
  static const syncResultUnchanged = 'Tetap ';
  static const syncSummarySeparator = ' · ';
  static const syncHostReminder =
      'Sinkronkan tiap ±15 menit agar data tetap segar.';
  static const syncLastPrefix = 'Sinkron terakhir: ';
  static const syncNever = 'Belum pernah sinkron';
  static const syncStaleSuffix = ' · waktunya sinkron';
  static const syncFailed = 'Sinkronisasi Gagal';
  static const syncTryAgain = 'Coba Lagi';
  static const syncBackToChoice = 'Kembali ke pilihan';

  // Admin Custom Fields
  static const adminCustomFieldsTitle = 'Pengaturan Field Kustom';
  static const adminCustomFieldsEmpty = 'Belum ada field kustom';
  static const adminCustomFieldsAdd = 'Tambah Field';
}
