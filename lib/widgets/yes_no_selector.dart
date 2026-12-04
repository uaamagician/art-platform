import 'package:material_ui/material_ui.dart';

import 'segment_tabs.dart';

/// 是／否 question. Starts with neither selected so the author has to answer.
class YesNoSelector extends StatelessWidget {
  final bool? value;
  final ValueChanged<bool> onChanged;

  const YesNoSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return SegmentTabs(
      labels: const ['是', '否'],
      selected: value == null ? -1 : (value! ? 0 : 1),
      onChanged: (i) => onChanged(i == 0),
    );
  }
}
