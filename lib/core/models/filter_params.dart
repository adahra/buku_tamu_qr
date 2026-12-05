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
    this.limit,
    this.offset,
    this.sortBy = SortField.scannedAt,
    this.sortAsc = false,
  });

  FilterParams copyWith({
    String? searchQuery,
    bool? kehadiranFilter,
    DateTime? dateRangeStart,
    DateTime? dateRangeEnd,
    bool? noMejaFilter,
    int? limit,
    int? offset,
    SortField? sortBy,
    bool? sortAsc,
  }) {
    return FilterParams(
      searchQuery: searchQuery ?? this.searchQuery,
      kehadiranFilter: kehadiranFilter ?? this.kehadiranFilter,
      dateRangeStart: dateRangeStart ?? this.dateRangeStart,
      dateRangeEnd: dateRangeEnd ?? this.dateRangeEnd,
      noMejaFilter: noMejaFilter ?? this.noMejaFilter,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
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
    limit,
    offset,
    sortBy,
    sortAsc,
  );

  @override
  String toString() {
    return 'FilterParams(searchQuery: $searchQuery, kehadiranFilter: $kehadiranFilter, '
        'dateRangeStart: $dateRangeStart, dateRangeEnd: $dateRangeEnd, '
        'noMejaFilter: $noMejaFilter, limit: $limit, offset: $offset, '
        'sortBy: $sortBy, sortAsc: $sortAsc)';
  }
}
