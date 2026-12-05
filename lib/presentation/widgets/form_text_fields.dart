import 'package:flutter/material.dart';

class FormTextFields extends StatelessWidget {
  const FormTextFields({
    super.key,
    required this.namaController,
    required this.instansiController,
    required this.noMejaController,
  });

  final TextEditingController namaController;
  final TextEditingController instansiController;
  final TextEditingController noMejaController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextFormField(
          controller: namaController,
          decoration: const InputDecoration(
            labelText: 'Nama *',
            hintText: 'Masukkan nama lengkap',
            prefixIcon: Icon(Icons.person),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return 'Nama wajib diisi';
            }
            if (value.trim().length < 2) {
              return 'Nama minimal 2 karakter';
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: instansiController,
          decoration: const InputDecoration(
            labelText: 'Instansi',
            hintText: 'Masukkan nama instansi (opsional)',
            prefixIcon: Icon(Icons.business),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: noMejaController,
          decoration: const InputDecoration(
            labelText: 'No. Meja',
            hintText: 'Masukkan nomor meja (opsional)',
            prefixIcon: Icon(Icons.table_restaurant),
          ),
          keyboardType: TextInputType.text,
        ),
      ],
    );
  }
}
