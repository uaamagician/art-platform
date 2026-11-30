import 'package:flutter/material.dart';

import '../screens/consult_create_screen.dart';
import '../screens/consult_detail_screen.dart';
import '../theme/app_theme.dart';
import 'add_fab.dart';
import 'coming_soon.dart';
import 'note_card.dart';

/// 改圖諮詢列表（框架）。
///
/// TODO(改圖)：讀取 consults，欄位看 models/consult.dart，權限已經寫在 firestore.rules。
class ConsultList extends StatelessWidget {
  const ConsultList({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (context) => screen));

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 90),
          children: [
            const NoteCard(
              text: '在這裡發布的作品視為開放改圖：其他創作者可在下方以圖片或文字回覆（蓋樓），一起討論怎麼畫得更好。',
            ),
            const DemoBanner(),
            Container(
              margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
              decoration: cardDecoration(radius: 20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => open(const ConsultDetailScreen(consultId: 'sample')),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Container(
                        width: 92,
                        height: 92,
                        decoration: BoxDecoration(
                          color: AppColors.fill,
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      const SizedBox(width: 14),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('手的比例總是怪怪的',
                                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                            SizedBox(height: 4),
                            Text('請問手掌和手指的長度怎麼抓？',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(fontSize: 13, color: AppColors.faint)),
                            SizedBox(height: 10),
                            Text('Bob 陳 · 1 樓',
                                style: TextStyle(fontSize: 12.5, color: AppColors.faint)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        AddFab(label: '發布諮詢', onTap: () => open(const ConsultCreateScreen())),
      ],
    );
  }
}
