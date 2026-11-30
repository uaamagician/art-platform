import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'coming_soon.dart';
import 'prompt_dialogs.dart';

/// 成員列表（框架）。房主看到「移出」和「解散群組」，其他人看到「退出群組」。
///
/// TODO(群組)：讀取成員資料、判斷是不是房主、移出、解散、退出。
class GroupMembersView extends StatelessWidget {
  final bool isOwner;

  const GroupMembersView({super.key, this.isOwner = true});

  Future<void> _confirm(BuildContext context, String title, String message) async {
    final ok = await showConfirmDialog(context, title: title, message: message);
    if (ok && context.mounted) showComingSoon(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        const DemoBanner(),
        Container(
          padding: const EdgeInsets.all(14),
          margin: const EdgeInsets.only(bottom: 14),
          decoration: cardDecoration(radius: 16),
          child: const Text('每週一起畫速寫'),
        ),
        const Text('成員 2', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        _row(context, 'Bob 陳', owner: true),
        _row(context, 'Carol 王'),
        const SizedBox(height: 24),
        if (isOwner)
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              backgroundColor: AppColors.card,
              side: const BorderSide(color: AppColors.line),
            ),
            onPressed: () => _confirm(context, '解散群組？', '聊天紀錄與白板都會一併刪除，無法復原。'),
            child: const Text('解散群組'),
          )
        else
          OutlinedButton(
            style: dangerButtonStyle,
            onPressed: () => _confirm(context, '退出群組？', '退出後需要重新加入才能看到聊天室與白板。'),
            child: const Text('退出群組'),
          ),
      ],
    );
  }

  Widget _row(BuildContext context, String name, {bool owner = false}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        radius: 22,
        backgroundColor: AppColors.avatarBg,
        child: Text(name.characters.first,
            style: const TextStyle(color: AppColors.avatarText, fontWeight: FontWeight.w700)),
      ),
      title: Row(
        children: [
          Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
          if (owner) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text('房主',
                  style: TextStyle(
                      color: AppColors.text, fontSize: 11, fontWeight: FontWeight.w700)),
            ),
          ],
        ],
      ),
      trailing: (isOwner && !owner)
          ? TextButton(
              onPressed: () => _confirm(context, '移出 $name？', '對方會立刻失去聊天室與白板的存取權。'),
              child: const Text('移出'),
            )
          : null,
    );
  }
}
