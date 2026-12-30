import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/domain/models/custom_field_config.dart';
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
  final Map<String, TextEditingController> _customControllers = {};
  Map<String, dynamic>? _existingCustomFields;

  @override
  void initState() {
    super.initState();
    final payload = widget.qrPayload;
    if (payload != null) {
      _namaController.text = payload.nama ?? '';
      _instansiController.text = payload.instansi ?? '';
      _noMejaController.text = payload.noMeja ?? '';
      _kehadiran = payload.kehadiran;
      _existingCustomFields = payload.customFields;
    }
    // Buat controller field kustom di initState, bukan di build, agar
    // lifecycle controller terikat pada State (tidak terakses setelah dispose).
    final configs = ref.read(customFieldConfigProvider);
    for (final c in configs) {
      _customControllers.putIfAbsent(
        c.key,
        () => TextEditingController(
          text: (_existingCustomFields?[c.key]?.toString() ?? ''),
        ),
      );
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    _instansiController.dispose();
    _noMejaController.dispose();
    for (final c in _customControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final configs = ref.read(customFieldConfigProvider);
    final customFields = <String, String>{};
    for (final c in configs) {
      final value = (_customControllers[c.key]?.text ?? '').trim();
      if (c.required && value.isEmpty) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${c.label} wajib diisi'),
            backgroundColor: Colors.red,
          ),
        );
        return;
      }
      if (value.isNotEmpty) customFields[c.key] = value;
    }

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
              customFields: customFields.isEmpty ? null : customFields,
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

  /// Render field kustom berdasarkan konfigurasi admin yang tersedia.
  List<Widget> _buildCustomFields(BuildContext context) {
    final configs = ref.watch(customFieldConfigProvider);
    if (configs.isEmpty) return const [];

    // Controller sudah dibuat di initState; buat controller untuk config baru
    // yang muncul belakangan (mis. admin menambah saat form terbuka) tanpa
    // mengganti yang sudah ada.
    for (final c in configs) {
      _customControllers.putIfAbsent(
        c.key,
        () => TextEditingController(
          text: (_existingCustomFields?[c.key]?.toString() ?? ''),
        ),
      );
    }

    return [
      const SizedBox(height: 16),
      ...configs.expand(
        (c) => [
          TextFormField(
            controller: _customControllers[c.key],
            decoration: InputDecoration(
              labelText: c.label + (c.required ? ' *' : ''),
              hintText: 'Masukkan ${c.label.toLowerCase()}',
            ),
            validator: c.required
                ? (v) => (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null
                : null,
            keyboardType: c.type == CustomFieldType.number
                ? TextInputType.number
                : c.type == CustomFieldType.email
                ? TextInputType.emailAddress
                : TextInputType.text,
          ),
          const SizedBox(height: 12),
        ],
      ),
      const SizedBox(height: 24),
    ];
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
                  // Field kustom yang dikonfigurasi admin.
                  ..._buildCustomFields(context),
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
