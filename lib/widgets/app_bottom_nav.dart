import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Floating pill navigation bar with the raised home button sitting in a notch.
/// Order: 探索、群組、主頁、發布、個人. Home keeps its teal highlight on every tab.
class AppBottomNav extends StatelessWidget {
  static const labels = ['探索', '群組', '主頁', '發布', '個人'];
  static const homeIndex = 2;

  static const _barHeight = 68.0;
  static const _circleSize = 54.0;
  static const _overhang = _circleSize / 2;

  final int selected;
  final ValueChanged<int> onTap;

  const AppBottomNav({super.key, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 5),
        child: SizedBox(
          height: _overhang + _barHeight,
          child: Stack(
            children: [
              Positioned(
                top: _overhang,
                left: 0,
                right: 0,
                height: _barHeight,
                child: CustomPaint(painter: _BarPainter(colors)),
              ),
              Positioned(
                top: _overhang,
                left: 8,
                right: 8,
                height: _barHeight,
                child: Row(
                  children: [
                    for (var i = 0; i < labels.length; i++)
                      Expanded(
                        child: i == homeIndex
                            ? _homeLabel(colors)
                            : _item(i, colors),
                      ),
                  ],
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(child: _homeButton(colors)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _item(int index, AppPalette colors) {
    final color = index == selected ? colors.auxiliary : colors.faint;
    return Semantics(
      button: true,
      selected: index == selected,
      child: InkResponse(
        onTap: () => onTap(index),
        radius: 36,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            NavIcon(index: index, color: color),
            const SizedBox(height: 4),
            Text(labels[index], style: TextStyle(fontSize: 11, color: color)),
          ],
        ),
      ),
    );
  }

  Widget _homeLabel(AppPalette colors) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onTap(homeIndex),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            '主頁',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: colors.auxiliary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _homeButton(AppPalette colors) {
    return Material(
      color: colors.auxiliary,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onTap(homeIndex),
        child: SizedBox(
          width: _circleSize,
          height: _circleSize,
          child: Center(
            child: NavIcon(index: homeIndex, color: colors.onAuxiliary),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final AppPalette colors;

  const _BarPainter(this.colors);

  Path _shape(Size size) {
    final w = size.width;
    final h = size.height;
    final r = h / 2;
    final c = w / 2;
    return Path()
      ..moveTo(r, 0)
      ..lineTo(c - 44, 0)
      ..cubicTo(c - 35, 0, c - 33, 3, c - 31.5, 9)
      ..arcToPoint(
        Offset(c + 31.5, 9),
        radius: const Radius.circular(33),
        clockwise: false,
      )
      ..cubicTo(c + 33, 3, c + 35, 0, c + 44, 0)
      ..lineTo(w - r, 0)
      ..arcToPoint(Offset(w - r, h), radius: Radius.circular(r))
      ..lineTo(r, h)
      ..arcToPoint(Offset(r, 0), radius: Radius.circular(r))
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final path = _shape(size);
    canvas.drawPath(path, Paint()..color = colors.panel);
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = colors.line,
    );
  }

  /// Only the bar itself catches taps, so content around the notch stays tappable.
  @override
  bool? hitTest(Offset position) => position.dy >= 0;

  @override
  bool shouldRepaint(covariant _BarPainter oldDelegate) =>
      oldDelegate.colors != colors;
}

/// Line icons for the five tabs, drawn on a 24x24 grid.
class NavIcon extends StatelessWidget {
  final int index;
  final Color color;

  const NavIcon({super.key, required this.index, required this.color});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(23),
    painter: _NavIconPainter(index, color),
  );
}

class _NavIconPainter extends CustomPainter {
  final int index;
  final Color color;

  const _NavIconPainter(this.index, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = color;

    switch (index) {
      case 0: // compass
        canvas.drawCircle(const Offset(12, 12), 10, pen);
        canvas.drawPath(
          Path()..addPolygon(const [
            Offset(16.2, 7.8),
            Offset(14.1, 14.1),
            Offset(7.8, 16.2),
            Offset(9.9, 9.9),
          ], true),
          pen,
        );
      case 1: // two chat bubbles
        canvas.drawPath(
          Path()
            ..moveTo(4.2, 13.4)
            ..lineTo(2.4, 17.2)
            ..lineTo(6.8, 15.8)
            ..arcTo(
              Rect.fromCircle(center: const Offset(9.4, 9.4), radius: 7),
              pi * 0.62,
              pi * 1.3,
              false,
            ),
          pen,
        );
        canvas.drawPath(
          Path()
            ..moveTo(19.6, 19.4)
            ..lineTo(21.6, 22)
            ..lineTo(17.6, 21)
            ..arcTo(
              Rect.fromCircle(center: const Offset(15.4, 15.4), radius: 6),
              pi * 0.38,
              pi * 1.78,
              false,
            ),
          pen,
        );
      case 2: // house
        canvas.drawPath(
          Path()
            ..moveTo(3.5, 10.2)
            ..lineTo(12, 3.2)
            ..lineTo(20.5, 10.2)
            ..lineTo(20.5, 18.8)
            ..quadraticBezierTo(20.5, 21, 18.3, 21)
            ..lineTo(5.7, 21)
            ..quadraticBezierTo(3.5, 21, 3.5, 18.8)
            ..close(),
          pen,
        );
        canvas.drawPath(
          Path()
            ..moveTo(9.2, 21)
            ..lineTo(9.2, 15.4)
            ..quadraticBezierTo(9.2, 14, 10.6, 14)
            ..lineTo(13.4, 14)
            ..quadraticBezierTo(14.8, 14, 14.8, 15.4)
            ..lineTo(14.8, 21),
          pen,
        );
      case 3: // plus in a square
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTRB(3, 3, 21, 21),
            const Radius.circular(5),
          ),
          pen,
        );
        canvas.drawLine(const Offset(12, 8), const Offset(12, 16), pen);
        canvas.drawLine(const Offset(8, 12), const Offset(16, 12), pen);
      default: // person
        canvas.drawCircle(const Offset(12, 7.5), 4.3, pen);
        canvas.drawPath(
          Path()
            ..moveTo(4, 21)
            ..cubicTo(4, 13.5, 20, 13.5, 20, 21),
          pen,
        );
    }
  }

  @override
  bool shouldRepaint(covariant _NavIconPainter old) =>
      old.index != index || old.color != color;
}
