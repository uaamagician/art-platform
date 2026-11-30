import 'package:flutter/material.dart';

import '../models/group.dart';
import '../theme/app_theme.dart';
import 'board_painter.dart';
import 'coming_soon.dart';
import 'prompt_dialogs.dart';

/// 共享白板（框架）：畫布與工具列的版面。
///
/// TODO(群組)：手指畫線、即時同步、復原、清空、鎖定（鎖定後只有房主能畫）、發布為作品。
/// - 筆畫存在 groups/{groupId}/strokes，格式看 models/group.dart 的 Stroke。
/// - 畫圖可以直接用 board_painter.dart 的 BoardPainter，輸出圖片用 renderBoardPng。
/// - 發布為作品：把圖片包成 UploadSeed 傳給 UploadScreen（screens/upload_screen.dart）。
class WhiteboardView extends StatefulWidget {
  const WhiteboardView({super.key});

  @override
  State<WhiteboardView> createState() => _WhiteboardViewState();
}

class _WhiteboardViewState extends State<WhiteboardView> {
  // 最後一個白色是橡皮擦。
  static const _palette = [
    Color(0xFF221E1B),
    Color(0xFFC9402F),
    Color(0xFF2F5D9E),
    Color(0xFF3F7D5B),
    Color(0xFFE0A526),
    Color(0xFF7A4FA3),
    Color(0xFF8A5A3C),
    Colors.white,
  ];
  static const _widths = ['細', '中', '粗'];

  static const _sample = [
    Stroke(
      id: 'sample',
      userId: '',
      color: 0xFFC9402F,
      width: 6,
      points: [0.15, 0.22, 0.35, 0.38, 0.55, 0.40, 0.85, 0.26],
      createdAt: null,
    ),
  ];

  int _color = 0;
  int _width = 1;

  Future<void> _confirmClear() async {
    final ok = await showConfirmDialog(context, title: '清空整個白板？');
    if (ok && mounted) showComingSoon(context);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const DemoBanner(),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Center(
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: CustomPaint(
                    size: Size.infinite,
                    painter: BoardPainter(strokes: _sample),
                  ),
                ),
              ),
            ),
          ),
        ),
        _tools(),
      ],
    );
  }

  Widget _tools() {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < _palette.length; i++)
                  GestureDetector(
                    onTap: () => setState(() => _color = i),
                    child: Container(
                      width: 30,
                      height: 30,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _palette[i],
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _color == i ? AppColors.primary : AppColors.fillLine,
                          width: _color == i ? 3 : 1.5,
                        ),
                      ),
                      child: i == _palette.length - 1
                          ? const Text('擦',
                              style: TextStyle(fontSize: 11, color: AppColors.faint))
                          : null,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < _widths.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(_widths[i]),
                      showCheckmark: false,
                      visualDensity: VisualDensity.compact,
                      color: WidgetStatePropertyAll(
                          _width == i ? AppColors.text : AppColors.card),
                      side: BorderSide(color: _width == i ? AppColors.text : AppColors.line),
                      labelStyle: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: _width == i ? AppColors.onLight : AppColors.sub,
                      ),
                      selected: _width == i,
                      onSelected: (_) => setState(() => _width = i),
                    ),
                  ),
                const Spacer(),
                TextButton(onPressed: () => showComingSoon(context), child: const Text('復原')),
              ],
            ),
            // 下面三個只有房主看得到。
            Wrap(
              spacing: 4,
              children: [
                TextButton(onPressed: () => showComingSoon(context), child: const Text('鎖定白板')),
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                  onPressed: _confirmClear,
                  child: const Text('清空'),
                ),
                TextButton(onPressed: () => showComingSoon(context), child: const Text('發布為作品')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
