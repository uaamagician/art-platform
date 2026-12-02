import 'package:art_platform/theme/app_theme.dart';
import 'package:art_platform/widgets/commission_budget_filter_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('closes cleanly after applying from a focused budget field', (
    tester,
  ) async {
    Map<String, int?>? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(Brightness.light),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              key: const ValueKey('open-filter'),
              onPressed: () async {
                result = await showDialog<Map<String, int?>>(
                  context: context,
                  builder: (context) => const CommissionBudgetFilterDialog(
                    initialMin: null,
                    initialMax: null,
                  ),
                );
              },
              child: const Text('開啟篩選'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byKey(const ValueKey('open-filter')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '1000');
    await tester.pumpAndSettle();
    await tester.tap(find.text('套用'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(result, {'min': 1000, 'max': null});
  });
}
