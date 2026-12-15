class FormValidator {
  /// Huruf (unicode), angka, spasi, dan pemisah umum: - _ . /
  static final _noMejaPattern = RegExp(r'^[\p{L}\p{N} _./-]+$', unicode: true);

  static String? validateNama(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Nama wajib diisi';
    }
    if (value.trim().length < 2) {
      return 'Nama minimal 2 karakter';
    }
    return null;
  }

  static String? validateNoMeja(String? value) {
    final meja = value?.trim() ?? '';
    if (meja.isEmpty) {
      return null; // Optional
    }
    if (meja.length > 20) {
      return 'Nomor meja maksimal 20 karakter';
    }
    if (!_noMejaPattern.hasMatch(meja)) {
      return 'Nomor meja hanya huruf, angka, spasi, atau - _ . /';
    }
    return null;
  }

  static String? validateKehadiran(bool? value) {
    if (value == null) {
      return 'Kehadiran wajib dipilih';
    }
    return null;
  }
}
