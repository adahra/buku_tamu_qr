import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hadir/core/services/file_service.dart';
import 'package:hadir/core/services/sync_service.dart';
import 'package:flutter_riverpod/legacy.dart';
import 'package:hadir/core/models/badge_config.dart';
import 'package:hadir/domain/models/custom_field_config.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/printing/bluetooth_printer_transport.dart';
import 'package:hadir/core/printing/print_service.dart';
import 'package:hadir/core/printing/printer_settings.dart';
import 'package:hadir/core/printing/printer_transport.dart';
import 'package:hadir/data/database/app_database.dart';
import 'package:hadir/data/repositories/guest_repository.dart';
import 'package:hadir/domain/models/guest.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(() => db.close());
  return db;
});

final guestRepositoryProvider = Provider<GuestRepository>((ref) {
  final db = ref.watch(databaseProvider);
  return GuestRepository(db);
});

final syncServiceProvider = Provider<SyncService>((ref) {
  return SyncService(ref.watch(guestRepositoryProvider));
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
/// Watches filteredGuestCountProvider to trigger refresh when guest count changes
final statsProvider =
    FutureProvider<
      ({
        int total,
        int hadir,
        int tidak,
        double rate,
        int? peakHour,
        int todayCount,
        int thisWeekCount,
        int uniqueInstansiCount,
      })
    >((ref) async {
      final repo = ref.watch(guestRepositoryProvider);
      final stats = await repo.getStats();
      final peakHour = await repo.getPeakHour();
      return (
        total: stats.total,
        hadir: stats.hadir,
        tidak: stats.tidak,
        rate: stats.rate,
        peakHour: peakHour,
        todayCount: stats.todayCount,
        thisWeekCount: stats.thisWeekCount,
        uniqueInstansiCount: stats.uniqueInstansiCount,
      );
    });

/// Stats provider for instansi breakdown
final statsByInstansiProvider =
    FutureProvider<
      Map<String, ({int total, int hadir, int tidak, double rate})>
    >((ref) async {
      final repo = ref.watch(guestRepositoryProvider);
      return repo.getStatsByInstansi();
    });

/// Daftar instansi unik (non-kosong) untuk pilihan filter.
final distinctInstansiProvider = FutureProvider<List<String>>((ref) async {
  final repo = ref.watch(guestRepositoryProvider);
  return repo.getDistinctInstansi();
});

/// Daftar tamu untuk satu instansi (dipakai bottom sheet detail statistik).
final instansiGuestsProvider = FutureProvider.family<List<GuestModel>, String>((
  ref,
  instansi,
) {
  final repo = ref.watch(guestRepositoryProvider);
  return repo.getGuestsByInstansi(instansi);
});

/// Hourly scan counts map (hour -> scan count, 0-23) for timeline.
final hourlyScanCountProvider = FutureProvider<Map<int, int>>((ref) async {
  final repo = ref.watch(guestRepositoryProvider);
  return repo.getHourlyScanCounts();
});

/// Extension on WidgetRef to invalidate all guest-related list providers.
extension GuestProviders on WidgetRef {
  void invalidateGuestLists() {
    final params = read(filterParamsProvider);
    final listParams = params.copyWith(limit: 20, offset: 0);
    invalidate(filteredGuestListProvider(listParams));
    invalidate(filteredGuestCountProvider(params));
    invalidate(guestListProvider);
    invalidate(statsProvider);
    invalidate(statsByInstansiProvider);
    invalidate(instansiGuestsProvider);
  }
}

/// File service for platform-agnostic file I/O (wraps dart:io).
/// Transport printer yang tersedia. Adapter Sunmi (builtin) menyusul di 004b.
final printerTransportsProvider = Provider<List<PrinterTransport>>(
  (ref) => const <PrinterTransport>[BluetoothPrinterTransport()],
);

final printServiceProvider = Provider<PrintService>(
  (ref) => PrintService(transports: ref.watch(printerTransportsProvider)),
);

/// Printer + lebar kertas terpilih, dibaca dari AppSettings (satu sumber: DB).
final printerSettingsProvider = FutureProvider<PrinterSettings>((ref) async {
  final repo = ref.watch(guestRepositoryProvider);
  return (
    device: parsePrinterDevice(await repo.getSetting(kPrinterDeviceKey)),
    paper: parsePaperWidth(await repo.getSetting(kPrinterPaperKey)),
  );
});

/// Printer yang bisa dipakai sekarang (transport siap + hasil discover()).
final printerDevicesProvider = FutureProvider<List<PrinterDevice>>(
  (ref) => ref.watch(printServiceProvider).availablePrinters(),
);

final fileServiceProvider = Provider<FileService>((ref) {
  return const FileService();
});
final pinProvider = StateNotifierProvider<PinNotifier, String>((ref) {
  final repo = ref.watch(guestRepositoryProvider);
  return PinNotifier(repo);
});

class PinNotifier extends StateNotifier<String> {
  final GuestRepository _repo;
  PinNotifier(this._repo) : super('') {
    _init();
  }

  Future<void> _init() async {
    state = await _repo.getPin();
  }

  /// Verifies the provided PIN against stored PIN.
  bool verifyPin(String pin) => state == pin;

  Future<bool> changePin(
    String oldPin,
    String newPin,
    String confirmNewPin,
  ) async {
    if (state != oldPin) return false;
    if (newPin != confirmNewPin) return false;
    if (newPin.length < 6) return false;
    if (newPin == oldPin) return false;
    await _repo.savePin(newPin);
    state = newPin;
    return true;
  }
}

/// Kunci AppSettings untuk menyimpan konfigurasi custom field admin (JSON).
const kCustomFieldConfigKey = 'custom_field_config';

/// StateNotifier untuk konfigurasi custom field admin.
/// Data tersimpan di AppSettings (Tabel kunci-nilai yang sama dengan PIN),
/// jadi tidak perlu menambahkan dependensi shared_preferences.
class CustomFieldConfigNotifier extends StateNotifier<List<CustomFieldConfig>> {
  final GuestRepository _repo;
  CustomFieldConfigNotifier(this._repo) : super(const []) {
    _init();
  }

  Future<void> _init() async {
    final raw = await _repo.getSetting(kCustomFieldConfigKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      state = list
          .whereType<Map<String, dynamic>>()
          .map(CustomFieldConfig.fromJson)
          .toList();
    } catch (_) {
      state = const [];
    }
  }

  Future<void> _save() async {
    await _repo.setSetting(
      kCustomFieldConfigKey,
      jsonEncode(state.map((c) => c.toJson()).toList()),
    );
  }

  void add(CustomFieldConfig config) {
    state = [...state, config];
    _save();
  }

  void update(int index, CustomFieldConfig config) {
    state = [...state]..[index] = config;
    _save();
  }

  void remove(int index) {
    state = [...state]..removeAt(index);
    _save();
  }

  void reorder(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.length) return;
    if (newIndex < 0 || newIndex >= state.length) return;
    final list = List<CustomFieldConfig>.from(state);
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = list;
    _save();
  }

  void replaceAll(List<CustomFieldConfig> configs) {
    state = List<CustomFieldConfig>.from(configs);
    _save();
  }
}

/// Provider konfigurasi custom field admin. State utama diubah via notifier;
/// baca di UI dengan `ref.watch(customFieldConfigProvider)`.
final customFieldConfigProvider =
    StateNotifierProvider<CustomFieldConfigNotifier, List<CustomFieldConfig>>((
      ref,
    ) {
      final repo = ref.watch(guestRepositoryProvider);
      return CustomFieldConfigNotifier(repo);
    });
