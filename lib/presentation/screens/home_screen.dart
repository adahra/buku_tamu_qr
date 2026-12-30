import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/app_strings.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/csv_exporter.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/clear_all_dialog.dart';
import 'package:hadir/presentation/widgets/filter_chips.dart';
import 'package:hadir/presentation/widgets/home_app_bar_title.dart';
import 'package:hadir/presentation/widgets/home_search_bar.dart';
import 'package:hadir/presentation/widgets/home_selection_toolbar.dart';
import 'package:hadir/presentation/widgets/guest_grid_view.dart';
import 'package:hadir/presentation/widgets/guest_list_view.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  final Set<int> _deletingIds = {};
  final Set<int> _selectedIds = {};
  bool _selectionMode = false;
  int _pageLimit = 20;
  bool _isLoadingMore = false;
  Timer? _searchDebounce;
  List<GuestModel> _cachedGuests = const [];
  int? _cachedTotalCount;
  FilterParams _prevFilterParams = const FilterParams();
  int _adminLongPressCount = 0;

  @override
  void initState() {
    super.initState();
    _searchController.addListener(_onSearchControllerChanged);
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    _searchController.removeListener(_onSearchControllerChanged);
    _searchController.dispose();
    _searchDebounce?.cancel();
    super.dispose();
  }

  void _onSearchControllerChanged() {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 300), () {
      if (!mounted) return;
      setState(() {});
    });
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoadingMore) return;
    final maxScroll = _scrollController.position.maxScrollExtent;
    final currentScroll = _scrollController.position.pixels;
    if (currentScroll < maxScroll - 200) return;
    // Semua data sudah termuat - jangan muat ulang.
    final total = _cachedTotalCount;
    if (total != null && _cachedGuests.length >= total) return;
    _loadMore();
  }

  void _loadMore() {
    if (!mounted || _isLoadingMore) return;
    // Naikkan limit; provider baru akan fetch dan data lama tetap tampil
    // lewat cache sehingga posisi scroll tidak kembali ke atas.
    setState(() {
      _isLoadingMore = true;
      _pageLimit += 20;
    });
  }

  Future<void> _onRefresh() async {
    ref.invalidateGuestLists();
  }

  void _confirmClearAll(BuildContext context, WidgetRef ref) {
    ClearAllDialog.show(context, ref, () {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Semua data tamu telah dihapus')),
        );
      }
    });
  }

  void _showSortSheet(BuildContext context) {
    final current = ref.read(filterParamsProvider);
    const fields = {
      SortField.scannedAt: 'Waktu Scan',
      SortField.nama: 'Nama',
      SortField.instansi: 'Instansi',
      SortField.noMeja: 'No. Meja',
      SortField.createdAt: 'Waktu Daftar',
    };
    showDialog(
      context: context,
      builder: (context) => Dialog(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Urutkan',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              for (final entry in fields.entries)
                ListTile(
                  title: Text(entry.value),
                  trailing: current.sortBy == entry.key
                      ? Text(current.sortAsc ? 'A→Z' : 'Z→A')
                      : null,
                  onTap: () {
                    final isSame = current.sortBy == entry.key;
                    final nextAsc = isSame ? !current.sortAsc : true;
                    final updated = current.copyWith(
                      sortBy: entry.key,
                      sortAsc: nextAsc,
                      offset: 0,
                    );
                    ref.read(filterParamsProvider.notifier).state = updated;
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showFilterBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _FilterBottomSheet(),
    );
  }

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _toggleSelection(int id) {
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
      } else {
        _selectedIds.add(id);
      }
      _selectionMode = _selectedIds.isNotEmpty;
    });
  }

  void _selectAllVisible(AsyncValue<List<GuestModel>> guestsAsync) {
    final list = guestsAsync.asData?.value ?? const <GuestModel>[];
    setState(() {
      _selectedIds
        ..clear()
        ..addAll(list.map((g) => g.id));
      _selectionMode = _selectedIds.isNotEmpty;
    });
  }

  Future<void> _bulkMarkHadir() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    try {
      final n = await ref
          .read(guestRepositoryProvider)
          .updateKehadiranForIds(ids, true);
      if (!mounted) return;
      _invalidateListProviders();
      _exitSelection();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$n tamu ditandai hadir')));
      }
    } catch (e) {
      debugPrint(e.toString());
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _bulkExport() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    try {
      final guests = await ref.read(guestRepositoryProvider).getByIds(ids);
      final csv = exportGuestsToCsv(guests);
      final bytes = Uint8List.fromList(csv.codeUnits);
      await SharePlus.instance.share(
        ShareParams(
          text: 'Data Tamu Terpilih',
          files: [
            XFile.fromData(
              bytes,
              name:
                  'tamu_terpilih_${DateTime.now().toIso8601String().split('T').first}.csv',
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _exportFiltered() async {
    final params = ref.read(filterParamsProvider);
    final exportParams = FilterParams(
      searchQuery: params.searchQuery,
      kehadiranFilter: params.kehadiranFilter,
      dateRangeStart: params.dateRangeStart,
      dateRangeEnd: params.dateRangeEnd,
      noMejaFilter: params.noMejaFilter,
      instansiFilter: params.instansiFilter,
      sortBy: params.sortBy,
      sortAsc: params.sortAsc,
      limit: null,
      offset: null,
    );
    try {
      final guests = await ref
          .read(guestRepositoryProvider)
          .getFiltered(exportParams);
      final csv = exportGuestsToCsv(guests);
      final bytes = Uint8List.fromList(csv.codeUnits);
      await SharePlus.instance.share(
        ShareParams(
          text: 'Data Tamu (Filter)',
          files: [
            XFile.fromData(
              bytes,
              name:
                  'tamu_filtered_${DateTime.now().toIso8601String().split('T').first}.csv',
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  Future<void> _bulkDelete() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus ${ids.length} Tamu?'),
        content: const Text('Data tamu yang dipilih akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      final repo = ref.read(guestRepositoryProvider);
      for (final id in ids) {
        await repo.deleteById(id);
      }
      if (!mounted) return;
      _invalidateListProviders();
      _exitSelection();
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('${ids.length} tamu dihapus')));
    } catch (e) {
      debugPrint(e.toString());
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Error: $e')));
    }
  }

  void _invalidateListProviders() {
    ref.invalidateGuestLists();
  }

  @override
  Widget build(BuildContext context) {
    final filterParams = ref.watch(filterParamsProvider);
    final shouldResetLimit = _prevFilterParams != filterParams;
    _prevFilterParams = filterParams;
    if (shouldResetLimit) {
      _pageLimit = 20;
      _cachedGuests = const [];
      _cachedTotalCount = null;
      _isLoadingMore = false;
    }
    final effectiveParams = filterParams.copyWith(limit: _pageLimit, offset: 0);
    final guestsAsync = ref.watch(filteredGuestListProvider(effectiveParams));
    final countAsync = ref.watch(filteredGuestCountProvider(filterParams));

    // Simpan data terbaru untuk ditampilkan saat fetch halaman berikutnya.
    if (countAsync.asData != null) {
      _cachedTotalCount = countAsync.asData!.value;
    }
    if (guestsAsync.hasValue) {
      _cachedGuests = guestsAsync.value!;
      _isLoadingMore = false;
    } else if (guestsAsync.hasError) {
      _isLoadingMore = false;
    }

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onLongPress: () {
            _adminLongPressCount++;
            if (_adminLongPressCount >= 3) {
              _adminLongPressCount = 0;
              context.push('/admin/custom-fields');
            }
          },
          child: HomeAppBarTitle(filterParams: filterParams),
        ),
        centerTitle: true,
        actions: _selectionMode
            ? [
                HomeSelectionToolbar(
                  key: const ValueKey('selection-toolbar'),
                  selectedIds: _selectedIds,
                  onExitSelection: _exitSelection,
                  onSelectAll: () => _selectAllVisible(guestsAsync),
                  onMarkHadir: _bulkMarkHadir,
                  onExport: _bulkExport,
                  onDelete: _bulkDelete,
                ),
              ]
            : [
                HomeNormalToolbar(
                  key: const ValueKey('normal-toolbar'),
                  onKiosk: () => context.push('/kiosk'),
                  onSort: () => _showSortSheet(context),
                  onFilter: () => _showFilterBottomSheet(context),
                  onExportFiltered: _exportFiltered,
                  onClearAll: () => _confirmClearAll(context, ref),
                ),
              ],
        bottom: HomeSearchBar(
          controller: _searchController,
          filterParams: filterParams,
        ),
      ),
      body: Column(
        children: [
          FilterChips(params: filterParams),
          if (_hasActiveFilter(filterParams))
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Total: ${countAsync.asData?.value ?? 0} tamu',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          Expanded(
            child: guestsAsync.when(
              data: (guests) => _buildGuestList(
                guests,
                _cachedTotalCount ?? 0,
                isLoadingMore: _isLoadingMore,
              ),
              loading: () {
                // Halaman berikutnya: tetap tampilkan data lama + footer
                // spinner, jangan tukar seluruh list dengan spinner.
                if (_cachedGuests.isNotEmpty) {
                  return _buildGuestList(
                    _cachedGuests,
                    _cachedTotalCount ?? 0,
                    isLoadingMore: true,
                  );
                }
                return const Center(child: CircularProgressIndicator());
              },
              error: (err, stack) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.error_outline,
                      size: 48,
                      color: Colors.red,
                    ),
                    const SizedBox(height: 16),
                    Text('Gagal memuat daftar tamu: $err'),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => ref.invalidateGuestLists(),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FloatingActionButton.extended(
            heroTag: 'checkin_fab',
            onPressed: () => context.push('/checkin'),
            icon: const Icon(Icons.how_to_reg),
            label: const Text(AppStrings.checkinTitle),
          ),
          const SizedBox(width: 12),
          FloatingActionButton.extended(
            heroTag: 'scan_fab',
            onPressed: () => context.push('/scan'),
            icon: const Icon(Icons.qr_code_scanner),
            label: const Text('Scan QR'),
          ),
        ],
      ),
    );
  }

  bool _hasActiveFilter(FilterParams p) =>
      (p.searchQuery != null && p.searchQuery!.isNotEmpty) ||
      p.kehadiranFilter != null ||
      p.noMejaFilter != null ||
      (p.instansiFilter != null && p.instansiFilter!.isNotEmpty) ||
      p.dateRangeStart != null ||
      p.dateRangeEnd != null;

  Widget _buildGuestList(
    List<GuestModel> guests,
    int totalCount, {
    bool isLoadingMore = false,
  }) {
    final visibleGuests = guests
        .where((g) => !_deletingIds.contains(g.id))
        .toList();

    if (visibleGuests.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.people_outline,
              size: 64,
              color: Theme.of(context).colorScheme.onSurfaceVariant
                  .withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Belum ada tamu terdaftar',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tekan tombol "Scan QR" untuk memulai',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final sizeClass = WindowSizeClass.fromWidth(constraints.maxWidth);
        if (sizeClass.isMediumOrLarger) {
          return GuestGridView(
            visibleGuests: visibleGuests,
            countAsync: AsyncValue.data(totalCount),
            isLoadingMore: isLoadingMore,
            scrollController: _scrollController,
            isDeleting: _deletingIds,
            selectionMode: _selectionMode,
            selectedIds: _selectedIds,
            onGuestTap: (guest) =>
                context.push('/guest-detail', extra: {'guest': guest}),
            onGuestLongPress: (guest) => setState(() {
              _selectionMode = true;
              _selectedIds.add(guest.id);
            }),
            onToggleSelection: _toggleSelection,
            onRefresh: _onRefresh,
          );
        }
        return GuestListView(
          visibleGuests: visibleGuests,
          countAsync: AsyncValue.data(totalCount),
          isLoadingMore: isLoadingMore,
          scrollController: _scrollController,
          isDeleting: _deletingIds,
          selectionMode: _selectionMode,
          selectedIds: _selectedIds,
          onGuestTap: (guest) =>
              context.push('/guest-detail', extra: {'guest': guest}),
          onGuestLongPress: (guest) => setState(() {
            _selectionMode = true;
            _selectedIds.add(guest.id);
          }),
          onToggleSelection: _toggleSelection,
          onRefresh: _onRefresh,
        );
      },
    );
  }
}

class _FilterBottomSheet extends ConsumerWidget {
  const _FilterBottomSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final params = ref.watch(filterParamsProvider);
    final instansiAsync = ref.watch(distinctInstansiProvider);
    final instansiList = [...(instansiAsync.asData?.value ?? const <String>[])];
    if (params.instansiFilter != null &&
        !instansiList.contains(params.instansiFilter)) {
      instansiList.add(params.instansiFilter!);
    }

    void update(FilterParams next) {
      ref.read(filterParamsProvider.notifier).state = next;
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40,
              height: 4,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Filter Tamu',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Kehadiran',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<bool?>(
                      segments: const [
                        ButtonSegment(
                          value: null,
                          label: Text(AppStrings.allGuests),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(AppStrings.filterHadir),
                          icon: Icon(Icons.check_circle, size: 18),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text(AppStrings.filterTidakHadir),
                          icon: Icon(Icons.cancel, size: 18),
                        ),
                      ],
                      selected: {params.kehadiranFilter},
                      onSelectionChanged: (v) =>
                          update(params.copyWith(kehadiranFilter: v.first)),
                      multiSelectionEnabled: false,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Nomor Meja',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<bool?>(
                      segments: const [
                        ButtonSegment(
                          value: null,
                          label: Text(AppStrings.allGuests),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text(AppStrings.filterHasMeja),
                          icon: Icon(Icons.table_restaurant, size: 18),
                        ),
                        ButtonSegment(
                          value: false,
                          label: Text(AppStrings.filterNoMeja),
                          icon: Icon(Icons.table_restaurant_outlined, size: 18),
                        ),
                      ],
                      selected: {params.noMejaFilter},
                      onSelectionChanged: (v) =>
                          update(params.copyWith(noMejaFilter: v.first)),
                      multiSelectionEnabled: false,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Instansi',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String?>(
                    initialValue: params.instansiFilter,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text(AppStrings.allGuests),
                      ),
                      for (final instansi in instansiList)
                        DropdownMenuItem<String?>(
                          value: instansi,
                          child: Text(instansi, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (v) =>
                        update(params.copyWith(instansiFilter: v)),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Rentang Tanggal',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(
                            params.dateRangeStart != null
                                ? 'Mulai: ${params.dateRangeStart!.day}/${params.dateRangeStart!.month}/${params.dateRangeStart!.year}'
                                : 'Tanggal Mulai',
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate:
                                  params.dateRangeStart ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                            );
                            if (picked != null) {
                              update(params.copyWith(dateRangeStart: picked));
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.calendar_today, size: 18),
                          label: Text(
                            params.dateRangeEnd != null
                                ? 'Akhir: ${params.dateRangeEnd!.day}/${params.dateRangeEnd!.month}/${params.dateRangeEnd!.year}'
                                : 'Tanggal Akhir',
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: params.dateRangeEnd ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime.now().add(
                                const Duration(days: 365),
                              ),
                            );
                            if (picked != null) {
                              update(params.copyWith(dateRangeEnd: picked));
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  if (params.dateRangeStart != null ||
                      params.dateRangeEnd != null)
                    TextButton.icon(
                      icon: const Icon(Icons.clear, size: 18),
                      label: const Text('Hapus Filter Tanggal'),
                      onPressed: () => update(
                        params.copyWith(
                          dateRangeStart: null,
                          dateRangeEnd: null,
                        ),
                      ),
                    ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => update(const FilterParams()),
                          child: const Text('Reset Semua'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Terapkan'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
