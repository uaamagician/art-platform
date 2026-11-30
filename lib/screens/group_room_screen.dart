import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/group_chat_view.dart';
import '../widgets/group_members_view.dart';
import '../widgets/segment_tabs.dart';
import '../widgets/whiteboard_view.dart';

/// 群組房間：聊天／白板／成員三個分頁（框架）。
///
/// TODO(群組)：改成傳入群組 id，讀取群組資料；還不是成員時顯示「加入群組」畫面。
class GroupRoomScreen extends StatefulWidget {
  final String name;
  final int memberCount;

  const GroupRoomScreen({super.key, required this.name, required this.memberCount});

  @override
  State<GroupRoomScreen> createState() => _GroupRoomScreenState();
}

class _GroupRoomScreenState extends State<GroupRoomScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(widget.name),
            Text(
              '${widget.memberCount} 位成員',
              style: const TextStyle(
                  fontSize: 12, color: AppColors.sub, fontWeight: FontWeight.w400),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: SegmentTabs(
              labels: const ['聊天', '白板', '成員'],
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          ),
          Expanded(
            child: IndexedStack(
              index: _tab,
              children: const [GroupChatView(), WhiteboardView(), GroupMembersView()],
            ),
          ),
        ],
      ),
    );
  }
}
