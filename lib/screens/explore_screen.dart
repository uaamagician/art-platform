import 'dart:async';
import 'dart:math' as math;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../services/category_service.dart';
import '../services/post_service.dart';
import '../services/search_history_service.dart';
import '../theme/app_theme.dart';
import '../widgets/commission_list.dart';
import '../widgets/consult_list.dart';
import '../widgets/creator_directory.dart';
import '../widgets/faded_cover_background.dart';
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
  final _searchFocus = FocusNode();
  final _searchHistoryService = SearchHistoryService();
  final _visited = <int>{0};
  late Future<List<TrendingTag>> _trending;

  int _tab = 0;
  List<String> _searchHistory = const [];
  bool _showSearchHistory = false;
  bool _loadingSearchHistory = false;
  bool _searchHistoryFailed = false;

  @override
  void initState() {
    super.initState();
    _trending = PostService().trendingTags();
    _search.addListener(_onSearchChanged);
    _searchFocus.addListener(_onSearchFocusChanged);
  }

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    _searchFocus.removeListener(_onSearchFocusChanged);
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _onSearchChanged() {
    if (_showSearchHistory && mounted) setState(() {});
  }

  void _onSearchFocusChanged() {
    if (!mounted) return;
    final focused = _searchFocus.hasFocus;
    setState(() => _showSearchHistory = focused);
    if (focused) unawaited(_loadSearchHistory());
  }

  Future<void> _loadSearchHistory() async {
    if (_loadingSearchHistory) return;
    setState(() {
      _loadingSearchHistory = true;
      _searchHistoryFailed = false;
    });
    try {
      final history = await _searchHistoryService.recentSearches();
      if (!mounted) return;
      setState(() => _searchHistory = history);
    } on FirebaseException {
      if (!mounted) return;
      setState(() => _searchHistoryFailed = true);
    } finally {
      if (mounted) setState(() => _loadingSearchHistory = false);
    }
  }

  void _openSearch(String query) {
    final q = query.trim();
    if (q.isEmpty) return;
    _search.text = q;
    _searchFocus.unfocus();
    setState(() => _showSearchHistory = false);
    unawaited(_recordSearch(q));
    Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => SearchResultsScreen(query: q)),
    );
  }

  Future<void> _recordSearch(String query) async {
    try {
      final history = await _searchHistoryService.recordSearch(query);
      if (mounted && history.isNotEmpty) {
        setState(() => _searchHistory = history);
      }
    } on FirebaseException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('搜尋已開啟，但搜尋紀錄同步失敗，請檢查網路')));
    }
  }

  Future<void> _clearSearchHistory() async {
    try {
      await _searchHistoryService.clear();
      if (mounted) setState(() => _searchHistory = const []);
    } on FirebaseException {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('清除搜尋紀錄失敗，請稍後再試')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        color: AppColors.paper,
        child: SafeArea(
          child: Column(
            children: [
              _buildHero(showTrendingTags: !_showSearchHistory),
              if (_showSearchHistory)
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: _buildSearchHistory(),
                  ),
                )
              else ...[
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
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHero({required bool showTrendingTags}) {
    const coverHeight = 170.0;
    final headerHeight = showTrendingTags ? coverHeight : 128.0;
    return SizedBox(
      height: headerHeight,
      child: ClipRect(
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: coverHeight,
              child: FadedCoverBackground(
                assetPath: 'assets/images/explore_cover.png',
              ),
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
                      color: Colors.white.withValues(alpha: 0.6),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            ),
            if (showTrendingTags)
              Positioned(
                top: 128,
                left: 0,
                right: 0,
                height: 42,
                child: _buildTrendingTags(),
              ),
            Positioned(
              left: 14,
              right: 14,
              bottom: showTrendingTags ? 50 : 8,
              child: TextField(
                controller: _search,
                focusNode: _searchFocus,
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: '搜尋作品、創作者、#標籤',
                  isDense: true,
                  prefixIcon: const Icon(Icons.search, size: 21),
                  suffixIcon: _showSearchHistory
                      ? TextButton(
                          onPressed: _searchFocus.unfocus,
                          child: const Text('取消'),
                        )
                      : null,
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
      ),
    );
  }

  Widget _buildTrendingTags() {
    return FutureBuilder<List<TrendingTag>>(
      future: _trending,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return SizedBox(
            height: 42,
            child: TextButton(
              onPressed: () => setState(() {
                _trending = PostService().trendingTags();
              }),
              child: const Text('熱門標籤載入失敗，點擊重試'),
            ),
          );
        }
        final tags = snapshot.data ?? const <TrendingTag>[];
        if (tags.isEmpty) return const SizedBox(height: 42);
        return SizedBox(
          height: 42,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            itemCount: tags.length,
            separatorBuilder: (context, index) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final tag = tags[i];
              return ActionChip(
                avatar: CircleAvatar(
                  radius: 12,
                  backgroundColor: const Color(0xFFE9E9F8),
                  child: tag.thumbnailUrl.isEmpty
                      ? const Icon(
                          Icons.tag,
                          size: 15,
                          color: Color(0xFF5867E8),
                        )
                      : ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: tag.thumbnailUrl,
                            width: 24,
                            height: 24,
                            fit: BoxFit.cover,
                            errorWidget: (context, url, error) => const Icon(
                              Icons.tag,
                              size: 15,
                              color: Color(0xFF5867E8),
                            ),
                          ),
                        ),
                ),
                label: Text(tag.name),
                backgroundColor: Colors.white,
                visualDensity: VisualDensity.compact,
                onPressed: () => _openSearch('#${tag.name}'),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildSearchHistory() {
    if (!_showSearchHistory) return const SizedBox.shrink();
    final keyword = _search.text.trim().toLowerCase();
    final matches = _searchHistory
        .where((query) => query.toLowerCase().contains(keyword))
        .toList(growable: false);
    final height = math.min(
      240.0,
      math.max(80.0, 40.0 + matches.length * 44.0),
    );

    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '最近搜尋',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (_searchHistory.isNotEmpty)
                    TextButton(
                      onPressed: _clearSearchHistory,
                      child: const Text('清除'),
                    ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _loadingSearchHistory
                ? const Center(
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : _searchHistoryFailed
                ? Center(
                    child: TextButton(
                      onPressed: _loadSearchHistory,
                      child: const Text('讀取搜尋紀錄失敗，點擊重試'),
                    ),
                  )
                : matches.isEmpty
                ? Center(
                    child: Text(
                      _searchHistory.isEmpty &&
                              FirebaseAuth.instance.currentUser == null
                          ? '登入後可同步搜尋紀錄'
                          : keyword.isEmpty
                          ? '尚無搜尋紀錄'
                          : '沒有符合的搜尋紀錄',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: matches.length,
                    itemBuilder: (context, index) {
                      final query = matches[index];
                      return SizedBox(
                        height: 44,
                        child: ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.history,
                            size: 18,
                            color: AppColors.muted,
                          ),
                          title: Text(
                            query,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          onTap: () => _openSearch(query),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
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
            final coverAsset = categoryCoverAssets[name];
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
                    if (coverAsset != null)
                      Positioned.fill(
                        child: FadedCoverBackground(
                          assetPath: coverAsset,
                          blurred: false,
                          fadeToColor: false,
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          name,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.ink,
                            shadows: [
                              Shadow(
                                color: Colors.white.withValues(alpha: 0.8),
                                blurRadius: 10,
                              ),
                            ],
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
