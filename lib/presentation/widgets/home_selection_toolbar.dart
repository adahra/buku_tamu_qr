import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class HomeSelectionToolbar extends ConsumerWidget {
  final Set<int> selectedIds;
  final VoidCallback onExitSelection;
  final VoidCallback onSelectAll;
  final VoidCallback onMarkHadir;
  final VoidCallback onExport;
  final VoidCallback onDelete;

  const HomeSelectionToolbar({
    super.key,
    required this.selectedIds,
    required this.onExitSelection,
    required this.onSelectAll,
    required this.onMarkHadir,
    required this.onExport,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.select_all),
          tooltip: 'Pilih Semua',
          onPressed: onSelectAll,
        ),
        IconButton(
          icon: const Icon(Icons.done),
          tooltip: 'Tandai Hadir',
          onPressed: onMarkHadir,
        ),
        IconButton(
          icon: const Icon(Icons.ios_share),
          tooltip: 'Ekspor Terpilih',
          onPressed: onExport,
        ),
        IconButton(
          icon: const Icon(Icons.delete),
          tooltip: 'Hapus Terpilih',
          onPressed: onDelete,
        ),
        IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Batal',
          onPressed: onExitSelection,
        ),
      ],
    );
  }
}

class HomeNormalToolbar extends ConsumerWidget {
  final VoidCallback onKiosk;
  final VoidCallback onSort;
  final VoidCallback onFilter;
  final VoidCallback onExportFiltered;
  final VoidCallback onClearAll;

  const HomeNormalToolbar({
    super.key,
    required this.onKiosk,
    required this.onSort,
    required this.onFilter,
    required this.onExportFiltered,
    required this.onClearAll,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          icon: const Icon(Icons.desktop_windows_outlined),
          tooltip: 'Mode Kiosk',
          onPressed: onKiosk,
        ),
        IconButton(
          icon: const Icon(Icons.sort),
          onPressed: onSort,
          tooltip: 'Urutkan',
        ),
        IconButton(
          icon: const Icon(Icons.filter_list),
          onPressed: onFilter,
          tooltip: 'Filter',
        ),
        PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'clear') onClearAll();
            if (value == 'export-filtered') onExportFiltered();
          },
          itemBuilder: (context) => [
            const PopupMenuItem(
              value: 'export-filtered',
              child: Row(
                children: [
                  Icon(Icons.ios_share, size: 20),
                  SizedBox(width: 8),
                  Text('Ekspor CSV (Filter)'),
                ],
              ),
            ),
            const PopupMenuItem(
              value: 'clear',
              child: Row(
                children: [
                  Icon(Icons.delete_outline, color: Colors.red, size: 20),
                  SizedBox(width: 8),
                  Text('Kosongkan Semua', style: TextStyle(color: Colors.red)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
