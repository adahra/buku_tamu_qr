import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/domain/models/custom_field_config.dart';

/// Layar admin untuk mengelola konfigurasi custom field dinamis.
/// Diakses melalui long-press judul app bar di Beranda (3 kali).
class AdminCustomFieldsScreen extends ConsumerStatefulWidget {
  const AdminCustomFieldsScreen({super.key});

  @override
  ConsumerState<AdminCustomFieldsScreen> createState() =>
      _AdminCustomFieldsScreenState();
}

class _AdminCustomFieldsScreenState
    extends ConsumerState<AdminCustomFieldsScreen> {
  final _keyCtrl = TextEditingController();
  final _labelCtrl = TextEditingController();
  final _optionsCtrl = TextEditingController();
  CustomFieldType _selectedType = CustomFieldType.text;
  bool _required = false;
  int? _editingIndex;

  @override
  void dispose() {
    _keyCtrl.dispose();
    _labelCtrl.dispose();
    _optionsCtrl.dispose();
    super.dispose();
  }

  void _openForm({int? index}) {
    _editingIndex = index;
    _keyCtrl.clear();
    _labelCtrl.clear();
    _optionsCtrl.clear();
    _selectedType = CustomFieldType.text;
    _required = false;
    if (index != null) {
      final c = ref.read(customFieldConfigProvider)[index];
      _keyCtrl.text = c.key;
      _labelCtrl.text = c.label;
      _selectedType = c.type;
      _required = c.required;
      if (c.options.isNotEmpty) {
        _optionsCtrl.text = c.options.join(', ');
      }
    }
    showDialog(
      context: context,
      builder: (_) => _FieldFormDialog(
        keyCtrl: _keyCtrl,
        labelCtrl: _labelCtrl,
        optionsCtrl: _optionsCtrl,
        type: _selectedType,
        required: _required,
        isEditing: index != null,
        onTypeChanged: (t) => setState(() => _selectedType = t),
        onRequiredChanged: (v) => setState(() => _required = v ?? false),
        onSave: (key, label, type, required, options) {
          final config = CustomFieldConfig(
            key: key,
            label: label,
            type: type,
            required: required,
            options: options,
          );
          if (index == null) {
            ref.read(customFieldConfigProvider.notifier).add(config);
          } else {
            ref.read(customFieldConfigProvider.notifier).update(index, config);
          }
          context.pop();
        },
      ),
    );
  }

  void _hapus(int index) {
    ref.read(customFieldConfigProvider.notifier).remove(index);
  }

  @override
  Widget build(BuildContext context) {
    final configs = ref.watch(customFieldConfigProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppStrings.adminCustomFieldsTitle),
        centerTitle: true,
      ),
      body: configs.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.tune,
                    size: 64,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    AppStrings.adminCustomFieldsEmpty,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.tonal(
                    onPressed: () => _openForm(),
                    child: const Text(AppStrings.adminCustomFieldsAdd),
                  ),
                ],
              ),
            )
          : ReorderableListView.builder(
              itemCount: configs.length,
              onReorder: (oldIndex, newIndex) {
                ref
                    .read(customFieldConfigProvider.notifier)
                    .reorder(oldIndex, newIndex);
              },
              itemBuilder: (context, index) {
                final c = configs[index];
                return ListTile(
                  key: ValueKey(c.key),
                  title: Text(
                    c.label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  subtitle: Text(
                    '${c.type.label}${c.required ? ' • wajib' : ''}'
                    '${c.options.isNotEmpty ? ' | ${c.options.join(", ")}' : ''}',
                  ),
                  leading: Icon(Icons.label_outline),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => _openForm(index: index),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _hapus(index),
                      ),
                    ],
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _openForm(),
        child: const Icon(Icons.add),
      ),
    );
  }
}

/// Dialog tambah/edit custom field.
class _FieldFormDialog extends ConsumerWidget {
  const _FieldFormDialog({
    required this.keyCtrl,
    required this.labelCtrl,
    required this.optionsCtrl,
    required this.type,
    required this.required,
    required this.isEditing,
    required this.onTypeChanged,
    required this.onRequiredChanged,
    required this.onSave,
  });

  final TextEditingController keyCtrl;
  final TextEditingController labelCtrl;
  final TextEditingController optionsCtrl;
  final CustomFieldType type;
  final bool required;
  final bool isEditing;
  final ValueChanged<CustomFieldType> onTypeChanged;
  final ValueChanged<bool?> onRequiredChanged;
  final void Function(
    String key,
    String label,
    CustomFieldType type,
    bool required,
    List<String> options,
  ) onSave;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSelect = type == CustomFieldType.select ||
        type == CustomFieldType.multiselect;

    return AlertDialog(
      title: Text(isEditing ? 'Edit Field' : 'Tambah Field'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextFormField(
              controller: keyCtrl,
              decoration: const InputDecoration(
                labelText: 'Key (nama kolom)',
                hintText: 'contoh: noHp',
              ),
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Key wajib diisi';
                final slug = RegExp(r'^[a-z0-9_]+$');
                if (!slug.hasMatch(v.trim())) {
                  return 'Key hanya huruf kecil, angka, underscore';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: labelCtrl,
              decoration: const InputDecoration(
                labelText: 'Label (tampil di form)',
                hintText: 'contoh: No HP',
              ),
              validator: (v) =>
                  v == null || v.trim().isEmpty ? 'Label wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<CustomFieldType>(
              value: type,
              items: CustomFieldType.values.map((t) {
                return DropdownMenuItem(
                  value: t,
                  child: Text(t.label),
                );
              }).toList(),
              onChanged: (v) => onTypeChanged(v ?? CustomFieldType.text),
              decoration: const InputDecoration(labelText: 'Tipe field'),
            ),
            const SizedBox(height: 12),
            SwitchListTile(
              title: const Text('Wajib diisi'),
              value: required,
              onChanged: onRequiredChanged,
              controlAffinity: ListTileControlAffinity.leading,
              dense: true,
            ),
            if (isSelect) ...[
              const SizedBox(height: 12),
              TextFormField(
                controller: optionsCtrl,
                decoration: const InputDecoration(
                  labelText: 'Opsi (pisah koma)',
                  hintText: 'contoh: VIP, Reguler, Staff',
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => context.pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: () {
            final key = keyCtrl.text.trim();
            final label = labelCtrl.text.trim();
            if (key.isEmpty || label.isEmpty) return;
            final options = isSelect
                ? optionsCtrl.text
                    .split(',')
                    .map((e) => e.trim())
                    .where((e) => e.isNotEmpty)
                    .toList()
                : const <String>[];
            onSave(key, label, type, required, options);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
