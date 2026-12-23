import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/presentation/widgets/pin_verification_dialog.dart';

class ClearAllDialog {
  final VoidCallback onConfirmed;

  ClearAllDialog({required this.onConfirmed});

  Future<void> _show(BuildContext context, WidgetRef ref) async {
    final pinOk = await showDialog<bool>(
      context: context,
      builder: (context) => const PinVerificationDialog(),
    );

    if (pinOk != true || !context.mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text(AppStrings.clearAllTitle),
        content: const Text(AppStrings.clearAllMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text(AppStrings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text(AppStrings.clearAllConfirmLabel),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final repo = ref.read(guestRepositoryProvider);
      await repo.deleteAll();
      ref.invalidateGuestLists();
      onConfirmed();
    }
  }

  static void show(
    BuildContext context,
    WidgetRef ref,
    VoidCallback onConfirmed,
  ) {
    ClearAllDialog(onConfirmed: onConfirmed)._show(context, ref);
  }
}
