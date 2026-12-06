import 'package:material_ui/material_ui.dart';

import '../models/post.dart';
import '../services/firestore_service.dart';
import '../services/post_service.dart';
import '../theme/app_theme.dart';
import '../widgets/faded_cover_background.dart';
import '../widgets/post_grid.dart';
import '../widgets/mascot.dart';

class CategoryPostsScreen extends StatefulWidget {
  final String category;

  const CategoryPostsScreen({super.key, required this.category});

  @override
  State<CategoryPostsScreen> createState() => _CategoryPostsScreenState();
}

class _CategoryPostsScreenState extends State<CategoryPostsScreen> {
  late Future<_CategoryData> _dataFuture;
  String? _selectedTag;

  _StyleInfo get _style =>
      _styles[widget.category] ??
      _StyleInfo(
        title: widget.category,
        subtitle: 'Explore artworks in this style',
        techniques: const [],
      );

  @override
  void initState() {
    super.initState();
    _dataFuture = _load();
  }

  Future<_CategoryData> _load() async {
    final posts = await PostService().fetchByCategory(widget.category);
    final tagsSnapshot = await appFirestore
        .collection('tags')
        .where('type', isEqualTo: 'medium')
        .get();
    final existingTags = tagsSnapshot.docs
        .map((doc) => doc.data()['name'])
        .whereType<String>()
        .toSet();
    final techniques = _style.techniques
        .where(existingTags.contains)
        .toList(growable: false);
    return _CategoryData(posts: posts, techniques: techniques);
  }

  Future<void> _reload() async {
    final next = _load();
    setState(() {
      _dataFuture = next;
      _selectedTag = null;
    });
    try {
      await next;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('重新載入失敗，請稍後再試')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final style = _style;
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: FutureBuilder<_CategoryData>(
          future: _dataFuture,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('風格內容載入失敗，請檢查網路後重試'),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _reload, child: const Text('重新載入')),
                    ],
                  ),
                ),
              );
            }
            if (!snapshot.hasData) {
              return const MascotLoading();
            }

            final data = snapshot.data!;
            final visiblePosts = _selectedTag == null
                ? data.posts
                : data.posts
                      .where((post) => post.tags.contains(_selectedTag))
                      .toList();

            return Column(
              children: [
                _buildStyleHeader(style),
                _buildTechniqueTags(data.techniques),
                Expanded(
                  child: PostGrid(
                    posts: visiblePosts,
                    onRefresh: _reload,
                    stylePostCards: true,
                    emptyText: _selectedTag == null ? '這個分類還沒有作品' : '這個畫法還沒有作品',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildStyleHeader(_StyleInfo style) {
    final coverAsset = categoryCoverAssets[widget.category];
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      child: SizedBox(
        width: double.infinity,
        height: 150,
        child: Stack(
          children: [
            if (coverAsset == null)
              Positioned.fill(child: ColoredBox(color: context.appColors.tint))
            else
              Positioned.fill(
                child: FadedCoverBackground(assetPath: coverAsset),
              ),
            Positioned(
              top: 0,
              left: 4,
              child: IconButton(
                tooltip: '返回',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.arrow_back, color: context.appColors.ink),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 48, 20, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    style.title,
                    style: TextStyle(
                      color: context.appColors.ink,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                      shadows: [
                        Shadow(
                          color: Colors.white.withValues(alpha: 0.75),
                          blurRadius: 12,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    style.subtitle,
                    style: TextStyle(
                      color: context.appColors.ink,
                      fontSize: 14,
                      height: 1.4,
                      shadows: [
                        Shadow(
                          color: Colors.white.withValues(alpha: 0.25),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTechniqueTags(List<String> techniques) {
    return SizedBox(
      height: 56,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          _techniqueChip('全部', null),
          for (final technique in techniques)
            _techniqueChip(technique, technique),
        ],
      ),
    );
  }

  Widget _techniqueChip(String label, String? tag) {
    final selected = _selectedTag == tag;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        showCheckmark: false,
        backgroundColor: context.appColors.card,
        selectedColor: context.appColors.toggleSelected,
        labelStyle: TextStyle(
          color: selected
              ? context.appColors.onToggleSelected
              : context.appColors.muted,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        onSelected: (_) => setState(() => _selectedTag = tag),
      ),
    );
  }
}

class _CategoryData {
  final List<Post> posts;
  final List<String> techniques;

  const _CategoryData({required this.posts, required this.techniques});
}

class _StyleInfo {
  final String title;
  final String subtitle;
  final List<String> techniques;

  const _StyleInfo({
    required this.title,
    required this.subtitle,
    required this.techniques,
  });
}

const categoryCoverAssets = <String, String>{
  '傳統手繪': 'assets/images/explore_styles/s1.png',
  '顏料繪畫': 'assets/images/explore_styles/s2.png',
  '數位繪圖': 'assets/images/explore_styles/s3.png',
  '版畫印刷': 'assets/images/explore_styles/s4.png',
  '特殊技法': 'assets/images/explore_styles/s5.png',
};

const _styles = <String, _StyleInfo>{
  '傳統手繪': _StyleInfo(
    title: '傳統手繪',
    subtitle: '以鉛筆、色彩與傳統媒材創作的作品',
    techniques: [
      '代針筆畫',
      '原子筆畫',
      '炭筆素描',
      '炭精筆畫',
      '粉筆畫',
      '粉蠟筆畫',
      '色粉畫',
      '色鉛筆畫',
      '蠟筆畫',
      '鉛筆素描',
      '鋼筆畫',
      '麥克筆畫',
      '針筆點繪',
    ],
  ),
  '顏料繪畫': _StyleInfo(
    title: '顏料繪畫',
    subtitle: '以水彩、油畫等顏料媒材創作的作品',
    techniques: [
      '乾壁畫',
      '壓克力畫',
      '岩彩畫',
      '彩墨畫',
      '水墨畫',
      '水彩畫',
      '油畫',
      '濕壁畫',
      '膠彩畫',
      '蛋彩畫',
    ],
  ),
  '數位繪圖': _StyleInfo(
    title: '數位繪圖',
    subtitle: '使用數位工具創作的作品',
    techniques: ['3D數位雕刻', '像素畫', '向量繪圖', '數位插畫', '電繪'],
  ),
  '版畫印刷': _StyleInfo(
    title: '版畫印刷',
    subtitle: '運用各式版畫與印刷技法創作的作品',
    techniques: ['木刻版畫', '石版畫', '絲網印刷畫', '美柔汀版畫', '銅版畫'],
  ),
  '特殊技法': _StyleInfo(
    title: '特殊技法',
    subtitle: '運用多元媒材與特殊技法完成的作品',
    techniques: [
      '刮畫',
      '噴槍畫',
      '噴漆畫',
      '指甲油畫',
      '沙畫',
      '流體畫',
      '烙畫',
      '玻璃彩繪',
      '琺瑯彩繪',
      '硃砂畫',
      '馬賽克鑲嵌畫',
      '酒精墨水畫',
    ],
  ),
};
