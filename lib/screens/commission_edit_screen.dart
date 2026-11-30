import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/disclaimer.dart';
import '../widgets/coming_soon.dart';
import '../widgets/dashed_tile.dart';
import '../widgets/segment_tabs.dart';
import '../widgets/yes_no_selector.dart';

/// 發布委託表單（框架）。
///
/// TODO(委託)：收集欄位內容、選期限、分類、標籤（可用 TagEditor）、參考圖上傳
/// （StorageService）、必填檢查，最後寫入 commissions。
class CommissionEditScreen extends StatefulWidget {
  const CommissionEditScreen({super.key});

  @override
  State<CommissionEditScreen> createState() => _CommissionEditScreenState();
}

class _CommissionEditScreenState extends State<CommissionEditScreen> {
  int _type = 0;
  bool _agreed = false;
  bool? _isNsfw;

  static const _heading = TextStyle(fontWeight: FontWeight.w800);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('發布委託'),
        actions: [
          TextButton(onPressed: () => showComingSoon(context), child: const Text('發布')),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const DemoBanner(),
          SegmentTabs(
            labels: const ['我要委託（徵稿）', '我要接單（展示）'],
            selected: _type,
            onChanged: (i) => setState(() => _type = i),
          ),
          const SizedBox(height: 18),
          const TextField(maxLength: 50, decoration: InputDecoration(labelText: '標題')),
          const SizedBox(height: 8),
          const TextField(
            maxLines: 5,
            maxLength: 2000,
            decoration: InputDecoration(labelText: '需求內容', alignLabelWithHint: true),
          ),
          const SizedBox(height: 8),
          const TextField(maxLength: 30, decoration: InputDecoration(labelText: '預算')),
          Row(
            children: [
              const Expanded(child: Text('期限（選填）', style: TextStyle(color: AppColors.faint))),
              OutlinedButton(
                onPressed: () => showComingSoon(context),
                child: const Text('選擇日期'),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('參考圖（選填）', style: _heading),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              onTap: () => showComingSoon(context),
              child: const DashedTile(size: 96, label: '新增圖片'),
            ),
          ),
          const SizedBox(height: 20),
          const TextField(
            maxLength: 100,
            decoration: InputDecoration(labelText: '站外聯絡方式（必填）'),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('免責聲明', style: _heading),
                const SizedBox(height: 6),
                const Text(commissionDisclaimer,
                    style: TextStyle(fontSize: 12.5, height: 1.6, color: AppColors.sub)),
                const SizedBox(height: 4),
                Material(
                  color: Colors.transparent,
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    value: _agreed,
                    onChanged: (v) => setState(() => _agreed = v ?? false),
                    title: const Text('我已閱讀並同意', style: TextStyle(fontSize: 14)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          const Text('成人內容（必填）', style: _heading),
          const SizedBox(height: 10),
          YesNoSelector(value: _isNsfw, onChanged: (v) => setState(() => _isNsfw = v)),
          const SizedBox(height: 32),
        ],
      ),
    );
  }
}
