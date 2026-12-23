import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/guest_tile.dart';
import 'package:hadir/presentation/widgets/pin_verification_dialog.dart';
import 'package:hadir/core/providers.dart';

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
    final child = ListView.separated(
      controller: scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: visibleGuests.length + 1,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == visibleGuests.length) {
          return countAsync.when(
            data: (total) {
              if (!isLoadingMore && visibleGuests.length >= total) {
                return const SizedBox.shrink();
              }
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
            error: (_, _) => isLoadingMore
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: CircularProgressIndicator(),
                    ),
                  )
                : const SizedBox.shrink(),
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
          confirmDismiss: (direction) async {
            final pinOk = await showDialog<bool>(
              context: context,
              builder: (context) => const PinVerificationDialog(),
            );
            if (pinOk != true || !context.mounted) return false;

            final confirmed = await showDialog<bool>(
              context: context,
              builder: (context) => AlertDialog(
                title: const Text('Hapus Tamu?'),
                content: Text('Hapus "${guest.nama}" dari daftar?'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(context, false),
                    child: const Text('Batal'),
                  ),
                  FilledButton(
                    onPressed: () => Navigator.pop(context, true),
                    style: FilledButton.styleFrom(backgroundColor: Colors.red),
                    child: const Text('Hapus'),
                  ),
                ],
              ),
            );
            return confirmed == true;
          },
          onDismissed: (direction) async {
            isDeleting.add(guest.id);
            final repo = ref.read(guestRepositoryProvider);
            try {
              await repo.deleteById(guest.id);
              final params = ref.read(filterParamsProvider);
              final listParams = params.copyWith(limit: 20, offset: 0);
              ref.invalidate(filteredGuestListProvider(listParams));
              ref.invalidate(filteredGuestCountProvider(params));
              ref.invalidate(guestListProvider);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${guest.nama} dihapus')),
                );
              }
            } catch (e) {
              isDeleting.remove(guest.id);
              if (context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
              }
            }
          },
        );
      },
    );

    if (onRefresh == null) return child;
    return RefreshIndicator(onRefresh: onRefresh!, child: child);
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
    this.confirmDismiss,
    this.onDismissed,
  });

  final GuestModel guest;
  final bool isDeleting;
  final bool selectionMode;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onToggleSelection;
  final Future<bool?> Function(DismissDirection)? confirmDismiss;
  final void Function(DismissDirection)? onDismissed;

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

    return Dismissible(
      key: ValueKey(guest.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: Colors.red,
        child: const Icon(Icons.delete, color: Colors.white, size: 28),
      ),
      confirmDismiss: confirmDismiss,
      onDismissed: onDismissed,
      child: GuestTile(guest: guest, onTap: onTap, onLongPress: onLongPress),
    );
  }
}
