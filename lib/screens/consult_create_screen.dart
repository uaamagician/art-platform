import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/coming_soon.dart';
import '../widgets/note_card.dart';

/// 發布改圖諮詢（框架）。
///
/// TODO(改圖)：選圖片、上傳（StorageService）、寫入 consults。
class ConsultCreateScreen extends StatelessWidget {
  const ConsultCreateScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('發布改圖諮詢'),
        actions: [
          TextButton(onPressed: () => showComingSoon(context), child: const Text('發布')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const DemoBanner(),
          GestureDetector(
            onTap: () => showComingSoon(context),
            child: Container(
              height: 220,
              alignment: Alignment.center,
              decoration: cardDecoration(),
              child: const Text('點擊選擇要諮詢的作品', style: TextStyle(color: AppColors.sub)),
            ),
          ),
          const SizedBox(height: 16),
          const TextField(maxLength: 50, decoration: InputDecoration(labelText: '標題')),
          const SizedBox(height: 8),
          const TextField(
            maxLines: 4,
            maxLength: 500,
            decoration:
                InputDecoration(labelText: '想請大家看哪裡？（選填）', alignLabelWithHint: true),
          ),
          const SizedBox(height: 12),
          const NoteCard(
            margin: EdgeInsets.zero,
            text: '發布後，其他創作者可以直接用圖片或文字回覆你（蓋樓），也就是授權他們在你的作品上畫改圖草稿。',
          ),
        ],
      ),
    );
  }
}
