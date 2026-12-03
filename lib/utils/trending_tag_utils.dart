import 'tag_utils.dart';

List<({String name, int score})> rankTrendingTags({
  required Iterable<Iterable<String>> postTags,
  required Map<String, int> searchCounts,
}) {
  final scores = <String, int>{};
  for (final tags in postTags) {
    for (final tag
        in tags.map(normalizeTag).where((tag) => tag.isNotEmpty).toSet()) {
      scores[tag] = (scores[tag] ?? 0) + 1;
    }
  }

  for (final entry in searchCounts.entries) {
    final tag = normalizeTag(entry.key);
    if (tag.isEmpty) continue;
    scores[tag] = (scores[tag] ?? 0) + entry.value;
  }

  final ranked = scores.entries.where((entry) => entry.value > 0).toList()
    ..sort((a, b) {
      final byScore = b.value.compareTo(a.value);
      return byScore != 0 ? byScore : a.key.compareTo(b.key);
    });

  return ranked
      .map((entry) => (name: entry.key, score: entry.value))
      .toList();
}
