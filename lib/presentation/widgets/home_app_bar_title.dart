import 'package:material_ui/material_ui.dart';
import 'package:hadir/core/models/filter_params.dart';

class HomeAppBarTitle extends StatelessWidget {
  const HomeAppBarTitle({super.key, required this.filterParams});

  final FilterParams filterParams;

  @override
  Widget build(BuildContext context) {
    final hasActiveFilter =
        filterParams.searchQuery != null ||
        filterParams.kehadiranFilter != null ||
        filterParams.noMejaFilter != null ||
        filterParams.instansiFilter != null ||
        filterParams.dateRangeStart != null ||
        filterParams.dateRangeEnd != null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            'Registrasi Tamu',
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        if (hasActiveFilter) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              'Filter aktif',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: Theme.of(context).colorScheme.onPrimaryContainer,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
