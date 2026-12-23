import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

class BadgeLogoPicker extends StatelessWidget {
  const BadgeLogoPicker({
    super.key,
    required this.logoBytes,
    required this.logoName,
    required this.onPickLogo,
    required this.onRemoveLogo,
  });

  final Uint8List? logoBytes;
  final String? logoName;
  final VoidCallback onPickLogo;
  final VoidCallback onRemoveLogo;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outline),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          if (logoBytes != null) ...[
            AspectRatio(
              aspectRatio: 90 / 40,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.memory(logoBytes!, fit: BoxFit.cover),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        icon: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                        onPressed: onRemoveLogo,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text(
                logoName ?? 'Logo dipilih',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
          ] else ...[
            InkWell(
              onTap: onPickLogo,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                height: 100,
                alignment: Alignment.center,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.add_photo_alternate,
                      size: 48,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Pilih Logo Event',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    Text(
                      '(Opsional)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
