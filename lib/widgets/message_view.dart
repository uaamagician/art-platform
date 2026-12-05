import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'mascot.dart';

/// Centered message with an optional action: used for empty, signed-out and error states.
class MessageView extends StatelessWidget {
  final String text;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// 失敗狀態：上面多一隻哭哭的花拉。
  final bool sad;

  const MessageView({
    super.key,
    required this.text,
    this.detail,
    this.actionLabel,
    this.onAction,
    this.sad = false,
  });

  /// The shared "load failed" state used by every list page.
  const MessageView.loadError({super.key, required VoidCallback onRetry})
    : text = '讀取失敗，請確認網路連線',
      detail = null,
      actionLabel = '重試',
      onAction = onRetry,
      sad = true;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (sad) ...[
              MascotFace.sad(size: 120, seed: text.length),
              const SizedBox(height: 12),
            ],
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.appColors.sub, height: 1.5),
            ),
            if (detail != null) ...[
              const SizedBox(height: 4),
              Text(
                detail!,
                textAlign: TextAlign.center,
                style: TextStyle(color: context.appColors.faint, height: 1.5),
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
