import 'package:flutter_test/flutter_test.dart';
import 'package:supplier_visitor_app/models/paged_result.dart';

void main() {
  group('PagedResult', () {
    test('stores cursor and hasMore state cleanly for lazy pagination', () {
      const page1 = PagedResult<String>(
        items: ['a', 'b', 'c'],
        cursor: 'c',
        hasMore: true,
      );
      expect(page1.items.length, 3);
      expect(page1.cursor, 'c');
      expect(page1.hasMore, isTrue);

      const lastPage = PagedResult<String>(
        items: ['d'],
        cursor: 'd',
        hasMore: false,
      );
      expect(lastPage.hasMore, isFalse);
    });
  });
}
