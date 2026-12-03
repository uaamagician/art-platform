import 'package:flutter_test/flutter_test.dart';

import 'package:art_platform/utils/trending_tag_utils.dart';

void main() {
  test('ranks all tags by per-post use and search counts', () {
    final ranked = rankTrendingTags(
      postTags: [
        ['pencil', 'pencil'],
        ['digital'],
        ['pencil'],
        ['watercolor'],
      ],
      searchCounts: {'pencil': 1, 'digital': 2, 'paint': 4, 'unused': 0},
    );

    expect(ranked, [
      (name: 'paint', score: 4),
      (name: 'digital', score: 3),
      (name: 'pencil', score: 3),
      (name: 'watercolor', score: 1),
    ]);
  });

  test('includes recent-post tags without tag documents', () {
    final ranked = rankTrendingTags(
      postTags: [
        ['#Pencil Sketch'],
      ],
      searchCounts: const {},
    );

    expect(ranked, [(name: 'pencilsketch', score: 1)]);
  });
}
