import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'tutorial.dart';

/// 品牌素材（logo、字標）與吉祥物「花拉」的圖片路徑，集中在這裡方便替換。
class HualaAssets {
  static const logo = 'assets/brand/huala_logo.png';
  static const wordmarkZh = 'assets/brand/huala_zh.svg'; // 畫啦！
  static const wordmarkEn = 'assets/brand/huala_text.svg'; // huala
  /// 走路動畫的 8 張分格圖（由原本的 GIF 拆出來），用圖片切換比 GIF 順。
  static const walkFrames = [
    'assets/mascot/walk/f1.png',
    'assets/mascot/walk/f2.png',
    'assets/mascot/walk/f3.png',
    'assets/mascot/walk/f4.png',
    'assets/mascot/walk/f5.png',
    'assets/mascot/walk/f6.png',
    'assets/mascot/walk/f7.png',
    'assets/mascot/walk/f8.png',
  ];
  static const idle = 'assets/mascot/idle.png';
  static const happy = [
    'assets/mascot/happy_1.png',
    'assets/mascot/happy_2.png',
    'assets/mascot/happy_3.png',
  ];
  static const sad = [
    'assets/mascot/sad_1.png',
    'assets/mascot/sad_2.png',
    'assets/mascot/sad_3.png',
    'assets/mascot/sad_4.png',
  ];
}

/// 變色龍 logo（方形小圖示用）。
class HualaLogo extends StatelessWidget {
  final double size;

  const HualaLogo({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      HualaAssets.logo,
      width: size,
      height: size * 359 / 381,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
  }
}

/// 字標：中文「畫啦！」或英文「huala」。
class HualaWordmark extends StatelessWidget {
  final double height;
  final bool chinese;

  const HualaWordmark({super.key, this.height = 40, this.chinese = true});

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      chinese ? HualaAssets.wordmarkZh : HualaAssets.wordmarkEn,
      height: height,
    );
  }
}

/// 走路的花拉：一張一張換圖（8 格、每秒 8 張），圖都預先載好，不會在換格時卡頓。
/// 圖片面朝左。
class WalkSprite extends StatefulWidget {
  final double height;

  const WalkSprite({super.key, required this.height});

  /// 提前把 8 張圖載進記憶體（開場動畫會先呼叫）。
  static Future<void> precache(BuildContext context) => Future.wait([
    for (final f in HualaAssets.walkFrames)
      precacheImage(AssetImage(f), context),
  ]);

  @override
  State<WalkSprite> createState() => _WalkSpriteState();
}

class _WalkSpriteState extends State<WalkSprite>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  )..repeat();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WalkSprite.precache(context);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frames = HualaAssets.walkFrames;
    final width = widget.height * 240 / 360;
    return RepaintBoundary(
      child: SizedBox(
        width: width,
        height: widget.height,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final i =
                (_controller.value * frames.length).floor() % frames.length;
            return Image.asset(
              frames[i],
              height: widget.height,
              fit: BoxFit.contain,
              gaplessPlayback: true,
              filterQuality: FilterQuality.medium,
            );
          },
        ),
      ),
    );
  }
}

/// 讀取中：花拉原地走路。整頁等待用，不要放在按鈕裡（按鈕裡請用小圈圈）。
class MascotLoading extends StatelessWidget {
  final double size;
  final String? label;

  const MascotLoading({super.key, this.size = 96, this.label});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          WalkSprite(height: size),
          if (label != null) ...[
            const SizedBox(height: 6),
            Text(
              label!,
              style: TextStyle(color: context.appColors.muted, fontSize: 13),
            ),
          ],
        ],
      ),
    );
  }
}

/// 花拉的表情圖，會輕輕上下晃動。開心用在成功、升級；難過用在失敗；
/// 平常（idle）用在「還沒有東西」的空狀態。
class MascotFace extends StatefulWidget {
  final MascotMood mood;
  final double size;

  /// 指定第幾張；不指定就依 [seed] 挑一張。
  final int? variant;
  final int seed;

  /// false 時完全不動（導覽、說明卡片用）。
  final bool animate;

  const MascotFace.happy({
    super.key,
    this.size = 120,
    this.variant,
    this.seed = 0,
    this.animate = true,
  }) : mood = MascotMood.happy;

  const MascotFace.sad({
    super.key,
    this.size = 120,
    this.variant,
    this.seed = 0,
    this.animate = true,
  }) : mood = MascotMood.sad;

  const MascotFace.idle({super.key, this.size = 120})
    : mood = MascotMood.idle,
      variant = 0,
      seed = 0,
      animate = false;

  @override
  State<MascotFace> createState() => _MascotFaceState();
}

enum MascotMood { happy, sad, idle }

class _MascotFaceState extends State<MascotFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mood = widget.mood;
    final list = switch (mood) {
      MascotMood.happy => HualaAssets.happy,
      MascotMood.sad => HualaAssets.sad,
      MascotMood.idle => const [HualaAssets.idle],
    };
    final index = (widget.variant ?? widget.seed) % list.length;
    final image = Image.asset(
      list[index],
      height: widget.size,
      fit: BoxFit.contain,
      filterQuality: FilterQuality.medium,
    );
    if (!widget.animate) return image;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_controller.value);
        // 開心：跳一跳；難過：慢慢晃；平常：站著不動（要動就用 MascotWalker）。
        final dy = switch (mood) {
          MascotMood.happy => -10 * t,
          MascotMood.sad => 3 * t,
          MascotMood.idle => 0.0,
        };
        final angle = mood == MascotMood.sad
            ? 0.03 * math.sin(t * math.pi * 2)
            : 0.0;
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.rotate(angle: angle, child: child),
        );
      },
      child: image,
    );
  }
}

/// 空狀態／失敗狀態的通用提示：花拉＋一句話。
class MascotNotice extends StatelessWidget {
  final String text;
  final bool sad;
  final double size;

  const MascotNotice(this.text, {super.key, this.sad = false, this.size = 110});

  const MascotNotice.sad(this.text, {super.key, this.size = 110}) : sad = true;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        sad
            ? MascotFace.sad(size: size, seed: text.length)
            : MascotFace.idle(size: size),
        const SizedBox(height: 10),
        Text(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(color: context.appColors.muted, height: 1.5),
        ),
      ],
    );
  }
}

/// 品牌區塊：變色龍 logo、「畫啦！」「huala」字標，旁邊站著花拉。放在設定、關於這類頁面最上面。
class HualaBrandHeader extends StatelessWidget {
  const HualaBrandHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: colors.line),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const HualaLogo(size: 52),
                const SizedBox(height: 12),
                const HualaWordmark(height: 34),
                const SizedBox(height: 6),
                const HualaWordmark(height: 14, chinese: false),
                const SizedBox(height: 8),
                Text(
                  '藝術投稿平台',
                  style: TextStyle(
                    fontSize: 12,
                    letterSpacing: 3,
                    color: colors.muted,
                  ),
                ),
                const SizedBox(height: 10),
                GestureDetector(
                  onTap: () => showTutorial(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: colors.cyanBg,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      '使用教學',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: colors.auxiliary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => showTutorial(context),
            child: const Tooltip(
              message: '點我看使用教學',
              child: MascotFace.idle(size: 130),
            ),
          ),
        ],
      ),
    );
  }
}
