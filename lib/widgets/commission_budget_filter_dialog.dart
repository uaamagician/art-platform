import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/integer_amount_input_formatter.dart';

class CommissionBudgetFilterDialog extends StatefulWidget {
  const CommissionBudgetFilterDialog({
    super.key,
    required this.initialMin,
    required this.initialMax,
  });

  final int? initialMin;
  final int? initialMax;

  @override
  State<CommissionBudgetFilterDialog> createState() =>
      _CommissionBudgetFilterDialogState();
}

class _CommissionBudgetFilterDialogState
    extends State<CommissionBudgetFilterDialog> {
  late final TextEditingController _minController;
  late final TextEditingController _maxController;
  String? _error;

  @override
  void initState() {
    super.initState();
    _minController = TextEditingController(
      text: widget.initialMin?.toString() ?? '',
    );
    _maxController = TextEditingController(
      text: widget.initialMax?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  void _close(Map<String, int?> result) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).pop<Map<String, int?>>(result);
  }

  void _apply() {
    final minText = _minController.text.trim();
    final maxText = _maxController.text.trim();
    final min = int.tryParse(minText);
    final max = int.tryParse(maxText);

    if ((minText.isNotEmpty && min == null) ||
        (maxText.isNotEmpty && max == null)) {
      setState(() => _error = '請輸入有效的整數金額');
      return;
    }
    if (min != null && max != null && min > max) {
      setState(() => _error = '最高金額不可低於最低金額');
      return;
    }

    _close({'min': min, 'max': max});
  }

  Widget _budgetInput(String label, TextEditingController controller) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: TextStyle(color: context.appColors.muted)),
      const SizedBox(height: 4),
      TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: const [IntegerAmountInputFormatter()],
        decoration: const InputDecoration(hintText: '輸入金額'),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('預算範圍篩選'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: _budgetInput('最低金額', _minController)),
            const SizedBox(width: 12),
            Expanded(child: _budgetInput('最高金額', _maxController)),
          ],
        ),
        if (_error != null) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              _error!,
              style: TextStyle(color: context.appColors.danger),
            ),
          ),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => _close({'min': null, 'max': null}),
        child: const Text('清除'),
      ),
      TextButton(onPressed: _apply, child: const Text('套用')),
    ],
  );
}
