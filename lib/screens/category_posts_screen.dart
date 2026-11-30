import 'package:flutter/material.dart';

import '../widgets/coming_soon.dart';
import '../widgets/demo_post_grid.dart';

/// 分類作品頁（框架）。
///
/// TODO(探索)：用 PostListLoader 搭配 PostService().fetchByCategory(category)
/// 換掉示範作品牆。
class CategoryPostsScreen extends StatelessWidget {
  final String category;

  const CategoryPostsScreen({super.key, required this.category});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(category)),
      body: ListView(children: const [DemoBanner(), DemoPostGrid()]),
    );
  }
}
