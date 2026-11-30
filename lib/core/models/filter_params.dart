class FilterParams {
  final String? searchQuery;
  final bool? kehadiranFilter; // true = hadir, false = tidak hadir, null = semua
  final DateTime? dateRangeStart;
  final DateTime? dateRangeEnd;
  final bool? noMejaFilter; // true = punya no meja, false = tidak punya, null = semua
  final int? limit;
  final int? offset;

  const FilterParams({
    this.searchQuery,
    this.kehadiranFilter,
    this.dateRangeStart,
    this.dateRangeEnd,
    this.noMejaFilter,
    this.limit,
    this.offset,
  });

  FilterParams copyWith({
    String? searchQuery,
    bool? kehadiranFilter,
    DateTime? dateRangeStart,
    DateTime? dateRangeEnd,
    bool? noMejaFilter,
    int? limit,
    int? offset,
  }) {
    return FilterParams(
      searchQuery: searchQuery ?? this.searchQuery,
      kehadiranFilter: kehadiranFilter ?? this.kehadiranFilter,
      dateRangeStart: dateRangeStart ?? this.dateRangeStart,
      dateRangeEnd: dateRangeEnd ?? this.dateRangeEnd,
      noMejaFilter: noMejaFilter ?? this.noMejaFilter,
      limit: limit ?? this.limit,
      offset: offset ?? this.offset,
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
          offset == other.offset;

  @override
  int get hashCode => Object.hash(
        searchQuery,
        kehadiranFilter,
        dateRangeStart,
        dateRangeEnd,
        noMejaFilter,
        limit,
        offset,
      );

  @override
  String toString() {
    return 'FilterParams(searchQuery: $searchQuery, kehadiranFilter: $kehadiranFilter, '
        'dateRangeStart: $dateRangeStart, dateRangeEnd: $dateRangeEnd, '
        'noMejaFilter: $noMejaFilter, limit: $limit, offset: $offset)';
  }
}