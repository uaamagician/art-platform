import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/disclaimer.dart';
import '../widgets/app_badge.dart';
import '../widgets/coming_soon.dart';

/// 委託詳情（框架）。自己的委託顯示「結案／刪除」，別人的顯示「檢舉」。
///
/// TODO(委託)：依 [commissionId] 讀取資料、複製聯絡方式、追蹤、結案、刪除、檢舉。
class CommissionDetailScreen extends StatelessWidget {
  final String commissionId;
  final bool isOwner;

  const CommissionDetailScreen({super.key, required this.commissionId, this.isOwner = false});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('委託詳情')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          const DemoBanner(),
          const Align(alignment: Alignment.centerLeft, child: AppBadge('委託需求')),
          const SizedBox(height: 14),
          const Text('徵 VTuber 立繪',
              style: TextStyle(fontSize: 23, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          const Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.avatarBg,
                child: Text('C', style: TextStyle(color: AppColors.avatarText)),
              ),
              SizedBox(width: 12),
              Expanded(child: Text('Carol 王', style: TextStyle(fontWeight: FontWeight.w700))),
              DemoPill('追蹤'),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: cardDecoration(),
            child: Column(children: [_row('預算', 'NT\$3000 起'), _row('期限', '未註明')]),
          ),
          const SizedBox(height: 18),
          const Text('需要全身立繪與表情差分', style: TextStyle(fontSize: 15)),
          const SizedBox(height: 22),
          Container(
            padding: const EdgeInsets.fromLTRB(18, 14, 8, 14),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('站外聯絡方式',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                      SizedBox(height: 4),
                      Text('IG: @sample',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    ],
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.onPrimary),
                  onPressed: () => showComingSoon(context),
                  child: const Text('複製'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: cardDecoration(),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('免責聲明', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                SizedBox(height: 6),
                Text(commissionDisclaimer,
                    style: TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.sub)),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (isOwner)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => showComingSoon(context),
                    child: const Text('標示為已結案'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    style: dangerButtonStyle,
                    onPressed: () => showComingSoon(context),
                    child: const Text('刪除委託'),
                  ),
                ),
              ],
            )
          else
            Center(
              child: TextButton(
                onPressed: () => showComingSoon(context),
                child: const Text('檢舉這則委託', style: TextStyle(color: AppColors.faint)),
              ),
            ),
        ],
      ),
    );
  }

  static Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 72,
              child: Text(label, style: const TextStyle(color: AppColors.faint)),
            ),
            Expanded(child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600))),
          ],
        ),
      );
}
