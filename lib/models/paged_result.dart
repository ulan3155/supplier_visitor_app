/// Generic cursor-based pagination envelope for Firestore & Supabase lazy loading.
class PagedResult<T> {
  const PagedResult({
    required this.items,
    required this.hasMore,
    this.cursor,
  });

  final List<T> items;
  final Object? cursor;
  final bool hasMore;
}
