import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'motion.dart';

/// Pill-shaped text tabs used for in-page switching (no swipe, so the page-level swipe keeps working).
class SegmentTabs extends StatelessWidget {
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onChanged;
  final Color? backgroundColor;
  final Color? selectedColor;
  final Color? selectedTextColor;
  final Color? unselectedTextColor;

  const SegmentTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onChanged,
    this.backgroundColor,
    this.selectedColor,
    this.selectedTextColor,
    this.unselectedTextColor,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    // 舊參數（底色、選中色）是給方塊式標籤用的，這個樣式不需要，統一用主題色。
    final on = colors.ink;
    final off = colors.muted;
    const accent = hualaTeal;
    // 沒有底色方塊：選中的字加粗，底下一條發光的線會滑到被點的那一格。
    return LayoutBuilder(
      builder: (context, box) {
        final slot = box.maxWidth / labels.length;
        return Stack(
          children: [
            Row(
              children: [
                for (var i = 0; i < labels.length; i++)
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => onChanged(i),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 10, 0, 14),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 220),
                            style: TextStyle(
                              fontSize: i == selected ? 15 : 14,
                              fontWeight: i == selected
                                  ? FontWeight.w800
                                  : FontWeight.w500,
                              color: i == selected ? on : off,
                            ),
                            child: Text(labels[i]),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 3,
              height: 1,
              child: ColoredBox(color: colors.line),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 360),
              curve: Curves.easeOutBack,
              left: slot * selected + slot / 2 - 14,
              width: 28,
              bottom: 1,
              height: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: accent,
                  borderRadius: BorderRadius.circular(2),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.7),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
