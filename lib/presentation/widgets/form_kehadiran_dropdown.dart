import 'package:material_ui/material_ui.dart';

class FormKehadiranDropdown extends StatelessWidget {
  const FormKehadiranDropdown({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool? value;
  final void Function(bool?) onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<bool>(
      initialValue: value,
      decoration: const InputDecoration(
        labelText: 'Kehadiran *',
        hintText: 'Pilih kehadiran',
        prefixIcon: Icon(Icons.event_available),
      ),
      items: const [
        DropdownMenuItem(value: true, child: Text('Ya')),
        DropdownMenuItem(value: false, child: Text('Tidak')),
      ],
      onChanged: onChanged,
      validator: (value) {
        if (value == null) {
          return 'Kehadiran wajib dipilih';
        }
        return null;
      },
    );
  }
}
