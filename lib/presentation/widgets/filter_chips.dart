import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/providers.dart';

class _FilterChip extends StatelessWidget {
  const _FilterChip({required this.label, required this.onDeleted});

  final String label;
  final VoidCallback onDeleted;

  @override
  Widget build(BuildContext context) {
    return InputChip(
      label: Text(label),
      onDeleted: onDeleted,
      deleteIcon: const Icon(Icons.close, size: 16),
      visualDensity: VisualDensity.compact,
    );
  }
}

class FilterChips extends ConsumerWidget {
  const FilterChips({super.key, required this.params});

  final FilterParams params;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chips = <Widget>[];

    if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
      chips.add(
        _FilterChip(
          label: 'Cari: ${params.searchQuery}',
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              searchQuery: null,
            );
          },
        ),
      );
    }

    if (params.kehadiranFilter != null) {
      chips.add(
        _FilterChip(
          label: params.kehadiranFilter!
              ? AppStrings.filterHadir
              : AppStrings.filterTidakHadir,
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              kehadiranFilter: null,
            );
          },
        ),
      );
    }

    if (params.noMejaFilter != null) {
      chips.add(
        _FilterChip(
          label: params.noMejaFilter!
              ? AppStrings.filterHasMeja
              : AppStrings.filterNoMeja,
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              noMejaFilter: null,
            );
          },
        ),
      );
    }

    if (params.instansiFilter != null && params.instansiFilter!.isNotEmpty) {
      chips.add(
        _FilterChip(
          label: 'Instansi: ${params.instansiFilter}',
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              instansiFilter: null,
            );
          },
        ),
      );
    }

    if (params.dateRangeStart != null || params.dateRangeEnd != null) {
      String label = 'Tanggal';
      if (params.dateRangeStart != null && params.dateRangeEnd != null) {
        label +=
            ': ${params.dateRangeStart!.day}/${params.dateRangeStart!.month} - ${params.dateRangeEnd!.day}/${params.dateRangeEnd!.month}';
      } else if (params.dateRangeStart != null) {
        label +=
            ': dari ${params.dateRangeStart!.day}/${params.dateRangeStart!.month}';
      } else if (params.dateRangeEnd != null) {
        label +=
            ': sampai ${params.dateRangeEnd!.day}/${params.dateRangeEnd!.month}';
      }
      chips.add(
        _FilterChip(
          label: label,
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              dateRangeStart: null,
              dateRangeEnd: null,
            );
          },
        ),
      );
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: chips
            .map(
              (c) =>
                  Padding(padding: const EdgeInsets.only(right: 8), child: c),
            )
            .toList(),
      ),
    );
  }
}
