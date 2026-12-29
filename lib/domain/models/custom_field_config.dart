import 'dart:convert';

/// Konfigurasi satu custom field dinamis yang diatur admin.
/// Disimpan di AppSettings sebagai JSON list.
enum CustomFieldType {
  text,
  email,
  number,
  select,
  multiselect,
  date,
  boolean,
}

extension CustomFieldTypeName on CustomFieldType {
  String get label => switch (this) {
    CustomFieldType.text => 'Teks',
    CustomFieldType.email => 'Email',
    CustomFieldType.number => 'Angka',
    CustomFieldType.select => 'Pilihan Tunggal',
    CustomFieldType.multiselect => 'Pilihan Ganda',
    CustomFieldType.date => 'Tanggal',
    CustomFieldType.boolean => 'Ya/Tidak',
  };
}

class CustomFieldConfig {
  final String key;
  final String label;
  final CustomFieldType type;
  final bool required;
  final List<String> options; // untuk select/multiselect

  const CustomFieldConfig({
    required this.key,
    required this.label,
    required this.type,
    this.required = false,
    this.options = const [],
  });

  Map<String, dynamic> toJson() => {
        'key': key,
        'label': label,
        'type': type.index,
        'required': required,
        'options': options,
      };

  factory CustomFieldConfig.fromJson(Map<String, dynamic> json) {
    final typeIndex = (json['type'] as int?) ?? 0;
    return CustomFieldConfig(
      key: (json['key'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      type: (typeIndex >= 0 && typeIndex < CustomFieldType.values.length)
          ? CustomFieldType.values[typeIndex]
          : CustomFieldType.values.last,
      required: (json['required'] as bool?) ?? false,
      options: (json['options'] as List<dynamic>?)
          ?.whereType<String>()
          .toList() ??
          const [],
    );
  }

  CustomFieldConfig copyWith({
    String? key,
    String? label,
    CustomFieldType? type,
    bool? required,
    List<String>? options,
  }) {
    return CustomFieldConfig(
      key: key ?? this.key,
      label: label ?? this.label,
      type: type ?? this.type,
      required: required ?? this.required,
      options: options ?? List<String>.from(this.options),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is CustomFieldConfig &&
          runtimeType == other.runtimeType &&
          key == other.key &&
          label == other.label &&
          type == other.type &&
          required == other.required &&
          _listEquals(options, other.options);

  @override
  int get hashCode => Object.hash(
    key,
    label,
    type,
    required,
    _listHash(options),
  );

  @override
  String toString() =>
      'CustomFieldConfig(key: $key, label: $label, type: $type, required: $required, options: $options)';

  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  int _listHash(List<String> list) {
    int hash = 0;
    for (final e in list) {
      hash = (hash * 31) ^ e.hashCode;
    }
    return hash;
  }
}
