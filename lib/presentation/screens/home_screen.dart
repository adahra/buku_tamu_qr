import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:hadir/core/constants/breakpoints.dart';
import 'package:hadir/core/models/filter_params.dart';
import 'package:hadir/core/providers.dart';
import 'package:hadir/core/utils/csv_exporter.dart';
import 'package:hadir/domain/models/guest.dart';
import 'package:hadir/presentation/widgets/guest_tile.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _searchController = TextEditingController();
  static const int _pageSize = 20;
  final Set<int> _deletingIds = {};
  final Set<int> _selectedIds = {};
  bool _selectionMode = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _searchController.addListener(_onSearchControllerChanged);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _searchController.removeListener(_onSearchControllerChanged);
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchControllerChanged() {
    // Sync suffixIcon visibility without triggering filter update
    setState(() {});
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) {
      _loadMore();
    }
  }

  void _loadMore() {
    final currentParams = ref.read(filterParamsProvider);
    final currentOffset = currentParams.offset ?? 0;
    final newOffset = currentOffset + _pageSize;

    ref.read(filterParamsProvider.notifier).state = currentParams.copyWith(
      limit: _pageSize,
      offset: newOffset,
    );
  }

  Future<void> _confirmClearAll(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kosongkan Semua Data?'),
        content: const Text(
          'Tindakan ini akan menghapus SEMUA data tamu dan tidak dapat dibatalkan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Hapus Semua'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      final repo = ref.read(guestRepositoryProvider);
      await repo.deleteAll();
      ref.invalidate(filteredGuestListProvider);
      ref.invalidate(filteredGuestCountProvider);
      ref.invalidate(guestListProvider);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Semua data tamu telah dihapus')),
        );
      }
    }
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
        child: Padding(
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
    final currentParams = ref.read(filterParamsProvider);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Padding(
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
                      style: Theme.of(context).textTheme.titleLarge
                          ?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 16),
                    // Kehadiran filter
                    Text(
                      'Kehadiran',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<bool?>(
                        segments: const [
                          ButtonSegment(value: null, label: Text('Semua')),
                          ButtonSegment(
                            value: true,
                            label: Text('Hadir'),
                            icon: Icon(Icons.check_circle, size: 18),
                          ),
                          ButtonSegment(
                            value: false,
                            label: Text('Tidak Hadir'),
                            icon: Icon(Icons.cancel, size: 18),
                          ),
                        ],
                        selected: {currentParams.kehadiranFilter},
                        onSelectionChanged: (v) {
                          ref.read(filterParamsProvider.notifier).state =
                              currentParams.copyWith(kehadiranFilter: v.first);
                        },
                        multiSelectionEnabled: false,
                      ),
                    ),
                    // No Meja filter
                    Text(
                      'Nomor Meja',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedButton<bool?>(
                        segments: const [
                          ButtonSegment(value: null, label: Text('Semua')),
                          ButtonSegment(
                            value: true,
                            label: Text('Punya Meja'),
                            icon: Icon(Icons.table_restaurant, size: 18),
                          ),
                          ButtonSegment(
                            value: false,
                            label: Text('Tanpa Meja'),
                            icon: Icon(
                              Icons.table_restaurant_outlined,
                              size: 18,
                            ),
                          ),
                        ],
                        selected: {currentParams.noMejaFilter},
                        onSelectionChanged: (v) {
                          ref.read(filterParamsProvider.notifier).state =
                              currentParams.copyWith(noMejaFilter: v.first);
                        },
                        multiSelectionEnabled: false,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Date range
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
                              currentParams.dateRangeStart != null
                                  ? 'Mulai: ${currentParams.dateRangeStart!.day}/${currentParams.dateRangeStart!.month}/${currentParams.dateRangeStart!.year}'
                                  : 'Tanggal Mulai',
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate:
                                    currentParams.dateRangeStart ??
                                    DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null) {
                                ref
                                    .read(filterParamsProvider.notifier)
                                    .state = currentParams.copyWith(
                                  dateRangeStart: picked,
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: Text(
                              currentParams.dateRangeEnd != null
                                  ? 'Akhir: ${currentParams.dateRangeEnd!.day}/${currentParams.dateRangeEnd!.month}/${currentParams.dateRangeEnd!.year}'
                                  : 'Tanggal Akhir',
                            ),
                            onPressed: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate:
                                    currentParams.dateRangeEnd ??
                                    DateTime.now(),
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 365),
                                ),
                              );
                              if (picked != null) {
                                ref
                                    .read(filterParamsProvider.notifier)
                                    .state = currentParams.copyWith(
                                  dateRangeEnd: picked,
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    if (currentParams.dateRangeStart != null ||
                        currentParams.dateRangeEnd != null)
                      TextButton.icon(
                        icon: const Icon(Icons.clear, size: 18),
                        label: const Text('Hapus Filter Tanggal'),
                        onPressed: () {
                          ref
                              .read(filterParamsProvider.notifier)
                              .state = currentParams.copyWith(
                            dateRangeStart: null,
                            dateRangeEnd: null,
                          );
                        },
                      ),
                    const SizedBox(height: 24),
                    // Apply/Reset buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              ref.read(filterParamsProvider.notifier).state =
                                  const FilterParams();
                            },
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filterParams = ref.watch(filterParamsProvider);
    final guestsAsync = ref.watch(filteredGuestListProvider(filterParams));
    final countAsync = ref.watch(filteredGuestCountProvider(filterParams));

    return Scaffold(
      appBar: AppBar(
        title: _buildAppBarTitle(filterParams),
        centerTitle: true,
        actions: _selectionMode
            ? [
                IconButton(
                  icon: const Icon(Icons.select_all),
                  tooltip: 'Pilih Semua',
                  onPressed: () => _selectAllVisible(guestsAsync),
                ),
                IconButton(
                  icon: const Icon(Icons.done),
                  tooltip: 'Tandai Hadir',
                  onPressed: _bulkMarkHadir,
                ),
                IconButton(
                  icon: const Icon(Icons.ios_share),
                  tooltip: 'Ekspor Terpilih',
                  onPressed: _bulkExport,
                ),
                IconButton(
                  icon: const Icon(Icons.delete),
                  tooltip: 'Hapus Terpilih',
                  onPressed: _bulkDelete,
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  tooltip: 'Batal',
                  onPressed: _exitSelection,
                ),
              ]
            : [
                IconButton(
                  icon: const Icon(Icons.sort),
                  onPressed: () => _showSortSheet(context),
                  tooltip: 'Urutkan',
                ),
                IconButton(
                  icon: const Icon(Icons.filter_list),
                  onPressed: () => _showFilterBottomSheet(context),
                  tooltip: 'Filter',
                ),
                PopupMenuButton<String>(
                  onSelected: (value) {
                    if (value == 'clear') _confirmClearAll(context, ref);
                    if (value == 'export-filtered') _exportFiltered();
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
                          Icon(
                            Icons.delete_outline,
                            color: Colors.red,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Kosongkan Semua',
                            style: TextStyle(color: Colors.red),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
        bottom: _buildSearchBar(filterParams),
      ),
      body: Column(
        children: [
          _buildFilterChips(filterParams),
          Expanded(
            child: guestsAsync.when(
              data: (guests) => countAsync.when(
                data: (totalCount) =>
                    _buildGuestList(guests, totalCount, countAsync),
                loading: () => _buildGuestList(guests, 0, countAsync),
                error: (_, _) => _buildGuestList(guests, 0, countAsync),
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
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
                      onPressed: () =>
                          ref.invalidate(filteredGuestListProvider),
                      child: const Text('Coba Lagi'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/scan'),
        icon: const Icon(Icons.qr_code_scanner),
        label: const Text('Scan QR'),
      ),
    );
  }

  PreferredSizeWidget _buildSearchBar(FilterParams filterParams) {
    return PreferredSize(
      preferredSize: const Size.fromHeight(56),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: 'Cari nama, instansi, meja...',
            prefixIcon: const Icon(Icons.search),
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      ref.read(filterParamsProvider.notifier).state =
                          filterParams.copyWith(searchQuery: '');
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
            ref.read(filterParamsProvider.notifier).state = filterParams
                .copyWith(searchQuery: value.isEmpty ? null : value);
          },
        ),
      ),
    );
  }

  Widget _buildAppBarTitle(FilterParams filterParams) {
    final hasActiveFilter =
        filterParams.searchQuery != null ||
        filterParams.kehadiranFilter != null ||
        filterParams.noMejaFilter != null ||
        filterParams.dateRangeStart != null ||
        filterParams.dateRangeEnd != null;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Registrasi Tamu',
          style: Theme.of(context).textTheme.titleLarge
              ?.copyWith(fontWeight: FontWeight.w600),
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

  void _exitSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  void _invalidateListProviders() {
    ref.invalidate(filteredGuestListProvider);
    ref.invalidate(filteredGuestCountProvider);
    ref.invalidate(guestListProvider);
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
      _invalidateListProviders();
      _exitSelection();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$n tamu ditandai hadir')),
        );
      }
    } catch (e) {
      debugPrint(e.toString());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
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
      debugPrint(e.toString());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _exportFiltered() async {
    final params = ref.read(filterParamsProvider);
    try {
      final guests = await ref
          .read(guestRepositoryProvider)
          .getFiltered(params);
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
      debugPrint(e.toString());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _bulkDelete() async {
    final ids = _selectedIds.toList();
    if (ids.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Hapus ${ids.length} Tamu?'),
        content: const Text(
          'Data tamu yang dipilih akan dihapus permanen.',
        ),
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
      _invalidateListProviders();
      _exitSelection();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${ids.length} tamu dihapus')),
        );
      }
    } catch (e) {
      debugPrint(e.toString());
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Widget _buildFilterChips(FilterParams params) {
    final chips = <Widget>[];

    if (params.searchQuery != null && params.searchQuery!.isNotEmpty) {
      chips.add(
        _FilterChip(
          label: 'Cari: ${params.searchQuery}',
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              searchQuery: null,
            );
          },
        ),
      );
    }

    if (params.kehadiranFilter != null) {
      chips.add(
        _FilterChip(
          label: params.kehadiranFilter! ? 'Hadir' : 'Tidak Hadir',
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              kehadiranFilter: null,
            );
          },
        ),
      );
    }

    if (params.noMejaFilter != null) {
      chips.add(
        _FilterChip(
          label: params.noMejaFilter! ? 'Punya Meja' : 'Tanpa Meja',
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              noMejaFilter: null,
            );
          },
        ),
      );
    }

    if (params.dateRangeStart != null || params.dateRangeEnd != null) {
      String label = 'Tanggal';
      if (params.dateRangeStart != null && params.dateRangeEnd != null) {
        label +=
            ': ${params.dateRangeStart!.day}/${params.dateRangeStart!.month} - ${params.dateRangeEnd!.day}/${params.dateRangeEnd!.month}';
      } else if (params.dateRangeStart != null) {
        label +=
            ': dari ${params.dateRangeStart!.day}/${params.dateRangeStart!.month}';
      } else if (params.dateRangeEnd != null) {
        label +=
            ': sampai ${params.dateRangeEnd!.day}/${params.dateRangeEnd!.month}';
      }
      chips.add(
        _FilterChip(
          label: label,
          onDeleted: () {
            ref.read(filterParamsProvider.notifier).state = params.copyWith(
              dateRangeStart: null,
              dateRangeEnd: null,
            );
          },
        ),
      );
    }

    if (chips.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: chips
            .map(
              (c) =>
                  Padding(padding: const EdgeInsets.only(right: 8), child: c),
            )
            .toList(),
      ),
    );
  }

  Widget _buildGuestList(
    List<GuestModel> guests,
    int totalCount,
    AsyncValue<int> countAsync,
  ) {
    // Filter out guests that are currently being deleted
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
          return _buildGuestGrid(visibleGuests, countAsync);
        }
        return _buildGuestListView(visibleGuests, countAsync);
      },
    );
  }

  Widget _buildGuestListView(
    List<GuestModel> visibleGuests,
    AsyncValue<int> countAsync,
  ) {
    return ListView.separated(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: visibleGuests.length + 1, // +1 for load more indicator
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        if (index == visibleGuests.length) {
          // Load more indicator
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
        return _buildGuestItem(context, visibleGuests[index]);
      },
    );
  }

  Widget _buildGuestGrid(
    List<GuestModel> visibleGuests,
    AsyncValue<int> countAsync,
  ) {
    return GridView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(16),
      itemCount: visibleGuests.length + 1, // +1 for load more indicator
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 420,
        mainAxisExtent: 120,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
      ),
      itemBuilder: (context, index) {
        if (index == visibleGuests.length) {
          // Load more indicator
          return countAsync.when(
            data: (total) {
              if (visibleGuests.length >= total) return const SizedBox.shrink();
              return const Center(child: CircularProgressIndicator());
            },
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) => const SizedBox.shrink(),
          );
        }
        return _buildGuestItem(context, visibleGuests[index]);
      },
    );
  }

  Widget _buildGuestItem(BuildContext context, GuestModel guest) {
    final isDeleting = _deletingIds.contains(guest.id);
    if (isDeleting) return const SizedBox.shrink();

    if (_selectionMode) {
      return GuestTile(
        guest: guest,
        selected: _selectedIds.contains(guest.id),
        selectionMode: true,
        onTap: () => _toggleSelection(guest.id),
        onLongPress: () => _toggleSelection(guest.id),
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
      confirmDismiss: (direction) async {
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
        // Mark as deleting immediately so the Dismissible is removed from tree
        setState(() => _deletingIds.add(guest.id));
        final repo = ref.read(guestRepositoryProvider);
        try {
          await repo.deleteById(guest.id);
          ref.invalidate(filteredGuestListProvider);
          ref.invalidate(filteredGuestCountProvider);
          ref.invalidate(guestListProvider);
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('${guest.nama} dihapus')));
          }
        } catch (e) {
          debugPrint('Failed to delete guest: $e');
          if (mounted) setState(() => _deletingIds.remove(guest.id));
          if (context.mounted) {
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
          }
        }
      },
      child: GuestTile(
        guest: guest,
        onTap: () {
          context.push('/guest-detail', extra: {'guest': guest});
        },
        onLongPress: () {
          setState(() {
            _selectionMode = true;
            _selectedIds.add(guest.id);
          });
        },
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onDeleted;

  const _FilterChip({required this.label, required this.onDeleted});

  @override
  Widget build(BuildContext context) {
    return InputChip(
      label: Text(label),
      onDeleted: onDeleted,
      deleteIcon: const Icon(Icons.close, size: 16),
      visualDensity: VisualDensity.compact,
    );
  }
}
