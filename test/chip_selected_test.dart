import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:art_platform/theme/app_theme.dart';

// 深色模式下被選中的標籤（FilterChip）文字不能跟底色一樣亮，否則整個看起來是白的。
void main() {
  for (final brightness in Brightness.values) {
    testWidgets('selected FilterChip text is readable in $brightness', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(brightness),
          home: Scaffold(
            body: Center(
              child: FilterChip(
                label: const Text('水彩'),
                selected: true,
                showCheckmark: false,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );
      final context = tester.element(find.byType(FilterChip));
      final colors = context.appColors;
      final rich = tester.widget<RichText>(
        find.descendant(of: find.byType(FilterChip), matching: find.byType(RichText)),
      );
      final chipBg = Theme.of(context).chipTheme.selectedColor!;
      final text = rich.text.style!.color!;
      expect(text, isNot(chipBg), reason: '文字和選中底色不能是同一個顏色');
      if (brightness == Brightness.dark) {
        expect(text, colors.onToggleSelected);
      }
    });
  }
}
