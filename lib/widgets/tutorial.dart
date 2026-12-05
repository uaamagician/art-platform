import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_theme.dart';
import 'app_bottom_nav.dart';
import 'mascot.dart';
import 'motion.dart';

const _seenKey = 'tutorialSeen_v1';

/// 第一次開 App 時自動開始導覽（只跳一次）。IntroGate 播完開場動畫後呼叫。
Future<void> maybeShowFirstRunTutorial(BuildContext context) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_seenKey) ?? false) return;
    await prefs.setBool(_seenKey, true);
    if (!context.mounted) return;
    await showTutorial(context);
  } catch (_) {
    // 教學只是加分，出錯就算了。
  }
}

/// 開始導覽：在主畫面上蓋一層聚光燈，花拉一個一個指給你看。
/// 花拉被點到、設定頁的「使用教學」都用這個。
Future<void> showTutorial(BuildContext context) {
  final navigator = Navigator.of(context, rootNavigator: true);
  // 從其他頁面打開時先回到主畫面，聚光燈才會對到底部導覽。
  navigator.popUntil((route) => route.isFirst);
  return navigator.push<void>(
    PageRouteBuilder<void>(
      opaque: false,
      barrierDismissible: false,
      transitionDuration: const Duration(milliseconds: 350),
      reverseTransitionDuration: const Duration(milliseconds: 250),
      pageBuilder: (context, _, _) => const _CoachTour(),
      transitionsBuilder: (context, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class _Stop {
  final String title;
  final String body;

  /// 對應 [AppBottomNav.slotKeys]；null 表示置中的卡片（開場、結尾）。
  final int? slot;
  final int mascot;

  const _Stop(this.title, this.body, this.slot, this.mascot);
}

const _stops = [
  _Stop('歡迎來到畫啦！', '我是花拉，這是給創作者的藝術投稿平台。我帶你看看底下這排按鈕，只要一分鐘。', null, 0),
  _Stop('探索', '用分類、熱門標籤和搜尋找作品，也能看創作者、委託和改圖。', 0, 1),
  _Stop('群組', '建立公開或私人群組，聊天、在白板上一起畫。私人群組用邀請碼加入。', 1, 2),
  _Stop('主頁', '「推薦」看大家的新作，「追蹤中」只看你追蹤的人，左右滑動就能切換。', 2, 0),
  _Stop('發布', '選好圖片、分類和標籤就能投稿。發布成功我會幫你慶祝！', 3, 1),
  _Stop('個人', '這裡有你的等級、成就和作品。多互動就能解鎖更多成就。', 4, 2),
  _Stop('開始吧！', '之後想再看，點個人頁上散步的花拉，或設定裡的「使用教學」。', null, 1),
];

class _CoachTour extends StatefulWidget {
  const _CoachTour();

  @override
  State<_CoachTour> createState() => _CoachTourState();
}

class _CoachTourState extends State<_CoachTour> with TickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  int _index = 0;
  Rect? _from;
  Rect? _to;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _go(0, first: true));
  }

  @override
  void dispose() {
    _move.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Rect? _rectOf(int? slot) {
    if (slot == null) return null;
    final ctx = AppBottomNav.slotKeys[slot].currentContext;
    final box = ctx?.findRenderObject();
    if (box is! RenderBox || !box.attached) return null;
    final r = box.localToGlobal(Offset.zero) & box.size;
    // 一般項目的範圍包含上下留白，縮成剛好圈住圖示和字；主頁是圓鈕，多留一圈光暈。
    return slot == AppBottomNav.homeIndex
        ? r.inflate(7)
        : Rect.fromCenter(
            center: r.center,
            width: math.min(r.width, 74),
            height: r.height - 6,
          );
  }

  void _go(int i, {bool first = false}) {
    final next = _rectOf(_stops[i].slot);
    setState(() {
      _from = first ? next : _currentRect();
      _to = next;
      _index = i;
    });
    _move.forward(from: 0);
  }

  Rect? _currentRect() {
    if (_to == null) return null;
    if (_from == null) return _to;
    return Rect.lerp(_from, _to, Curves.easeInOutCubic.transform(_move.value));
  }

  void _next() {
    if (_index == _stops.length - 1) {
      Navigator.of(context).pop();
    } else {
      _go(_index + 1);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final size = MediaQuery.sizeOf(context);
    final stop = _stops[_index];
    final last = _index == _stops.length - 1;

    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          // 暗色遮罩，挖一個洞照亮目前說明的按鈕；點哪裡都會進到下一步。
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _next,
              child: AnimatedBuilder(
                animation: Listenable.merge([_move, _pulse]),
                builder: (context, _) {
                  final rect = _to == null
                      ? null
                      : Rect.lerp(
                          _from ?? _to,
                          _to,
                          Curves.easeInOutCubic.transform(_move.value),
                        );
                  return CustomPaint(
                    painter: _SpotlightPainter(
                      hole: rect,
                      pulse: Curves.easeInOut.transform(_pulse.value),
                      scrim: Colors.black.withValues(alpha: 0.78),
                    ),
                  );
                },
              ),
            ),
          ),
          // 說明卡片
          AnimatedBuilder(
            animation: _move,
            builder: (context, _) {
              final hole = _to;
              final center = hole == null;
              final cardWidth = math.min(size.width - 40, 360.0);
              final cardLeft = (size.width - cardWidth) / 2;
              final top = center ? null : hole.top - 16;
              return Positioned(
                left: cardLeft,
                width: cardWidth,
                top: center ? size.height * 0.27 : null,
                bottom: center ? null : size.height - (top ?? 0),
                child: _card(context, stop, last, cardWidth, hole, colors),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _card(
    BuildContext context,
    _Stop stop,
    bool last,
    double width,
    Rect? hole,
    AppPalette colors,
  ) {
    final center = hole == null;
    // 箭頭對準目標的水平中心。
    final arrowX = center
        ? 0.0
        : (hole.center.dx - (MediaQuery.sizeOf(context).width - width) / 2)
              .clamp(34.0, width - 34.0);
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (child, animation) => FadeTransition(
        opacity: animation,
        child: SlideTransition(
          position: Tween(
            begin: const Offset(0, 0.06),
            end: Offset.zero,
          ).animate(animation),
          child: child,
        ),
      ),
      child: Column(
        key: ValueKey(_index),
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: width,
                margin: EdgeInsets.only(top: center ? 70 : 54),
                padding: EdgeInsets.fromLTRB(22, center ? 68 : 26, 22, 18),
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(color: hualaTeal.withValues(alpha: 0.35)),
                  boxShadow: [
                    BoxShadow(
                      color: hualaTeal.withValues(alpha: 0.28),
                      blurRadius: 30,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: center
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: center
                          ? MainAxisAlignment.center
                          : MainAxisAlignment.start,
                      children: [
                        if (!center)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 2,
                            ),
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              color: colors.cyanBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '$_index / ${_stops.length - 2}',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: colors.auxiliary,
                              ),
                            ),
                          ),
                        Text(
                          stop.title,
                          style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      stop.body,
                      textAlign: center ? TextAlign.center : TextAlign.start,
                      style: TextStyle(
                        fontSize: 14.5,
                        height: 1.6,
                        color: colors.sub,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        if (!last)
                          TextButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(
                              '跳過',
                              style: TextStyle(color: colors.muted),
                            ),
                          ),
                        const Spacer(),
                        Pressable(
                          onTap: _next,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 26,
                              vertical: 11,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(22),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF58D0D1), Color(0xFF2A9B9C)],
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: hualaTeal.withValues(alpha: 0.4),
                                  blurRadius: 12,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                            ),
                            child: Text(
                              last ? '開始使用' : (_index == 0 ? '出發' : '下一個'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              // 花拉探頭出來（置中卡片在最上面，其他的坐在卡片右上角）。
              Positioned(
                top: 0,
                left: center ? 0 : null,
                right: center ? 0 : 18,
                child: Center(
                  child: FadeInUp(
                    distance: 14,
                    child: MascotFace.happy(
                      size: center ? 130 : 92,
                      variant: stop.mascot,
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (!center)
            // 往下指向目標的小箭頭。
            SizedBox(
              width: width,
              height: 12,
              child: CustomPaint(painter: _ArrowPainter(arrowX, colors.card)),
            ),
        ],
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  final double x;
  final Color color;

  _ArrowPainter(this.x, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(x - 11, 0)
      ..lineTo(x, size.height)
      ..lineTo(x + 11, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_ArrowPainter old) => old.x != x || old.color != color;
}

class _SpotlightPainter extends CustomPainter {
  final Rect? hole;
  final double pulse;
  final Color scrim;

  _SpotlightPainter({
    required this.hole,
    required this.pulse,
    required this.scrim,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final full = Path()..addRect(Offset.zero & size);
    final rect = hole;
    if (rect == null) {
      canvas.drawPath(full, Paint()..color = scrim);
      return;
    }
    final rr = RRect.fromRectAndRadius(
      rect,
      Radius.circular(math.min(rect.width, rect.height) / 2),
    );
    final cut = Path.combine(
      PathOperation.difference,
      full,
      Path()..addRRect(rr),
    );
    canvas.drawPath(cut, Paint()..color = scrim);
    // 呼吸的光圈。
    canvas.drawRRect(
      rr.inflate(2 + 4 * pulse),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = hualaTeal.withValues(alpha: 0.9 - 0.4 * pulse)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 2 + 3 * pulse),
    );
    canvas.drawRRect(
      rr.inflate(1),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  @override
  bool shouldRepaint(_SpotlightPainter old) =>
      old.hole != hole || old.pulse != pulse || old.scrim != scrim;
}

/// 會在一條線上來回散步的花拉（用走路 GIF）。點它會打開教學。
class MascotWalker extends StatefulWidget {
  final double size;

  const MascotWalker({super.key, this.size = 64});

  @override
  State<MascotWalker> createState() => _MascotWalkerState();
}

class _MascotWalkerState extends State<MascotWalker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 14),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final travel = (box.maxWidth - widget.size).clamp(0.0, 9999.0);
        return SizedBox(
          height: widget.size,
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, child) {
              // 花拉原圖面朝左：0~0.5 往左走，0.5~1 轉身（翻面）往右走。
              final v = _controller.value;
              final toLeft = v < 0.5;
              final leg = Curves.easeInOut.transform(
                (toLeft ? v : v - 0.5) * 2,
              );
              final x = travel * (toLeft ? 1 - leg : leg);
              return Stack(
                children: [
                  Positioned(
                    left: x,
                    bottom: 0,
                    child: Transform.flip(flipX: !toLeft, child: child),
                  ),
                ],
              );
            },
            child: Tooltip(
              message: '點我看使用教學',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showTutorial(context),
                child: Image.asset(
                  HualaAssets.walk,
                  height: widget.size,
                  gaplessPlayback: true,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
