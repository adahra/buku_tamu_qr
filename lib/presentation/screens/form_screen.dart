import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/qr_payload.dart';

class FormScreen extends ConsumerStatefulWidget {
  final QrPayload? qrPayload;

  const FormScreen({super.key, this.qrPayload});

  @override
  ConsumerState<FormScreen> createState() => _FormScreenState();
}

class _FormScreenState extends ConsumerState<FormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _namaController = TextEditingController();
  final _instansiController = TextEditingController();
  final _noMejaController = TextEditingController();
  bool? _kehadiran; // true=Ya, false=Tidak
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.qrPayload != null) {
      _namaController.text = widget.qrPayload!.nama ?? '';
      _instansiController.text = widget.qrPayload!.instansi ?? '';
      _noMejaController.text = widget.qrPayload!.noMeja ?? '';
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _instansiController.dispose();
    _noMejaController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final payload =
          widget.qrPayload ??
          QrPayload(id: DateTime.now().millisecondsSinceEpoch.toString());

      final result = await ref
          .read(guestRepositoryProvider)
          .upsertFromQr(
            payload.copyWith(
              nama: _namaController.text.trim(),
              instansi: _instansiController.text.trim().isEmpty
                  ? null
                  : _instansiController.text.trim(),
              noMeja: _noMejaController.text.trim().isEmpty
                  ? null
                  : _noMejaController.text.trim(),
              kehadiran: _kehadiran,
            ),
          );
      // Invalidate filtered providers to refresh home screen with current filters
      ref.invalidate(filteredGuestListProvider);
      ref.invalidate(filteredGuestCountProvider);
      ref.invalidate(guestListProvider);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.isDuplicate
                ? 'Re-check-in: ${result.guest.nama}'
                : 'Tamu berhasil disimpan',
          ),
          backgroundColor: result.isDuplicate ? Colors.orange : Colors.green,
        ),
      );
      context.go('/');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxFormWidth),
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Form Registrasi'),
            centerTitle: true,
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _namaController,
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
                    controller: _instansiController,
                    decoration: const InputDecoration(
                      labelText: 'Instansi',
                      hintText: 'Masukkan nama instansi (opsional)',
                      prefixIcon: Icon(Icons.business),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _noMejaController,
                    decoration: const InputDecoration(
                      labelText: 'No. Meja',
                      hintText: 'Masukkan nomor meja (opsional)',
                      prefixIcon: Icon(Icons.table_restaurant),
                    ),
                    keyboardType: TextInputType.text,
                  ),
                  const SizedBox(height: 16),
                  DropdownButtonFormField<bool>(
                    initialValue: _kehadiran,
                    decoration: const InputDecoration(
                      labelText: 'Kehadiran *',
                      hintText: 'Pilih kehadiran',
                      prefixIcon: Icon(Icons.event_available),
                    ),
                    items: const [
                      DropdownMenuItem(value: true, child: Text('Ya')),
                      DropdownMenuItem(value: false, child: Text('Tidak')),
                    ],
                    onChanged: (value) => setState(() => _kehadiran = value),
                    validator: (value) {
                      if (value == null) {
                        return 'Kehadiran wajib dipilih';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save),
                    label: Text(_isSaving ? 'Menyimpan...' : 'Simpan'),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
