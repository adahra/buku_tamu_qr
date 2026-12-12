class FormValidator {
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
    if (value == null || value.trim().isEmpty) {
      return null; // Optional
    }
    if (int.tryParse(value.trim()) == null) {
      return 'Nomor meja harus berupa angka';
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
