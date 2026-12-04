import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Short explanation card shown above the commission and consult lists.
class NoteCard extends StatelessWidget {
  final String text;
  final Widget? trailing;
  final EdgeInsetsGeometry margin;

  const NoteCard({
    super.key,
    required this.text,
    this.trailing,
    this.margin = const EdgeInsets.fromLTRB(14, 0, 14, 6),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      padding: EdgeInsets.fromLTRB(16, 12, trailing == null ? 16 : 8, 12),
      decoration: cardDecoration(context, radius: 16),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12.5,
                height: 1.5,
                color: context.appColors.sub,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
