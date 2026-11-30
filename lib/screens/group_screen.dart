import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import '../widgets/auth_guard.dart';
import '../widgets/coming_soon.dart';
import '../widgets/message_view.dart';
import '../widgets/prompt_dialogs.dart';
import '../widgets/segment_tabs.dart';
import 'group_room_screen.dart';

typedef _SampleGroup = ({String name, String preview, int members, String time});

/// 群組列表（框架）。
///
/// TODO(群組)：讀取「我的群組」和「探索群組」、建立群組、加入群組。
/// 資料位置 groups，欄位看 models/group.dart，權限已經寫在 firestore.rules。
class GroupScreen extends StatefulWidget {
  const GroupScreen({super.key});

  @override
  State<GroupScreen> createState() => _GroupScreenState();
}

class _GroupScreenState extends State<GroupScreen> {
  static const List<_SampleGroup> _mine = [
    (name: '速寫小聚', preview: '歡迎新朋友', members: 3, time: '15 分鐘前'),
    (name: '水彩日常', preview: '本週主題：雨天', members: 8, time: '2 小時前'),
  ];
  static const List<_SampleGroup> _others = [
    (name: 'Live2D 研究室', preview: '每週五晚上交流', members: 5, time: '昨天'),
  ];

  int _tab = 0;

  Future<void> _create() async {
    final input = await showCreateGroupDialog(context);
    if (input != null && mounted) showComingSoon(context);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: AuthService().authStateChanges,
      initialData: AuthService().currentUser,
      builder: (context, snapshot) {
        if (snapshot.data == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('群組')),
            body: MessageView(
              text: '登入後就能加入群組，一起聊天、一起在白板上畫畫',
              actionLabel: '登入',
              onAction: () => ensureSignedIn(context),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: const Text('群組'),
            actions: [TextButton(onPressed: _create, child: const Text('建立'))],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: SegmentTabs(
                  labels: const ['我的群組', '探索群組'],
                  selected: _tab,
                  onChanged: (i) => setState(() => _tab = i),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 16),
                  children: [
                    const DemoBanner(),
                    for (var i = 0; i < (_tab == 0 ? _mine : _others).length; i++)
                      _tile((_tab == 0 ? _mine : _others)[i], i + _tab * 2),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _tile(_SampleGroup g, int tint) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      decoration: cardDecoration(radius: 20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: _tab == 0
            ? () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) =>
                        GroupRoomScreen(name: g.name, memberCount: g.members),
                  ),
                )
            : () => showComingSoon(context),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.tileTints[tint % AppColors.tileTints.length],
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.line),
                ),
                child: Text(g.name.characters.first,
                    style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 4),
                    Text(g.preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppColors.faint)),
                  ],
                ),
              ),
              if (_tab == 1)
                const DemoPill('加入')
              else
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('${g.members} 人',
                        style: const TextStyle(fontSize: 12, color: AppColors.faint)),
                    const SizedBox(height: 4),
                    Text(g.time, style: const TextStyle(fontSize: 11, color: AppColors.faint)),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
