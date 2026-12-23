import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';
import 'package:hadir/domain/models/guest.dart';

class GuestTile extends StatelessWidget {
  final GuestModel guest;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;
  final bool selected;
  final bool selectionMode;
  final VoidCallback? onLongPress;
  final ValueChanged<bool?>? onSelectionChanged;

  const GuestTile({
    super.key,
    required this.guest,
    this.onDelete,
    this.onTap,
    this.selected = false,
    this.selectionMode = false,
    this.onLongPress,
    this.onSelectionChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
    bool isHadir = false;
    try {
      final decoded = jsonDecode(guest.qrPayload) as Map<String, dynamic>;
      isHadir = decoded['kehadiran'] == true;
    } catch (_) {
      isHadir = false;
    }

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      color: selected ? theme.colorScheme.primaryContainer : null,
      child: ListTile(
        leading: selectionMode
            ? Checkbox(value: selected, onChanged: onSelectionChanged)
            : CircleAvatar(
                backgroundColor: theme.colorScheme.primaryContainer,
                child: Text(
                  guest.nama.isNotEmpty ? guest.nama[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: theme.colorScheme.onPrimaryContainer,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
        title: Text(
          guest.nama,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (guest.instansi != null && guest.instansi!.isNotEmpty)
              Text(
                guest.instansi!,
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (guest.noMeja != null && guest.noMeja!.isNotEmpty)
              Text(
                'Meja: ${guest.noMeja}',
                style: TextStyle(
                  fontSize: 13,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Scan: ${dateFormat.format(guest.scannedAt)}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: isHadir
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.grey.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isHadir ? 'Hadir' : 'Tidak Hadir',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: isHadir
                          ? Colors.green.shade700
                          : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [if (onTap != null) const Icon(Icons.chevron_right)],
        ),
        onTap: onTap,
        onLongPress: onLongPress,
      ),
    );
  }
}
