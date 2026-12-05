import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/guest_tile.dart';

class GuestListView extends ConsumerWidget {
  const GuestListView({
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

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: visibleGuests.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == visibleGuests.length) {
          return countAsync.when(
            data: (total) {
              if (visibleGuests.length >= total) return const SizedBox.shrink();
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: CircularProgressIndicator(),
                ),
              );
            },
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (_, _) => const SizedBox.shrink(),
          );
        }
        final guest = visibleGuests[index];
        return GuestListItem(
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
  }
}

class GuestListItem extends StatelessWidget {
  const GuestListItem({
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
      );
    }

    return Dismissible(
      key: ValueKey(guest.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white, size: 28),
      ),
      confirmDismiss: (direction) async => true,
      onDismissed: (direction) {},
      child: GuestTile(guest: guest, onTap: onTap, onLongPress: onLongPress),
    );
  }
}
