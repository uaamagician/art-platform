import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/coming_soon.dart';

/// 改圖諮詢內容與蓋樓（框架）。
///
/// TODO(改圖)：依 [consultId] 讀取諮詢和樓層、附圖、蓋樓、刪除
/// （刪掉的樓層保留樓號，顯示「此樓已刪除」）。
class ConsultDetailScreen extends StatelessWidget {
  final String consultId;

  const ConsultDetailScreen({super.key, required this.consultId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('改圖諮詢')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Container(
            height: 250,
            color: AppColors.viewer,
            alignment: Alignment.center,
            child: Container(width: 200, color: AppColors.fill),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const DemoBanner(),
                const Text('Bob 陳', style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                const Text('手的比例總是怪怪的',
                    style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('請問手掌和手指的長度怎麼抓？'),
                const SizedBox(height: 20),
                const Divider(height: 1),
                const SizedBox(height: 14),
                const Text('回覆 1', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: cardDecoration(),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('1 樓 · Carol 王',
                          style: TextStyle(fontSize: 12.5, color: AppColors.faint)),
                      SizedBox(height: 10),
                      Text('手掌長度大約等於中指長度，可以先用方塊概括。'),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
          decoration: const BoxDecoration(
            color: AppColors.panel,
            border: Border(top: BorderSide(color: AppColors.line)),
          ),
          child: Row(
            children: [
              TextButton(onPressed: () => showComingSoon(context), child: const Text('附圖')),
              Expanded(
                child: TextField(decoration: pillInputDecoration('寫下你的建議，或附上改圖…')),
              ),
              TextButton(onPressed: () => showComingSoon(context), child: const Text('蓋樓')),
            ],
          ),
        ),
      ),
    );
  }
}
