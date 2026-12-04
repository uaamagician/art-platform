import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Round teal "+" button that floats above the bottom navigation bar.
class AddFab extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const AddFab({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Positioned(
      right: 20,
      bottom: MediaQuery.paddingOf(context).bottom + 12,
      child: Semantics(
        button: true,
        label: label,
        child: Tooltip(
          message: label,
          child: Material(
            color: context.appColors.primary,
            shape: const CircleBorder(),
            elevation: 4,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: SizedBox(
                width: 56,
                height: 56,
                child: Icon(Icons.add, size: 30, color: context.appColors.text),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
