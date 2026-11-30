import 'package:flutter/material.dart';

import '../widgets/coming_soon.dart';
import '../widgets/demo_post_grid.dart';

/// 搜尋結果（框架）：創作者在上、作品在下。
///
/// TODO(探索)：依 [query] 搜尋標題、創作者、#標籤（PostService.fetchByTag 可以查單一標籤）；
/// 開頭是 # 時只顯示作品；套用 ContentFilterService 的過濾；
/// 沒有結果時用 MessageView 顯示「找不到符合的作品」。
class SearchResultsScreen extends StatelessWidget {
  final String query;

  const SearchResultsScreen({super.key, required this.query});

  static const _heading = TextStyle(fontSize: 15, fontWeight: FontWeight.w800);

  @override
  Widget build(BuildContext context) {
    final hashtag = query.startsWith('#') || query.startsWith('＃');

    return Scaffold(
      appBar: AppBar(title: Text(query)),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const DemoBanner(),
          if (!hashtag) ...const [
            Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Text('創作者', style: _heading),
            ),
            DemoPersonRow(name: 'Bob 陳', bio: '素描與水彩，每天一張'),
            Divider(height: 24),
          ],
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text('作品', style: _heading),
          ),
          const DemoPostGrid(),
        ],
      ),
    );
  }
}
