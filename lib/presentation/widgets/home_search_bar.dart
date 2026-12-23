import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/providers.dart';

class HomeSearchBar extends ConsumerWidget implements PreferredSizeWidget {
  const HomeSearchBar({
    super.key,
    required this.controller,
    required this.filterParams,
  });

  final TextEditingController controller;
  final FilterParams filterParams;

  @override
  Size get preferredSize => const Size.fromHeight(56);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          hintText: 'Cari nama, instansi, meja...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: controller.text.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    controller.clear();
                    ref.read(filterParamsProvider.notifier).state = filterParams
                        .copyWith(searchQuery: '');
                  },
                )
              : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          filled: true,
          fillColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 0,
          ),
        ),
        onChanged: (value) {
          ref.read(filterParamsProvider.notifier).state = filterParams.copyWith(
            searchQuery: value.isEmpty ? null : value,
          );
        },
      ),
    );
  }
}
