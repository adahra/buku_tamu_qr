import 'package:flutter_test/flutter_test.dart';
import 'package:hadir/domain/models/custom_field_config.dart';

void main() {
  group('CustomFieldConfig', () {
    const config = CustomFieldConfig(
      key: 'noHp',
      label: 'No HP',
      type: CustomFieldType.text,
      required: true,
      options: [],
    );

    test('toJson menyimpan semua field', () {
      expect(config.toJson(), {
        'key': 'noHp',
        'label': 'No HP',
        'type': CustomFieldType.text.index,
        'required': true,
        'options': <String>[],
      });
    });

    test('fromJson roundtrip', () {
      final json = {
        'key': 'jenisKelamin',
        'label': 'Jenis Kelamin',
        'type': CustomFieldType.select.index,
        'required': false,
        'options': ['Laki-laki', 'Perempuan'],
      };
      final parsed = CustomFieldConfig.fromJson(json);
      expect(parsed.key, 'jenisKelamin');
      expect(parsed.label, 'Jenis Kelamin');
      expect(parsed.type, CustomFieldType.select);
      expect(parsed.required, false);
      expect(parsed.options, ['Laki-laki', 'Perempuan']);
    });

    test('fromJson clamp type index di luar range', () {
      final parsed = CustomFieldConfig.fromJson({
        'key': 'x',
        'label': 'X',
        'type': 999,
      });
      expect(parsed.type, CustomFieldType.values.last);
    });

    test('label menurut tipe', () {
      expect(CustomFieldType.email.label, 'Email');
      expect(CustomFieldType.boolean.label, 'Ya/Tidak');
    });

    test('equality: sama jika semua field sama', () {
      const a = CustomFieldConfig(
        key: 'k1',
        label: 'L1',
        type: CustomFieldType.date,
      );
      const b = CustomFieldConfig(
        key: 'k1',
        label: 'L1',
        type: CustomFieldType.date,
      );
      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('equality: beda jika key atau options beda', () {
      const a = CustomFieldConfig(
        key: 'a',
        label: 'L',
        type: CustomFieldType.text,
      );
      const b = CustomFieldConfig(
        key: 'b',
        label: 'L',
        type: CustomFieldType.text,
      );
      expect(a != b, true);

      const c = CustomFieldConfig(
        key: 'k',
        label: 'L',
        type: CustomFieldType.text,
        options: ['x'],
      );
      const d = CustomFieldConfig(
        key: 'k',
        label: 'L',
        type: CustomFieldType.text,
        options: ['y'],
      );
      expect(c != d, true);
    });

    test('copyWith mengganti field yang ditentukan', () {
      final updated = config.copyWith(required: false, label: 'No Telp');
      expect(updated.key, 'noHp');
      expect(updated.label, 'No Telp');
      expect(updated.required, false);
      expect(updated.type, CustomFieldType.text);
    });
  });
}
