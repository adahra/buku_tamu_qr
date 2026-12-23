import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/guest_tile.dart';

class GuestGridView extends ConsumerWidget {
  const GuestGridView({
    super.key,
    required this.visibleGuests,
    required this.countAsync,
    required this.scrollController,
    required this.isDeleting,
    required this.selectionMode,
    required this.selectedIds,
    required this.onGuestTap,
    required this.onGuestLongPress,
    required this.onToggleSelection,
    this.onRefresh,
    this.isLoadingMore = false,
  });

  final List<GuestModel> visibleGuests;
  final AsyncValue<int> countAsync;
  final ScrollController scrollController;
  final Set<int> isDeleting;
  final bool selectionMode;
  final Set<int> selectedIds;
  final void Function(GuestModel) onGuestTap;
  final void Function(GuestModel) onGuestLongPress;
  final void Function(int) onToggleSelection;
  final Future<void> Function()? onRefresh;
  final bool isLoadingMore;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = GridView.builder(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: visibleGuests.length + 1,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 420,
        mainAxisExtent: 120,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemBuilder: (context, index) {
        if (index == visibleGuests.length) {
          return countAsync.when(
            data: (total) {
              if (!isLoadingMore && visibleGuests.length >= total) {
                return const SizedBox.shrink();
              }
              return const Center(child: CircularProgressIndicator());
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => isLoadingMore
                ? const Center(child: CircularProgressIndicator())
                : const SizedBox.shrink(),
          );
        }
        final guest = visibleGuests[index];
        return GuestGridItem(
          guest: guest,
          isDeleting: isDeleting.contains(guest.id),
          selectionMode: selectionMode,
          selected: selectedIds.contains(guest.id),
          onTap: () => onGuestTap(guest),
          onLongPress: () => onGuestLongPress(guest),
          onToggleSelection: () => onToggleSelection(guest.id),
        );
      },
    );

    if (onRefresh == null) return child;
    return RefreshIndicator(onRefresh: onRefresh!, child: child);
  }
}

class GuestGridItem extends StatelessWidget {
  const GuestGridItem({
    super.key,
    required this.guest,
    required this.isDeleting,
    required this.selectionMode,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
    required this.onToggleSelection,
  });

  final GuestModel guest;
  final bool isDeleting;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onToggleSelection;

  @override
  Widget build(BuildContext context) {
    if (isDeleting) return const SizedBox.shrink();

    if (selectionMode) {
      return GuestTile(
        guest: guest,
        selected: selected,
        selectionMode: true,
        onTap: onTap,
        onLongPress: onLongPress,
        onSelectionChanged: (_) => onToggleSelection(),
      );
    }

    return GuestTile(guest: guest, onTap: onTap, onLongPress: onLongPress);
  }
}
