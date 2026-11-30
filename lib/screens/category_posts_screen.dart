import 'package:flutter/material.dart';

import '../models/post.dart';
import '../services/firestore_service.dart';
import '../services/post_service.dart';
import '../theme/app_theme.dart';
import '../widgets/post_grid.dart';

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
      appBar: AppBar(title: Text(widget.category)),
      body: FutureBuilder<_CategoryData>(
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
            return const Center(child: CircularProgressIndicator());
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
    );
  }

  Widget _buildStyleHeader(_StyleInfo style) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 24, 20, 22),
      decoration: const BoxDecoration(
        color: Color(0xFFF6E3DC),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            style.title,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 28,
              fontWeight: FontWeight.w800,
              height: 1.15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            style.subtitle,
            style: const TextStyle(
              color: AppColors.muted,
              fontSize: 14,
              height: 1.4,
            ),
          ),
        ],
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
        backgroundColor: Colors.white,
        selectedColor: const Color(0xFFF3B5AE),
        labelStyle: TextStyle(
          color: selected ? AppColors.ink : AppColors.muted,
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

const _styles = <String, _StyleInfo>{
  '傳統手繪': _StyleInfo(
    title: 'Traditional Art',
    subtitle: 'Explore traditional hand-painted artworks',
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
    title: 'Paint & Pigment',
    subtitle: 'Explore artworks made with paints and pigments',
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
    title: 'Digital Art',
    subtitle: 'Explore artworks created with digital tools',
    techniques: ['3D數位雕刻', '像素畫', '向量繪圖', '數位插畫', '電繪'],
  ),
  '版畫印刷': _StyleInfo(
    title: 'Printmaking',
    subtitle: 'Explore artworks made through printmaking',
    techniques: ['木刻版畫', '石版畫', '絲網印刷畫', '美柔汀版畫', '銅版畫'],
  ),
  '特殊技法': _StyleInfo(
    title: 'Special Techniques',
    subtitle: 'Explore artworks made with special techniques',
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
