import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'motion.dart';

/// Floating pill navigation bar with the raised home button sitting in a notch.
/// Order: 探索、群組、主頁、發布、個人. Home keeps its teal highlight on every tab.
///
/// 選中效果：頂端有一盞青綠色的小燈會滑到被選的項目，燈光往下灑成一道光，
/// 圖示發光，並噴出幾顆小星光。沒有圓點或方塊蓋在文字上。
class AppBottomNav extends StatefulWidget {
  static const labels = ['探索', '群組', '主頁', '發布', '個人'];
  static const homeIndex = 2;

  /// 每個項目的位置，給使用教學的聚光燈用。
  static final slotKeys = List<GlobalKey>.generate(5, (_) => GlobalKey());

  static const _barHeight = 68.0;
  static const _circleSize = 54.0;
  static const _overhang = _circleSize / 2;

  final int selected;
  final ValueChanged<int> onTap;

  const AppBottomNav({super.key, required this.selected, required this.onTap});

  @override
  State<AppBottomNav> createState() => _AppBottomNavState();
}

class _AppBottomNavState extends State<AppBottomNav>
    with SingleTickerProviderStateMixin {
  static const labels = AppBottomNav.labels;
  static const homeIndex = AppBottomNav.homeIndex;
  static const _barHeight = AppBottomNav._barHeight;
  static const _circleSize = AppBottomNav._circleSize;
  static const _overhang = AppBottomNav._overhang;

  late final AnimationController _spark = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 750),
  );

  int get selected => widget.selected;

  @override
  void didUpdateWidget(covariant AppBottomNav old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected) _spark.forward(from: 0);
  }

  @override
  void dispose() {
    _spark.dispose();
    super.dispose();
  }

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
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    boxShadow: [
                      BoxShadow(
                        color: hualaTeal.withValues(alpha: 0.16),
                        blurRadius: 18,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: CustomPaint(painter: _BarPainter(colors)),
                ),
              ),
              Positioned(
                top: _overhang,
                left: 8,
                right: 8,
                height: _barHeight,
                child: LayoutBuilder(
                  builder: (context, box) {
                    final slot = box.maxWidth / labels.length;
                    return Stack(
                      clipBehavior: Clip.none,
                      children: [
                        // 頂端的小燈：滑到被選的項目，主頁被選中時淡出（主頁有自己的圓鈕）。
                        AnimatedPositioned(
                          duration: const Duration(milliseconds: 460),
                          curve: Curves.easeOutBack,
                          left: slot * selected + slot / 2 - 36,
                          width: 72,
                          top: 0,
                          height: _barHeight,
                          child: IgnorePointer(
                            child: AnimatedOpacity(
                              duration: const Duration(milliseconds: 220),
                              opacity: selected == homeIndex ? 0 : 1,
                              child: const _Lamp(color: hualaTeal),
                            ),
                          ),
                        ),
                        Row(
                          children: [
                            for (var i = 0; i < labels.length; i++)
                              Expanded(
                                child: i == homeIndex
                                    ? _homeLabel(colors)
                                    : KeyedSubtree(
                                        key: AppBottomNav.slotKeys[i],
                                        child: _item(i, colors),
                                      ),
                              ),
                          ],
                        ),
                        // 切換時的星光。
                        Positioned.fill(
                          child: IgnorePointer(
                            child: AnimatedBuilder(
                              animation: _spark,
                              builder: (context, _) => CustomPaint(
                                painter: _SparkPainter(
                                  t: _spark.value,
                                  center: Offset(
                                    slot * selected + slot / 2,
                                    selected == homeIndex ? -8 : 24,
                                  ),
                                  color: hualaTeal,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Center(
                  child: KeyedSubtree(
                    key: AppBottomNav.slotKeys[homeIndex],
                    child: _homeButton(colors),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _tap(int index) {
    HapticFeedback.selectionClick();
    widget.onTap(index);
  }

  Widget _item(int index, AppPalette colors) {
    final active = index == selected;
    final color = active ? hualaTeal : colors.faint;
    final labelColor = active ? colors.auxiliary : colors.faint;
    return Semantics(
      button: true,
      selected: active,
      child: Pressable(
        scale: 0.88,
        onTap: () => _tap(index),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // 選中時圖示放大一點並發光。
            AnimatedScale(
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutBack,
              scale: active ? 1.12 : 1,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  AnimatedOpacity(
                    duration: const Duration(milliseconds: 300),
                    opacity: active ? 1 : 0,
                    child: ImageFiltered(
                      imageFilter: ui.ImageFilter.blur(
                        sigmaX: 5,
                        sigmaY: 5,
                        tileMode: TileMode.decal,
                      ),
                      child: NavIcon(
                        index: index,
                        color: hualaTeal.withValues(alpha: 0.9),
                      ),
                    ),
                  ),
                  TweenAnimationBuilder<Color?>(
                    duration: const Duration(milliseconds: 240),
                    tween: ColorTween(end: color),
                    builder: (context, c, _) =>
                        NavIcon(index: index, color: c ?? color),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 240),
              style: TextStyle(
                fontSize: 11,
                fontWeight: active ? FontWeight.w800 : FontWeight.w400,
                color: labelColor,
              ),
              child: Text(labels[index]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _homeLabel(AppPalette colors) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _tap(homeIndex),
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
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
    final active = selected == homeIndex;
    return Pressable(
      scale: 0.9,
      onTap: () => _tap(homeIndex),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOutCubic,
        width: _circleSize,
        height: _circleSize,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(colors.auxiliary, Colors.white, 0.16)!,
              colors.auxiliary,
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: colors.auxiliary.withValues(alpha: active ? 0.55 : 0.22),
              blurRadius: active ? 20 : 8,
              spreadRadius: active ? 2 : 0,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Center(
          child: AnimatedScale(
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOutBack,
            scale: active ? 1.12 : 1,
            child: NavIcon(index: homeIndex, color: colors.onAuxiliary),
          ),
        ),
      ),
    );
  }
}

/// 頂端的小燈和往下灑的光。
class _Lamp extends StatelessWidget {
  final Color color;

  const _Lamp({required this.color});

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        // 光：從燈往下漸淡的錐形。
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -1),
                radius: 0.5,
                colors: [
                  color.withValues(alpha: 0.30),
                  color.withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        Container(
          width: 26,
          height: 3.5,
          decoration: BoxDecoration(
            color: color,
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(4),
            ),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.9),
                blurRadius: 12,
                spreadRadius: 1,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// 切換時從圖示往外飛散的小星光。
class _SparkPainter extends CustomPainter {
  final double t;
  final Offset center;
  final Color color;

  _SparkPainter({required this.t, required this.center, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final ease = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    for (var i = 0; i < 10; i++) {
      final angle = (i / 10) * pi * 2 + (i.isEven ? 0.2 : -0.1);
      final reach = 16 + (i % 3) * 9.0;
      final p = center + Offset(cos(angle), sin(angle)) * reach * ease;
      final r = (i % 3 == 0 ? 2.6 : 1.7) * (1 - 0.5 * t);
      canvas.drawCircle(
        p,
        r * 2.2,
        Paint()
          ..color = color.withValues(alpha: 0.35 * fade)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      );
      canvas.drawCircle(
        p,
        r,
        Paint()..color = Colors.white.withValues(alpha: 0.95 * fade),
      );
    }
  }

  @override
  bool shouldRepaint(_SparkPainter old) =>
      old.t != t || old.center != center || old.color != color;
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
