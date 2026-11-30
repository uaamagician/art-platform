import 'package:flutter/material.dart';

import '../widgets/coming_soon.dart';

/// 粉絲／追蹤中列表（框架）。
///
/// TODO(個人中心)：依 uid 讀取 profiles/{uid}/followers 或 following，
/// 再用 ProfileService.fetchProfiles 拿名字和頭像；每一列放 FollowButton，空的時候顯示提示。
class FollowListScreen extends StatelessWidget {
  final String uid;
  final bool followers;

  const FollowListScreen({super.key, required this.uid, required this.followers});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(followers ? '粉絲' : '追蹤中')),
      body: ListView(
        children: const [
          DemoBanner(),
          DemoPersonRow(name: 'Bob 陳', bio: '素描與水彩，每天一張'),
          Divider(height: 1, indent: 76),
          DemoPersonRow(name: 'Carol 王', bio: '角色設計 / 接稿中'),
        ],
      ),
    );
  }
}
