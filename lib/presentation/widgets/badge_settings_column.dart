import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/presentation/widgets/badge_logo_picker.dart';

class BadgeSettingsColumn extends StatelessWidget {
  const BadgeSettingsColumn({
    super.key,
    required this.config,
    required this.onUpdateConfig,
    required this.logoBytes,
    required this.logoName,
    required this.onPickLogo,
    required this.onRemoveLogo,
    required this.onPickBackground,
    required this.onRemoveBackground,
    required this.onPreviewCard,
    this.eventNameController,
  });

  final BadgeConfig config;
  final void Function(BadgeConfig) onUpdateConfig;
  final Uint8List? logoBytes;
  final String? logoName;
  final VoidCallback onPickLogo;
  final VoidCallback onRemoveLogo;
  final VoidCallback onPickBackground;
  final VoidCallback onRemoveBackground;
  final VoidCallback onPreviewCard;
  final TextEditingController? eventNameController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Template Preset',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in BadgePreset.names)
              ActionChip(
                label: Text(name),
                onPressed: () => onUpdateConfig(BadgePreset.fromName(name)),
              ),
          ],
        ),
        const SizedBox(height: 16),

        const Text(
          'Logo Event',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        BadgeLogoPicker(
          logoBytes: logoBytes,
          logoName: logoName,
          onPickLogo: onPickLogo,
          onRemoveLogo: onRemoveLogo,
        ),
        const SizedBox(height: 16),

        const Text(
          'Nama Event',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        TextField(
          controller: eventNameController,
          decoration: const InputDecoration(
            labelText: 'Nama Event',
            hintText: 'Contoh: Seminar Flutter 2024',
            border: OutlineInputBorder(),
          ),
          onChanged: (value) =>
              onUpdateConfig(config.copyWith(eventName: value)),
        ),
        const SizedBox(height: 16),

        const Text(
          'Tampilkan Field',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        _ToggleTile(
          title: 'Logo Event',
          value: config.showLogo,
          onChanged: (v) => onUpdateConfig(config.copyWith(showLogo: v)),
        ),
        _ToggleTile(
          title: 'Nama Tamu',
          value: config.showNama,
          onChanged: (v) => onUpdateConfig(config.copyWith(showNama: v)),
        ),
        _ToggleTile(
          title: 'Instansi',
          value: config.showInstansi,
          onChanged: (v) => onUpdateConfig(config.copyWith(showInstansi: v)),
        ),
        _ToggleTile(
          title: 'Nomor Meja',
          value: config.showNoMeja,
          onChanged: (v) => onUpdateConfig(config.copyWith(showNoMeja: v)),
        ),
        _ToggleTile(
          title: 'QR Code',
          value: config.showQrCode,
          onChanged: (v) => onUpdateConfig(config.copyWith(showQrCode: v)),
        ),
        const SizedBox(height: 16),

        const Text(
          'Ukuran QR Code',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.qrSizePercent,
          min: 0.2,
          max: 0.5,
          divisions: 6,
          label: '${(config.qrSizePercent * 100).round()}%',
          onChanged: (v) => onUpdateConfig(config.copyWith(qrSizePercent: v)),
        ),
        Text(
          '${(config.qrSizePercent * 100).round()}% lebar badge',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 16),

        const Text(
          'Posisi QR Horizontal',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.qrHorizontalPercent,
          min: 0.0,
          max: 1.0,
          divisions: 10,
          label: '${(config.qrHorizontalPercent * 100).round()}%',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(qrHorizontalPercent: v)),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Kiri', style: TextStyle(fontSize: 12)),
            Text('Tengah', style: TextStyle(fontSize: 12)),
            Text('Kanan', style: TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 16),

        const Text(
          'Posisi QR Vertikal',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.qrVerticalPercent,
          min: 0.0,
          max: 1.0,
          divisions: 10,
          label: '${(config.qrVerticalPercent * 100).round()}%',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(qrVerticalPercent: v)),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Atas', style: TextStyle(fontSize: 12)),
            Text('Tengah', style: TextStyle(fontSize: 12)),
            Text('Bawah', style: TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 16),

        const Text(
          'Posisi Nama',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.namaVerticalPercent,
          min: 0.0,
          max: 1.0,
          divisions: 10,
          label: '${(config.namaVerticalPercent * 100).round()}%',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(namaVerticalPercent: v)),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Atas', style: TextStyle(fontSize: 12)),
            Text('Tengah', style: TextStyle(fontSize: 12)),
            Text('Bawah', style: TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 16),

        const Text(
          'Posisi Instansi',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.instansiVerticalPercent,
          min: 0.0,
          max: 1.0,
          divisions: 10,
          label: '${(config.instansiVerticalPercent * 100).round()}%',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(instansiVerticalPercent: v)),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Atas', style: TextStyle(fontSize: 12)),
            Text('Tengah', style: TextStyle(fontSize: 12)),
            Text('Bawah', style: TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 16),

        const Text(
          'Posisi No Meja',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.noMejaVerticalPercent,
          min: 0.0,
          max: 1.0,
          divisions: 10,
          label: '${(config.noMejaVerticalPercent * 100).round()}%',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(noMejaVerticalPercent: v)),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Atas', style: TextStyle(fontSize: 12)),
            Text('Tengah', style: TextStyle(fontSize: 12)),
            Text('Bawah', style: TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 16),

        const Text(
          'Ukuran Font Nama',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.namaFontSize.clamp(6, 28),
          min: 6,
          max: 28,
          divisions: 22,
          label: '${config.namaFontSize.round()} pt',
          onChanged: (v) => onUpdateConfig(config.copyWith(namaFontSize: v)),
        ),
        const SizedBox(height: 16),

        const Text(
          'Ukuran Font Instansi',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.instansiFontSize.clamp(6, 20),
          min: 6,
          max: 20,
          divisions: 14,
          label: '${config.instansiFontSize.round()} pt',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(instansiFontSize: v)),
        ),
        const SizedBox(height: 16),

        const Text(
          'Ukuran Font No Meja',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        Slider(
          value: config.noMejaFontSize.clamp(6, 20),
          min: 6,
          max: 20,
          divisions: 14,
          label: '${config.noMejaFontSize.round()} pt',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(noMejaFontSize: v)),
        ),
        const SizedBox(height: 16),

        const Text(
          'Background Kartu',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final preset in BadgeBackgroundPreset.values)
              ChoiceChip(
                label: Text(preset.label),
                selected:
                    config.backgroundBase64 == null &&
                    config.backgroundPreset == preset,
                onSelected: (_) => onUpdateConfig(
                  config.copyWith(
                    backgroundPreset: preset,
                    backgroundBase64: null,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              onPressed: onPickBackground,
              icon: const Icon(Icons.image_outlined),
              label: const Text('Pilih Gambar'),
            ),
            if (config.backgroundBase64 != null) ...[
              const SizedBox(width: 8),
              TextButton.icon(
                onPressed: onRemoveBackground,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Hapus'),
              ),
            ],
          ],
        ),
        Slider(
          value: config.backgroundOpacity,
          min: 0,
          max: 1,
          divisions: 10,
          label: '${(config.backgroundOpacity * 100).round()}%',
          onChanged: (v) =>
              onUpdateConfig(config.copyWith(backgroundOpacity: v)),
        ),
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Transparan', style: TextStyle(fontSize: 12)),
            Text('Pekat', style: TextStyle(fontSize: 12)),
          ],
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: onPreviewCard,
          icon: const Icon(Icons.preview_outlined),
          label: const Text('Preview Kartu'),
        ),
        const SizedBox(height: 16),

        const Text(
          'Perataan Teks',
          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
        ),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<TextAlign>(
            segments: const [
              ButtonSegment(
                value: TextAlign.left,
                label: Text('Kiri'),
                icon: Icon(Icons.format_align_left),
              ),
              ButtonSegment(
                value: TextAlign.center,
                label: Text('Tengah'),
                icon: Icon(Icons.format_align_center),
              ),
              ButtonSegment(
                value: TextAlign.right,
                label: Text('Kanan'),
                icon: Icon(Icons.format_align_right),
              ),
            ],
            selected: {config.textAlign},
            onSelectionChanged: (v) =>
                onUpdateConfig(config.copyWith(textAlign: v.first)),
          ),
        ),
      ],
    );
  }
}

class _ToggleTile extends StatelessWidget {
  const _ToggleTile({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final void Function(bool) onChanged;

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: Text(title),
      value: value,
      onChanged: onChanged,
      contentPadding: EdgeInsets.zero,
      dense: true,
    );
  }
}
