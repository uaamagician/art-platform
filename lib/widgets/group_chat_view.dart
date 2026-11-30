import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'coming_soon.dart';

/// 群組聊天室（框架）。群組不做一對一私訊。
///
/// TODO(群組)：讀取並即時更新訊息、送出訊息、長按刪除。
/// 資料位置 groups/{groupId}/messages，欄位看 models/group.dart 的 GroupMessage，
/// 權限已經寫在 firestore.rules。
class GroupChatView extends StatelessWidget {
  const GroupChatView({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            children: const [
              DemoBanner(),
              _Bubble(name: 'Bob 陳', text: '歡迎新朋友'),
              _Bubble(name: '我', text: '大家好，我是新成員', mine: true),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
            decoration: const BoxDecoration(
              color: AppColors.panel,
              border: Border(top: BorderSide(color: AppColors.line)),
            ),
            child: Row(
              children: [
                Expanded(child: TextField(decoration: pillInputDecoration('傳訊息給大家…'))),
                const SizedBox(width: 4),
                TextButton(onPressed: () => showComingSoon(context), child: const Text('送出')),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 訊息泡泡：自己的靠右（湖水青），別人的靠左（灰）。
class _Bubble extends StatelessWidget {
  final String name;
  final String text;
  final bool mine;

  const _Bubble({required this.name, required this.text, this.mine = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (!mine) ...[
            Text(name, style: const TextStyle(fontSize: 12, color: AppColors.faint)),
            const SizedBox(height: 3),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: mine ? AppColors.primary : AppColors.fill,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Text(
              text,
              style: TextStyle(color: mine ? AppColors.onPrimary : AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}
