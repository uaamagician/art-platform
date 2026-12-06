import 'package:material_ui/material_ui.dart';

import '../models/group.dart';
import '../models/user_profile.dart';
import '../screens/user_profile_screen.dart';
import '../services/group_service.dart';
import 'group_extras.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

/// Member list with the owner's controls (remove members, disband) and leave for everyone else.
class GroupMembersView extends StatefulWidget {
  final Group group;
  final String uid;

  /// Called after the user leaves or the group is disbanded.
  final VoidCallback onGone;

  const GroupMembersView({
    super.key,
    required this.group,
    required this.uid,
    required this.onGone,
  });

  @override
  State<GroupMembersView> createState() => _GroupMembersViewState();
}

class _GroupMembersViewState extends State<GroupMembersView> {
  final _service = GroupService();

  late Future<Map<String, UserProfile>> _profiles = ProfileService()
      .fetchProfiles(widget.group.memberIds);
  late String _memberKey = widget.group.memberIds.join(',');

  bool get _isOwner => widget.group.ownerId == widget.uid;
  bool get _canManage => widget.group.canManage(widget.uid);

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('操作失敗，請稍後再試')));
      }
    }
  }

  /// 服主、管理員才看得到：誰可以畫畫、鎖定白板。
  Widget _paintSettings(Group group) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      decoration: BoxDecoration(
        color: context.appColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.appColors.line),
      ),
      // 讓裡面的開關自己畫水波紋，不被外框的底色蓋住。
      child: Material(
        type: MaterialType.transparency,
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('白板權限', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text('誰可以畫畫', style: TextStyle(fontSize: 12, color: context.appColors.muted)),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final p in DrawPolicy.values)
                ChoiceChip(
                  label: Text(p.label),
                  selected: group.drawPolicy == p,
                  showCheckmark: false,
                  onSelected: (_) => _run(() => _service.setDrawPolicy(group.id, p)),
                ),
            ],
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('鎖定白板'),
            subtitle: const Text('鎖定後只有服主和管理員能畫', style: TextStyle(fontSize: 12)),
            value: group.locked,
            onChanged: (v) => _run(() => _service.setLocked(group.id, v)),
          ),
          if (group.paintBannedIds.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                '被禁止畫畫：${group.paintBannedIds.where(group.memberIds.contains).length} 人（在下面的成員選單可以恢復）',
                style: TextStyle(fontSize: 12, color: context.appColors.muted),
              ),
            ),
        ],
      ),
      ),
    );
  }

  Widget _badge(String text, Color bg, Color fg) => Container(
        margin: const EdgeInsets.only(left: 6),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
        child: Text(text, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700)),
      );

  Widget? _memberMenu(String id, String name) {
    final group = widget.group;
    if (!group.canModerate(widget.uid, id)) return null;
    final role = group.roleOf(id);
    final banned = group.isPaintBanned(id);
    return PopupMenuButton<String>(
      tooltip: '管理',
      icon: const Icon(Icons.more_horiz),
      onSelected: (v) {
        switch (v) {
          case 'admin':
            _run(() => _service.setRole(group.id, id, GroupRole.admin));
          case 'member':
            _run(() => role == GroupRole.admin
                ? _service.removeAdmin(group.id, id)
                : _service.setRole(group.id, id, GroupRole.member));
          case 'guest':
            _run(() => role == GroupRole.admin
                ? _service.removeAdmin(group.id, id, to: GroupRole.guest)
                : _service.setRole(group.id, id, GroupRole.guest));
          case 'ban':
            _run(() => _service.setPaintBanned(group.id, id, !banned));
          case 'kick':
            _confirm('移出 $name？', '對方會立刻失去聊天室與白板的存取權。',
                () => _service.kick(group.id, id));
        }
      },
      itemBuilder: (context) => [
        if (_isOwner && role != GroupRole.admin)
          const PopupMenuItem(value: 'admin', child: Text('設為管理員')),
        if (role != GroupRole.member) const PopupMenuItem(value: 'member', child: Text('設為成員')),
        if (role != GroupRole.guest) const PopupMenuItem(value: 'guest', child: Text('設為訪客')),
        if (role != GroupRole.admin)
          PopupMenuItem(value: 'ban', child: Text(banned ? '恢復畫畫' : '禁止畫畫')),
        PopupMenuItem(
          value: 'kick',
          child: Text('移出群組', style: TextStyle(color: AppPalette.deleteColor)),
        ),
      ],
    );
  }

  @override
  void didUpdateWidget(GroupMembersView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final key = widget.group.memberIds.join(',');
    if (key != _memberKey) {
      _memberKey = key;
      _profiles = ProfileService().fetchProfiles(widget.group.memberIds);
    }
  }

  Future<void> _confirm(
    String title,
    String body,
    Future<void> Function() action,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            style: cancelButtonStyle(context),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('確定'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('操作失敗，請稍後再試')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final group = widget.group;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        if (group.description.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: context.appColors.tint,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(group.description, style: const TextStyle(height: 1.5)),
          ),
        GroupInfoCard(group: group, uid: widget.uid),
        if (_canManage) _paintSettings(group),
        Text(
          '成員 ${group.memberCount}',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        FutureBuilder<Map<String, UserProfile>>(
          future: _profiles,
          builder: (context, snapshot) {
            final profiles = snapshot.data ?? const <String, UserProfile>{};
            return Column(
              children: [
                for (final id in group.memberIds) _row(id, profiles[id]),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        if (_isOwner)
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppPalette.deleteColor,
              side: const BorderSide(color: AppPalette.deleteColor),
            ),
            onPressed: () => _confirm('解散群組？', '聊天紀錄與白板都會一併刪除，無法復原。', () async {
              await _service.deleteGroup(group.id);
              widget.onGone();
            }),
            child: const Text('解散群組'),
          )
        else
          OutlinedButton(
            onPressed: () =>
                _confirm('退出群組？', '退出後需要重新加入才能看到聊天室與白板。', () async {
                  await _service.leave(group.id, widget.uid);
                  widget.onGone();
                }),
            child: const Text('退出群組'),
          ),
      ],
    );
  }

  Widget _row(String id, UserProfile? profile) {
    final name = profile?.nameOrDefault ?? '成員';

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: UserAvatar(
        photoUrl: profile?.photoUrl ?? '',
        name: name,
        radius: 22,
      ),
      title: Row(
        children: [
          Flexible(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          ...switch (widget.group.roleOf(id)) {
            GroupRole.owner => [
                _badge('服主', context.appColors.vermilion, context.appColors.onPrimary),
              ],
            GroupRole.admin => [
                _badge('管理員', context.appColors.auxiliary, context.appColors.onAuxiliary),
              ],
            GroupRole.guest => [
                _badge('訪客', context.appColors.fill, context.appColors.sub),
              ],
            _ => const <Widget>[],
          },
          if (widget.group.isPaintBanned(id))
            _badge('禁畫', context.appColors.dangerBg, context.appColors.danger),
        ],
      ),
      subtitle: (profile?.bio ?? '').isEmpty
          ? null
          : Text(profile!.bio, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: _memberMenu(id, name),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (context) => UserProfileScreen(
            uid: id,
            fallbackName: profile?.displayName ?? '',
            fallbackPhoto: profile?.photoUrl ?? '',
            fallbackBio: profile?.bio ?? '',
          ),
        ),
      ),
    );
  }
}
