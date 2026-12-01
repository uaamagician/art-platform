import 'package:flutter_test/flutter_test.dart';

import 'package:art_platform/services/search_history_service.dart';

void main() {
  test('moves a repeated query to the newest position', () {
    expect(
      SearchHistoryService.updatedHistory([
        'watercolor',
        'portrait',
      ], 'PORTRAIT'),
      ['PORTRAIT', 'watercolor'],
    );
  });

  test('keeps only the ten newest queries', () {
    final history = SearchHistoryService.updatedHistory(
      List.generate(10, (index) => 'query$index'),
      'newest',
    );

    expect(history, ['newest', ...List.generate(9, (index) => 'query$index')]);
    expect(history, hasLength(SearchHistoryService.maxEntries));
  });
}
