import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

enum BadgeTone { cyan, green, neutral, danger }

/// Small status pill: 委託需求 (cyan), 接單展示 (green), 已結案 (neutral), 成人 (danger).
class AppBadge extends StatelessWidget {
  final String text;
  final BadgeTone tone;

  const AppBadge(this.text, {super.key, this.tone = BadgeTone.cyan});

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      BadgeTone.cyan => (AppColors.cyanBg, AppColors.primary),
      BadgeTone.green => (AppColors.greenBg, AppColors.green),
      BadgeTone.neutral => (AppColors.fill, AppColors.sub),
      BadgeTone.danger => (AppColors.dangerBg, AppColors.danger),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Text(
        text,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: foreground),
      ),
    );
  }
}

/// Translucent label laid over artwork (category, image count, content flags).
class ImageTag extends StatelessWidget {
  final String text;
  final Color? color;

  const ImageTag(this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color ?? Colors.black.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.text, fontSize: 11.5, fontWeight: FontWeight.w500),
      ),
    );
  }
}
