/// Field used to order the guest list.
enum SortField { scannedAt, nama, instansi, noMeja, createdAt }

class FilterParams {
  final String? searchQuery;
  final bool?
  kehadiranFilter; // true = hadir, false = tidak hadir, null = semua
  final DateTime? dateRangeStart;
  final DateTime? dateRangeEnd;
  final bool?
  noMejaFilter; // true = punya no meja, false = tidak punya, null = semua
  final String?
  instansiFilter; // null = semua instansi, selain itu cocok persis
  final int? limit;
  final int? offset;
  final SortField sortBy;
  final bool sortAsc;

  const FilterParams({
    this.searchQuery,
    this.kehadiranFilter,
    this.dateRangeStart,
    this.dateRangeEnd,
    this.noMejaFilter,
    this.instansiFilter,
    this.limit,
    this.offset,
    this.sortBy = SortField.scannedAt,
    this.sortAsc = false,
  });

  static const Object _unset = Object();

  /// Salin dengan nilai baru. Field nullable bisa di-null-kan secara eksplisit
  /// (mis. `copyWith(instansiFilter: null)`) berkat sentinel [_unset].
  FilterParams copyWith({
    Object? searchQuery = _unset,
    Object? kehadiranFilter = _unset,
    Object? dateRangeStart = _unset,
    Object? dateRangeEnd = _unset,
    Object? noMejaFilter = _unset,
    Object? instansiFilter = _unset,
    Object? limit = _unset,
    Object? offset = _unset,
    SortField? sortBy,
    bool? sortAsc,
  }) {
    return FilterParams(
      searchQuery: identical(searchQuery, _unset)
          ? this.searchQuery
          : searchQuery as String?,
      kehadiranFilter: identical(kehadiranFilter, _unset)
          ? this.kehadiranFilter
          : kehadiranFilter as bool?,
      dateRangeStart: identical(dateRangeStart, _unset)
          ? this.dateRangeStart
          : dateRangeStart as DateTime?,
      dateRangeEnd: identical(dateRangeEnd, _unset)
          ? this.dateRangeEnd
          : dateRangeEnd as DateTime?,
      noMejaFilter: identical(noMejaFilter, _unset)
          ? this.noMejaFilter
          : noMejaFilter as bool?,
      instansiFilter: identical(instansiFilter, _unset)
          ? this.instansiFilter
          : instansiFilter as String?,
      limit: identical(limit, _unset) ? this.limit : limit as int?,
      offset: identical(offset, _unset) ? this.offset : offset as int?,
      sortBy: sortBy ?? this.sortBy,
      sortAsc: sortAsc ?? this.sortAsc,
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FilterParams &&
          runtimeType == other.runtimeType &&
          searchQuery == other.searchQuery &&
          kehadiranFilter == other.kehadiranFilter &&
          dateRangeStart == other.dateRangeStart &&
          dateRangeEnd == other.dateRangeEnd &&
          noMejaFilter == other.noMejaFilter &&
          instansiFilter == other.instansiFilter &&
          limit == other.limit &&
          offset == other.offset &&
          sortBy == other.sortBy &&
          sortAsc == other.sortAsc;

  @override
  int get hashCode => Object.hash(
    searchQuery,
    kehadiranFilter,
    dateRangeStart,
    dateRangeEnd,
    noMejaFilter,
    instansiFilter,
    limit,
    offset,
    sortBy,
    sortAsc,
  );

  @override
  String toString() {
    return 'FilterParams(searchQuery: $searchQuery, kehadiranFilter: $kehadiranFilter, '
        'dateRangeStart: $dateRangeStart, dateRangeEnd: $dateRangeEnd, '
        'noMejaFilter: $noMejaFilter, instansiFilter: $instansiFilter, '
        'limit: $limit, offset: $offset, '
        'sortBy: $sortBy, sortAsc: $sortAsc)';
  }
}
