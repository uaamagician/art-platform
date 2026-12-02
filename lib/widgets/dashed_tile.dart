import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Square "add image" placeholder with a dashed border.
class DashedTile extends StatelessWidget {
  final double size;
  final String label;

  const DashedTile({super.key, required this.size, required this.label});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: const _DashedBorderPainter(),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(label, style: const TextStyle(color: AppColors.sub)),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)));
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = AppColors.fillLine;

    for (final metric in outline.computeMetrics()) {
      for (var start = 0.0; start < metric.length; start += 11) {
        canvas.drawPath(metric.extractPath(start, start + 6), pen);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) => false;
}
