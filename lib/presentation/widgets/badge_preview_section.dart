import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/badge_preview.dart';

class BadgePreviewSection extends StatelessWidget {
  const BadgePreviewSection({
    super.key,
    required this.config,
    required this.logoBytes,
    required this.guestsAsync,
    required this.maxWidth,
    required this.isTwoPane,
  });

  final BadgeConfig config;
  final Uint8List? logoBytes;
  final AsyncValue<List<GuestModel>> guestsAsync;
  final double maxWidth;
  final bool isTwoPane;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(isTwoPane ? 24 : 16),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            children: [
              RepaintBoundary(
                key: GlobalKey(),
                child: BadgePreview(
                  guest: GuestModel(
                    id: 0,
                    qrPayload: '{"id":"preview","nama":"Nama Tamu","instansi":"Instansi Contoh","noMeja":"A1"}',
                    nama: 'Nama Tamu',
                    instansi: 'Instansi Contoh',
                    noMeja: 'A1',
                    scannedAt: DateTime.now(),
                    createdAt: DateTime.now(),
                  ),
                  config: config,
                  scale: isTwoPane ? 1.0 : 2.0,
                  showBorder: true,
                ),
              ),
              const SizedBox(height: 16),
              guestsAsync.when(
                data: (guests) => Text(
                  '${guests.length} tamu akan dicetak',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                loading: () => const SizedBox.shrink(),
                error: (_, _) => const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
