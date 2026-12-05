import 'package:material_ui/material_ui.dart';

import '../models/group.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../theme/app_theme.dart';
import '../widgets/group_chat_view.dart';
import '../widgets/group_members_view.dart';
import '../widgets/whiteboard_view.dart';
import '../widgets/mascot.dart';

class GroupRoomScreen extends StatefulWidget {
  final String groupId;

  const GroupRoomScreen({super.key, required this.groupId});

  @override
  State<GroupRoomScreen> createState() => _GroupRoomScreenState();
}

class _GroupRoomScreenState extends State<GroupRoomScreen> {
  final _service = GroupService();
  int _tab = 0;
  bool _joining = false;

  Future<void> _join(Group group, String uid) async {
    setState(() => _joining = true);
    try {
      await _service.join(group.id, uid);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('加入失敗，請稍後再試')));
      }
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final uid = AuthService().currentUser?.uid;

    return StreamBuilder<Group?>(
      stream: _service.groupStream(widget.groupId),
      builder: (context, snapshot) {
        final group = snapshot.data;

        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: MascotNotice.sad('讀取失敗，請確認網路連線')),
          );
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            appBar: AppBar(),
            body: const MascotLoading(),
          );
        }
        if (group == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('這個群組已不存在')),
          );
        }
        if (uid == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('請先登入')),
          );
        }
        if (!group.isMember(uid)) return _joinPrompt(group, uid);

        return Scaffold(
          appBar: AppBar(
            title: Column(
              children: [
                Text(group.name),
                Text(
                  '${group.memberCount} 位成員',
                  style: TextStyle(
                    fontSize: 12,
                    color: context.appColors.muted,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
            // 聊天、白板、成員改成右上角的三個圖示，下面整塊都留給內容（白板可以畫比較大）。
            actions: [
              for (final (i, icon, selectedIcon, label) in const [
                (0, Icons.chat_bubble_outline, Icons.chat_bubble, '聊天'),
                (1, Icons.draw_outlined, Icons.draw, '白板'),
                (2, Icons.group_outlined, Icons.group, '成員'),
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: IconButton(
                    tooltip: label,
                    isSelected: _tab == i,
                    onPressed: () => setState(() => _tab = i),
                    style: IconButton.styleFrom(
                      backgroundColor: _tab == i ? context.appColors.cyanBg : null,
                    ),
                    icon: Icon(icon),
                    selectedIcon: Icon(selectedIcon, color: context.appColors.primary),
                  ),
                ),
              const SizedBox(width: 8),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: IndexedStack(
                  index: _tab,
                  children: [
                    GroupChatView(group: group),
                    WhiteboardView(group: group, uid: uid),
                    GroupMembersView(
                      group: group,
                      uid: uid,
                      onGone: () {
                        if (mounted) Navigator.of(context).pop();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _joinPrompt(Group group, String uid) {
    return Scaffold(
      appBar: AppBar(title: Text(group.name)),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                group.name,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '${group.memberCount} 位成員',
                style: TextStyle(color: context.appColors.muted),
              ),
              if (group.description.isNotEmpty) ...[
                const SizedBox(height: 16),
                Text(
                  group.description,
                  textAlign: TextAlign.center,
                  style: const TextStyle(height: 1.5),
                ),
              ],
              const SizedBox(height: 28),
              ElevatedButton(
                onPressed: _joining ? null : () => _join(group, uid),
                child: Text(_joining ? '加入中…' : '加入群組'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
