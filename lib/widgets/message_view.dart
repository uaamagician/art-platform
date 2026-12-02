import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Centered message with an optional action: used for empty, signed-out and error states.
class MessageView extends StatelessWidget {
  final String text;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  const MessageView({
    super.key,
    required this.text,
    this.detail,
    this.actionLabel,
    this.onAction,
  });

  /// The shared "load failed" state used by every list page.
  const MessageView.loadError({super.key, required VoidCallback onRetry})
      : text = '讀取失敗，請確認網路連線',
        detail = null,
        actionLabel = '重試',
        onAction = onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.sub, height: 1.5),
            ),
            if (detail != null) ...[
              const SizedBox(height: 4),
              Text(
                detail!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.faint, height: 1.5),
              ),
            ],
            if (actionLabel != null) ...[
              const SizedBox(height: 18),
              ElevatedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
