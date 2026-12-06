import 'package:material_ui/material_ui.dart';

/// 品牌主色（變色龍的青綠色），只用在裝飾（漸層、點綴），文字顏色仍走 AppPalette。
const hualaTeal = Color(0xFF35B9BA);

/// 由下往上淡入。多個項目可以用 [index] 錯開時間，做出依序浮現的效果。
/// 只在第一次建立時播放一次，之後重建不會再動。
class FadeInUp extends StatelessWidget {
  final Widget child;
  final int index;
  final double distance;
  final Duration duration;

  const FadeInUp({
    super.key,
    required this.child,
    this.index = 0,
    this.distance = 18,
    this.duration = const Duration(milliseconds: 460),
  });

  @override
  Widget build(BuildContext context) {
    final delay = Duration(milliseconds: 70 * index.clamp(0, 8));
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration + delay,
      curve: _DelayedCurve(
        delay.inMilliseconds / (duration + delay).inMilliseconds,
        Curves.easeOutCubic,
      ),
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(0, distance * (1 - t)),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

class _DelayedCurve extends Curve {
  final double start;
  final Curve curve;

  const _DelayedCurve(this.start, this.curve);

  @override
  double transformInternal(double t) {
    if (start >= 1) return 1;
    final v = ((t - start) / (1 - start)).clamp(0.0, 1.0);
    return curve.transform(v);
  }
}

/// 按下去會縮一點、放開彈回來，不會出現水波紋的白色圓圈。
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final BorderRadius? borderRadius;

  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.95,
    this.borderRadius,
  });

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;

  void _set(bool down) {
    if (_down != down && mounted) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: _down ? widget.scale : 1,
        duration: Duration(milliseconds: _down ? 90 : 260),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
