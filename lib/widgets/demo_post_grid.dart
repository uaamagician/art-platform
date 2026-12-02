import 'package:material_ui/material_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import '../models/post.dart';
import 'coming_soon.dart';
import 'post_card.dart';

/// 示範用的兩欄作品牆。接上資料後改用 post_grid.dart 的 PostMasonry 或 PostGrid。
class DemoPostGrid extends StatelessWidget {
  const DemoPostGrid({super.key});

  static const _samples = [
    ('窗邊的靜物', 'Bob 陳', 0.85),
    ('海邊速寫', 'Bob 陳', 1.25),
    ('午後人像', 'Carol 王', 1.2),
    ('手部練習', 'Alice 林', 0.9),
  ];

  @override
  Widget build(BuildContext context) {
    return MasonryGridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(8),
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      itemCount: _samples.length,
      itemBuilder: (context, index) {
        final (title, author, ratio) = _samples[index];
        return PostCard(
          post: Post(
            id: 'sample$index',
            userId: '',
            userName: author,
            userPhotoUrl: '',
            userBio: '',
            title: title,
            description: '',
            imageUrls: const [],
            attachments: const [],
            category: '',
            tags: const [],
            isNsfw: false,
            isAiGenerated: false,
            likesCount: 0,
            commentsCount: 0,
            aspectRatio: ratio,
            createdAt: null,
          ),
          onTap: () => showComingSoon(context),
        );
      },
    );
  }
}
