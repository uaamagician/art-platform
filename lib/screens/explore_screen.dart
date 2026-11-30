import 'package:flutter/material.dart';

import '../services/category_service.dart';
import '../theme/app_theme.dart';
import '../widgets/commission_list.dart';
import '../widgets/consult_list.dart';
import '../widgets/creator_directory.dart';
import '../widgets/message_view.dart';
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

  // TODO(探索)：改成依最近作品算出的熱門標籤。
  static const _sampleTags = ['鉛筆素描', '靜物', '電繪', '角色設計'];

  final _search = TextEditingController();
  final _visited = <int>{0};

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
      appBar: AppBar(title: const Text('探索')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              decoration: pillInputDecoration('搜尋標題、創作者、#標籤').copyWith(
                enabledBorder: const FieldBorder(
                  borderRadius: BorderRadius.all(Radius.circular(24)),
                  borderSide: BorderSide(color: AppColors.line),
                ),
              ),
              onSubmitted: _openSearch,
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _sampleTags.length + 1,
              separatorBuilder: (context, index) => const SizedBox(width: 8),
              itemBuilder: (context, i) {
                if (i == 0) {
                  return const Center(
                    child: Text('熱門',
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
                  );
                }
                final tag = _sampleTags[i - 1];
                return ActionChip(
                  label: Text('#$tag'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _openSearch('#$tag'),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
            child: SegmentTabs(
              labels: _tabs,
              selected: _tab,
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
                _visited.contains(0) ? const _CategoryGrid() : const SizedBox.shrink(),
                _visited.contains(1) ? const CreatorDirectory() : const SizedBox.shrink(),
                _visited.contains(2) ? const CommissionList() : const SizedBox.shrink(),
                _visited.contains(3) ? const ConsultList() : const SizedBox.shrink(),
              ],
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
  late Future<List<String>> _future = CategoryService().names();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<String>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return MessageView.loadError(
            onRetry: () => setState(() {
              _future = CategoryService().names();
            }),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final names = snapshot.data!;
        if (names.isEmpty) return const Center(child: Text('尚未設定分類'));

        return GridView.builder(
          padding: EdgeInsets.fromLTRB(16, 8, 16, MediaQuery.paddingOf(context).bottom + 16),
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
              color: AppColors.tileTints[index % AppColors.tileTints.length],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: const BorderSide(color: AppColors.line),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (context) => CategoryPostsScreen(category: name)),
                ),
                child: Stack(
                  children: [
                    Positioned(
                      right: 4,
                      bottom: -22,
                      child: Text(
                        name.isNotEmpty ? name[0] : '',
                        style: const TextStyle(
                          fontSize: 88,
                          fontWeight: FontWeight.w900,
                          color: AppColors.text,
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
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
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
