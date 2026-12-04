import 'package:art_platform/theme/app_theme.dart';
import 'package:art_platform/utils/integer_amount_input_formatter.dart';
import 'package:art_platform/widgets/commission_budget_filter_dialog.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'rejects decimal amounts without changing them into another integer',
    () {
      const formatter = IntegerAmountInputFormatter();
      const oldValue = TextEditingValue(
        text: '1500',
        selection: TextSelection.collapsed(offset: 4),
      );
      const decimalValue = TextEditingValue(
        text: '1500.5',
        selection: TextSelection.collapsed(offset: 6),
      );

      expect(formatter.formatEditUpdate(oldValue, decimalValue), oldValue);
    },
  );

  test('commission formatter rejects amounts with a leading zero', () {
    const formatter = IntegerAmountInputFormatter(disallowLeadingZero: true);
    const oldValue = TextEditingValue(
      text: '',
      selection: TextSelection.collapsed(offset: 0),
    );
    const leadingZeroValue = TextEditingValue(
      text: '0123',
      selection: TextSelection.collapsed(offset: 4),
    );

    expect(formatter.formatEditUpdate(oldValue, leadingZeroValue), oldValue);
  });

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
