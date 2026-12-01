import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:registrasi_tamu/core/models/badge_config.dart';
import 'package:registrasi_tamu/core/models/filter_params.dart';
import 'package:registrasi_tamu/data/database/app_database.dart';
import 'package:registrasi_tamu/data/repositories/guest_repository.dart';
import 'package:registrasi_tamu/domain/models/guest.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  return AppDatabase();
});

final guestRepositoryProvider = Provider<GuestRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return GuestRepository(db);
});

/// State provider for badge configuration.
final badgeConfigProvider = StateProvider<BadgeConfig>(
  (ref) => const BadgeConfig(),
);

/// State provider for filter parameters. Defaults to empty filter (show all).
final filterParamsProvider = StateProvider<FilterParams>(
  (ref) => const FilterParams(),
);

/// FutureProvider.family that returns filtered, paginated guest list.
/// The [FilterParams] family parameter controls search, filters, and pagination.
final filteredGuestListProvider =
    FutureProvider.family<List<GuestModel>, FilterParams>((ref, params) {
      final repo = ref.watch(guestRepositoryProvider);
      return repo.getFiltered(params);
    });

/// FutureProvider.family that returns total count of guests matching the filter.
final filteredGuestCountProvider = FutureProvider.family<int, FilterParams>((
  ref,
  params,
) {
  final repo = ref.watch(guestRepositoryProvider);
  return repo.countFiltered(params);
});

/// Backward compatible provider - delegates to filteredGuestListProvider with default params.
final guestListProvider = FutureProvider<List<GuestModel>>((ref) {
  return ref.watch(filteredGuestListProvider(const FilterParams()).future);
});

/// Stats provider for dashboard
/// Watches guestListProvider to auto-refresh when guest data changes
final statsProvider =
    FutureProvider<
      ({int total, int hadir, int tidak, double rate, int? peakHour})
    >((ref) async {
      // Watch guestListProvider to trigger refresh when guests change
      ref.watch(guestListProvider);
      final repo = ref.watch(guestRepositoryProvider);
      final stats = await repo.getStats();
      final peakHour = await repo.getPeakHour();
      return (
        total: stats.total,
        hadir: stats.hadir,
        tidak: stats.tidak,
        rate: stats.rate,
        peakHour: peakHour,
      );
    });
