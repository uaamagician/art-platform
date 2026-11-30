import 'package:flutter/material.dart';

import '../models/commission.dart';
import '../screens/commission_detail_screen.dart';
import '../screens/commission_edit_screen.dart';
import '../utils/disclaimer.dart';
import 'add_fab.dart';
import 'coming_soon.dart';
import 'commission_card.dart';
import 'note_card.dart';
import 'segment_tabs.dart';

/// 委託專區（框架）：篩選、列表、發布按鈕。
///
/// TODO(委託)：讀取 commissions、依上面的分頁篩選、被多人檢舉的和成人內容要隱藏。
/// 欄位看 models/commission.dart，權限已經寫在 firestore.rules。
/// 發布前要先呼叫 ensureSignedIn。
class CommissionList extends StatefulWidget {
  const CommissionList({super.key});

  @override
  State<CommissionList> createState() => _CommissionListState();
}

class _CommissionListState extends State<CommissionList> {
  static const _sample = Commission(
    id: 'sample',
    userId: '',
    userName: 'Carol 王',
    userPhotoUrl: '',
    type: CommissionType.request,
    title: '徵 VTuber 立繪',
    description: '需要全身立繪與表情差分',
    category: '',
    tags: ['立繪'],
    budgetText: 'NT\$3000 起',
    deadline: null,
    contact: 'IG: @sample',
    imageUrls: [],
    isNsfw: false,
    isOpen: true,
    reportCount: 0,
    createdAt: null,
  );

  int _filter = 0;

  void _open(Widget screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (context) => screen));

  void _showDisclaimer() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('免責聲明'),
        content: const SingleChildScrollView(child: Text(commissionDisclaimer)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('知道了')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: SegmentTabs(
                labels: const ['全部', '委託需求', '接單展示'],
                selected: _filter,
                onChanged: (i) => setState(() => _filter = i),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 90),
                children: [
                  NoteCard(
                    text: '平台只刊登委託資訊，交易與付款請在站外自行確認。',
                    trailing: TextButton(
                      onPressed: _showDisclaimer,
                      child: const Text('免責聲明'),
                    ),
                  ),
                  const DemoBanner(),
                  CommissionCard(
                    commission: _sample,
                    onTap: () => _open(const CommissionDetailScreen(commissionId: 'sample')),
                  ),
                ],
              ),
            ),
          ],
        ),
        AddFab(label: '發布委託', onTap: () => _open(const CommissionEditScreen())),
      ],
    );
  }
}
