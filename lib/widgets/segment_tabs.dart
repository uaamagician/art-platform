import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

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
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: backgroundColor ?? context.appColors.tint,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: i == selected
                        ? selectedColor ??
                              (Theme.of(context).brightness == Brightness.dark
                                  ? context.appColors.toggleSelected
                                  : context.appColors.card)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: i == selected
                        ? [
                            BoxShadow(
                              color: context.appColors.ink.withValues(
                                alpha: 0.08,
                              ),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ]
                        : null,
                  ),
                  child: Text(
                    labels[i],
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: i == selected
                          ? FontWeight.w700
                          : FontWeight.w500,
                      color: i == selected
                          ? selectedTextColor ??
                                (Theme.of(context).brightness == Brightness.dark
                                    ? context.appColors.onToggleSelected
                                    : context.appColors.ink)
                          : unselectedTextColor ?? context.appColors.muted,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
