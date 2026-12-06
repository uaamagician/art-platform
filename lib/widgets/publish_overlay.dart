import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'mascot.dart';

/// 發布時蓋在表單上的進度畫面：上傳中花拉走路，完成後換成開心的花拉。
/// 表單本身維持原狀，只是在上面多蓋一層。
class PublishOverlay extends StatelessWidget {
  final bool active;
  final bool success;
  final String status;
  final double progress;
  final Widget child;

  const PublishOverlay({
    super.key,
    required this.active,
    required this.success,
    required this.status,
    required this.progress,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (active)
          Positioned.fill(
            child: ColoredBox(
              color: colors.paper.withValues(alpha: 0.94),
              child: Center(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: success
                      ? const Column(
                          key: ValueKey('done'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            MascotFace.happy(size: 150),
                            SizedBox(height: 12),
                            Text(
                              '發布成功！',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        )
                      : Column(
                          key: const ValueKey('loading'),
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const MascotLoading(size: 130),
                            const SizedBox(height: 16),
                            Text(
                              '$status ${(progress * 100).round()}%',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '請不要離開此頁面',
                              style: TextStyle(color: colors.muted),
                            ),
                            const SizedBox(height: 16),
                            SizedBox(
                              width: 200,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: progress,
                                  minHeight: 6,
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
