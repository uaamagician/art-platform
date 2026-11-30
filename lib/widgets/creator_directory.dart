import 'package:flutter/material.dart';

import 'coming_soon.dart';

/// 創作者名錄（框架）。
///
/// TODO(探索)：讀取 profiles（可依 postCount 排序），每一列換成真的頭像和 FollowButton，
/// 點下去打開 UserProfileScreen。
class CreatorDirectory extends StatelessWidget {
  const CreatorDirectory({super.key});

  static const _samples = [
    ('Bob 陳', '素描與水彩，每天一張'),
    ('Carol 王', '角色設計 / 接稿中'),
    ('Alice 林', '一句話讓大家認識你'),
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16),
      children: [
        const DemoBanner(),
        for (final (name, bio) in _samples) ...[
          DemoPersonRow(name: name, bio: bio),
          const Divider(height: 1, indent: 76),
        ],
      ],
    );
  }
}
