import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

/// 色盤：上面是飽和度／明度方塊，下面是色相條，再下面是常用色與最近用過的顏色。
class HsvColorPicker extends StatefulWidget {
  final Color color;
  final List<Color> recent;
  final ValueChanged<Color> onChanged;

  const HsvColorPicker({
    super.key,
    required this.color,
    required this.recent,
    required this.onChanged,
  });

  static const swatches = [
    Color(0xFF1B1B1F),
    Color(0xFFFFFFFF),
    Color(0xFF8A8A94),
    Color(0xFFE5484D),
    Color(0xFFF76B15),
    Color(0xFFFFC53D),
    Color(0xFF46A758),
    Color(0xFF12A594),
    Color(0xFF0090FF),
    Color(0xFF3E63DD),
    Color(0xFF8E4EC6),
    Color(0xFFD6409F),
    Color(0xFFF3D4C0),
    Color(0xFFAD7F58),
  ];

  @override
  State<HsvColorPicker> createState() => _HsvColorPickerState();
}

class _HsvColorPickerState extends State<HsvColorPicker> {
  late HSVColor _hsv = HSVColor.fromColor(widget.color);

  void _set(HSVColor hsv) {
    setState(() => _hsv = hsv);
    widget.onChanged(hsv.toColor());
  }

  @override
  Widget build(BuildContext context) {
    final hex = _hsv.toColor().toARGB32().toRadixString(16).padLeft(8, '0').substring(2).toUpperCase();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1.6,
          child: LayoutBuilder(builder: (context, c) {
            void update(Offset p) => _set(_hsv
                .withSaturation((p.dx / c.maxWidth).clamp(0.0, 1.0))
                .withValue(1 - (p.dy / c.maxHeight).clamp(0.0, 1.0)));
            return GestureDetector(
              onPanDown: (d) => update(d.localPosition),
              onPanUpdate: (d) => update(d.localPosition),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: CustomPaint(
                  painter: _SvPainter(_hsv),
                  size: Size.infinite,
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 14),
        SizedBox(
          height: 28,
          child: LayoutBuilder(builder: (context, c) {
            void update(Offset p) =>
                _set(_hsv.withHue((p.dx / c.maxWidth).clamp(0.0, 0.9999) * 360));
            return GestureDetector(
              onPanDown: (d) => update(d.localPosition),
              onPanUpdate: (d) => update(d.localPosition),
              child: CustomPaint(painter: _HuePainter(_hsv.hue), size: Size.infinite),
            );
          }),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _hsv.toColor(),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: context.appColors.fillLine),
              ),
            ),
            const SizedBox(width: 10),
            Text('#$hex', style: TextStyle(fontFamily: 'monospace', color: context.appColors.sub)),
          ],
        ),
        const SizedBox(height: 12),
        _row(HsvColorPicker.swatches),
        if (widget.recent.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text('最近使用', style: TextStyle(fontSize: 12, color: context.appColors.faint)),
          const SizedBox(height: 6),
          _row(widget.recent),
        ],
      ],
    );
  }

  Widget _row(List<Color> colors) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final c in colors)
          GestureDetector(
            onTap: () => _set(HSVColor.fromColor(c)),
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: c,
                shape: BoxShape.circle,
                border: Border.all(
                  color: c.toARGB32() == _hsv.toColor().toARGB32()
                      ? context.appColors.primary
                      : context.appColors.fillLine,
                  width: c.toARGB32() == _hsv.toColor().toARGB32() ? 3 : 1.5,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _SvPainter extends CustomPainter {
  final HSVColor hsv;
  _SvPainter(this.hsv);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(colors: [
          Colors.white,
          HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor(),
        ]).createShader(rect),
    );
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Colors.transparent, Colors.black],
        ).createShader(rect),
    );
    final p = Offset(hsv.saturation * size.width, (1 - hsv.value) * size.height);
    canvas.drawCircle(p, 10, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white);
    canvas.drawCircle(p, 11.5, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = Colors.black45);
  }

  @override
  bool shouldRepaint(_SvPainter old) => old.hsv != hsv;
}

class _HuePainter extends CustomPainter {
  final double hue;
  _HuePainter(this.hue);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, Radius.circular(size.height / 2)),
      Paint()
        ..shader = LinearGradient(colors: [
          for (var h = 0; h <= 360; h += 60) HSVColor.fromAHSV(1, h % 360, 1, 1).toColor(),
        ]).createShader(rect),
    );
    final x = hue / 360 * size.width;
    canvas.drawCircle(Offset(x, size.height / 2), size.height / 2 - 1, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = Colors.white);
  }

  @override
  bool shouldRepaint(_HuePainter old) => old.hue != hue;
}
