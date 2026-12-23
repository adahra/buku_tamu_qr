import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/qr_payload.dart';
import 'package:hadir/presentation/widgets/form_kehadiran_dropdown.dart';
import 'package:hadir/presentation/widgets/form_save_button.dart';
import 'package:hadir/presentation/widgets/form_text_fields.dart';

class FormScreen extends ConsumerStatefulWidget {
  final QrPayload? qrPayload;
  final bool kioskMode;

  const FormScreen({super.key, this.qrPayload, this.kioskMode = false});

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
      _kehadiran = widget.qrPayload!.kehadiran;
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

    if (!mounted) return;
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
      ref.invalidateGuestLists();

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.isDuplicate
                ? '${AppStrings.recheckinSuccess}${result.guest.nama}'
                : (widget.kioskMode
                      ? AppStrings.kioskSaveSuccess
                      : AppStrings.saveSuccess),
          ),
          backgroundColor: result.isDuplicate ? Colors.orange : Colors.green,
        ),
      );
      if (widget.kioskMode) {
        context.pop();
      } else {
        context.go('/');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${AppStrings.saveError}$e'),
          backgroundColor: Colors.red,
        ),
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
            title: const Text(AppStrings.formTitle),
            centerTitle: true,
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FormTextFields(
                    namaController: _namaController,
                    instansiController: _instansiController,
                    noMejaController: _noMejaController,
                  ),
                  const SizedBox(height: 16),
                  FormKehadiranDropdown(
                    value: _kehadiran,
                    onChanged: (value) => setState(() => _kehadiran = value),
                  ),
                  const SizedBox(height: 24),
                  FormSaveButton(isSaving: _isSaving, onPressed: _save),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
