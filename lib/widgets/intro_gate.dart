import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'mascot.dart';
import 'tutorial.dart';

/// 開啟 App 時的進場動畫：logo 彈出、「畫啦！」「huala」字標浮現、花拉從右走到左（牠面朝左邊），
/// 結束後淡出，露出主頁。
///
/// 為了不卡：
/// - 先把圖片和字標載進記憶體，載好才開始播；
/// - 主頁等動畫播到一半才開始建立，不跟動畫搶效能；
/// - 淡出只改背景色透明度，不會對整個畫面做半透明運算；
/// - 動畫不吃觸控（IgnorePointer），不會擋到底下的畫面。
class IntroGate extends StatefulWidget {
  final Widget child;

  /// 整個 App 只播一次（回到前景或重建不會再播）。
  static bool _played = false;

  const IntroGate({super.key, required this.child});

  @override
  State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate>
    with SingleTickerProviderStateMixin {
  static const _childStart = 0.42; // 動畫播到這裡才開始建立主頁

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2300),
  );
  late bool _show = !IntroGate._played;
  late bool _childReady = !_show;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    if (!_show) return;
    IntroGate._played = true;
    _controller.addListener(() {
      if (!_childReady && _controller.value >= _childStart && mounted) {
        setState(() => _childReady = true);
      }
    });
    _controller.addStatusListener((status) {
      if (status == AnimationStatus.completed && mounted) {
        setState(() {
          _show = false;
          _childReady = true;
        });
        // 第一次開 App：開場動畫結束後帶使用者逛一圈。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) maybeShowFirstRunTutorial(context);
        });
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_show && !_started) {
      _started = true;
      _preloadThenPlay();
    }
  }

  Future<void> _preloadThenPlay() async {
    try {
      await Future.wait([
        precacheImage(const AssetImage(HualaAssets.logo), context),
        precacheImage(const AssetImage(HualaAssets.walk), context),
        _cacheSvg(HualaAssets.wordmarkZh),
        _cacheSvg(HualaAssets.wordmarkEn),
      ]).timeout(const Duration(milliseconds: 1200));
    } catch (_) {
      // 預載失敗或太慢就直接播，頂多第一個畫面慢一點。
    }
    if (mounted) _controller.forward();
  }

  Future<void> _cacheSvg(String asset) {
    final loader = SvgAssetLoader(asset);
    return svg.cache.putIfAbsent(loader.cacheKey(null), () => loader.loadBytes(null));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_show) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_childReady) widget.child,
        IgnorePointer(
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) => _Overlay(t: _controller.value),
            ),
          ),
        ),
      ],
    );
  }
}

class _Overlay extends StatelessWidget {
  final double t;

  const _Overlay({required this.t});

  double _seg(double begin, double end, Curve curve) =>
      curve.transform(((t - begin) / (end - begin)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final logoIn = _seg(0.0, 0.26, Curves.easeOutBack);
    final zhIn = _seg(0.16, 0.38, Curves.easeOut);
    final enIn = _seg(0.28, 0.5, Curves.easeOut);
    final out = 1 - _seg(0.84, 1.0, Curves.easeIn);
    final walk = _seg(0.12, 0.88, Curves.easeInOut);
    final size = MediaQuery.sizeOf(context);

    // 背景淡出；其他東西各自淡出，避免整個畫面一起做半透明。
    final bg = context.appColors.paper.withValues(alpha: out);

    return ColoredBox(
      color: bg,
      child: Stack(
        children: [
          Align(
            alignment: const Alignment(0, -0.14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Transform.scale(
                  scale: 0.4 + 0.6 * logoIn,
                  child: Opacity(
                    opacity: (logoIn * out).clamp(0.0, 1.0),
                    child: const HualaLogo(size: 128),
                  ),
                ),
                const SizedBox(height: 20),
                Opacity(
                  opacity: zhIn * out,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - zhIn)),
                    child: const HualaWordmark(height: 50),
                  ),
                ),
                const SizedBox(height: 10),
                Opacity(
                  opacity: enIn * out,
                  child: Transform.translate(
                    offset: Offset(0, 8 * (1 - enIn)),
                    child: const HualaWordmark(height: 20, chinese: false),
                  ),
                ),
              ],
            ),
          ),
          Positioned(
            bottom: size.height * 0.08,
            left: 0,
            // 只移動位置，不重新排版；花拉本身（GIF）當成不變的子元件。
            child: Transform.translate(
              offset: Offset(size.width + 20 - (size.width + 140) * walk, 0),
              child: Opacity(
                opacity: (_seg(0.0, 0.1, Curves.easeOut) * out).clamp(0.0, 1.0),
                child: const MascotLoading(size: 92),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
