import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/providers.dart';

/// Dialog untuk memverifikasi PIN sebelum aksi destruktif (hapus semua / hapus tamu).
class PinVerificationDialog extends ConsumerStatefulWidget {
  const PinVerificationDialog({super.key});

  @override
  ConsumerState<PinVerificationDialog> createState() =>
      _PinVerificationDialogState();
}

class _PinVerificationDialogState extends ConsumerState<PinVerificationDialog> {
  final _controller = TextEditingController();
  bool _obscure = true;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _verify(BuildContext context) async {
    final pin = _controller.text;
    final ok = ref.read(pinProvider.notifier).verifyPin(pin);
    if (ok) {
      if (!context.mounted) return;
      Navigator.pop(context, true);
    } else {
      setState(() => _error = 'PIN salah');
      _controller.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Verifikasi PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            keyboardType: TextInputType.number,
            maxLength: 6,
            decoration: InputDecoration(
              labelText: 'PIN',
              suffixIcon: IconButton(
                icon: Icon(_obscure ? Icons.visibility : Icons.visibility_off),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            autofocus: true,
            onSubmitted: (_) => _verify(context),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () => _verify(context),
          child: const Text('Lanjut'),
        ),
      ],
    );
  }
}
