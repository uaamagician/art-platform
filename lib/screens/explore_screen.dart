import 'package:flutter/material.dart';

import '../services/category_service.dart';
import '../services/post_service.dart';
import '../theme/app_theme.dart';
import '../widgets/commission_list.dart';
import '../widgets/consult_list.dart';
import '../widgets/creator_directory.dart';
import '../widgets/segment_tabs.dart';
import 'category_posts_screen.dart';
import 'search_results_screen.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key});

  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  static const _tabs = ['分類', '創作者', '委託', '改圖'];

  final _search = TextEditingController();
  final _visited = <int>{0};
  late final Future<List<String>> _trending = PostService().trendingTags();

  int _tab = 0;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _openSearch(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => SearchResultsScreen(query: q)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: const Color(0xFFFFF0F0),
        child: SafeArea(
          child: Column(
            children: [
              _buildHero(),
              _buildTrendingTags(),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                child: SegmentTabs(
                  labels: _tabs,
                  selected: _tab,
                  backgroundColor: const Color(0xFFFFDCDD),
                  selectedColor: const Color(0xFFFFA3A8),
                  selectedTextColor: AppColors.ink,
                  unselectedTextColor: const Color(0xFF665B5B),
                  onChanged: (i) => setState(() {
                    _tab = i;
                    _visited.add(i);
                  }),
                ),
              ),
              Expanded(
                child: IndexedStack(
                  index: _tab,
                  children: [
                    _visited.contains(0)
                        ? const _CategoryGrid()
                        : const SizedBox.shrink(),
                    _visited.contains(1)
                        ? const CreatorDirectory()
                        : const SizedBox.shrink(),
                    _visited.contains(2)
                        ? const CommissionList()
                        : const SizedBox.shrink(),
                    _visited.contains(3)
                        ? const ConsultList()
                        : const SizedBox.shrink(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return SizedBox(
      height: 128,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Color(0xFFF9B48C),
                  Color(0xFFF9D1C9),
                  Color(0xFFB9DDF0),
                  Color(0xFFE5C8D9),
                ],
              ),
            ),
          ),
          Positioned(
            top: -34,
            right: -14,
            child: _paintBlob(const Color(0x66A8D9EE), 150),
          ),
          Positioned(
            top: 26,
            left: 90,
            child: _paintBlob(const Color(0x55FFF2B0), 110),
          ),
          Positioned(
            top: 7,
            left: 18,
            child: Text(
              'Artisica',
              style: TextStyle(
                color: AppColors.ink,
                fontFamily: 'serif',
                fontSize: 38,
                letterSpacing: 1.4,
                shadows: [
                  Shadow(
                    color: Colors.white.withValues(alpha: 0.45),
                    blurRadius: 12,
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 8,
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: '搜尋作品、創作者、#標籤',
                isDense: true,
                prefixIcon: const Icon(Icons.search, size: 21),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(24),
                  borderSide: const BorderSide(color: Color(0xFFFFA3A8)),
                ),
              ),
              onSubmitted: _openSearch,
            ),
          ),
        ],
      ),
    );
  }

  Widget _paintBlob(Color color, double size) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: color,
      shape: BoxShape.circle,
      boxShadow: [BoxShadow(color: color, blurRadius: 30, spreadRadius: 8)],
    ),
  );
  Widget _buildTrendingTags() {
    return FutureBuilder<List<String>>(
      future: _trending,
      builder: (context, snapshot) {
        final tags = snapshot.data ?? const <String>[];
        if (tags.isEmpty) return const SizedBox(height: 42);
        return SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            itemCount: tags.length + 1,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              if (i == 0) {
                return const Center(
                  child: Text(
                    '熱門',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                );
              }
              final tag = tags[i - 1];
              return ActionChip(
                avatar: const Icon(
                  Icons.tag,
                  size: 15,
                  color: Color(0xFF5867E8),
                ),
                label: Text(tag),
                backgroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                onPressed: () => _openSearch('#$tag'),
              );
            },
          ),
        );
      },
    );
  }
}

class _CategoryGrid extends StatefulWidget {
  const _CategoryGrid();

  @override
  State<_CategoryGrid> createState() => _CategoryGridState();
}

class _CategoryGridState extends State<_CategoryGrid> {
  static const _tileColors = [
    Color(0xFFF6E3DC),
    Color(0xFFE2ECE4),
    Color(0xFFE3E8F3),
    Color(0xFFF3EBD5),
    Color(0xFFEBE1F0),
  ];

  late Future<List<String>> _future = CategoryService().names();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('讀取失敗，請確認網路連線'),
                const SizedBox(height: 12),
                ElevatedButton(
                  onPressed: () => setState(() {
                    _future = CategoryService().names();
                  }),
                  child: const Text('重試'),
                ),
              ],
            ),
          );
        }
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final names = snapshot.data!;
        if (names.isEmpty) return const Center(child: Text('尚未設定分類'));

        return GridView.builder(
          padding: const EdgeInsets.all(16),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 1.35,
          ),
          itemCount: names.length,
          itemBuilder: (context, index) {
            final name = names[index];
            return Material(
              color: _tileColors[index % _tileColors.length],
              borderRadius: BorderRadius.circular(20),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => CategoryPostsScreen(category: name),
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: -6,
                      bottom: -18,
                      child: Text(
                        name.isNotEmpty ? name[0] : '',
                        style: TextStyle(
                          fontSize: 86,
                          fontWeight: FontWeight.w900,
                          color: AppColors.ink.withValues(alpha: 0.07),
                          height: 1,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Text(
                          name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
