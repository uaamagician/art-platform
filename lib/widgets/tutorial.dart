import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
                      scrim: const Color(0xFF06191A).withValues(alpha: 0.93),
                    ),
                  );
                },
              ),
            ),
          ),
          // 說明文字：不放在方框裡，直接寫在暗色畫面上。
          Builder(
            builder: (context) {
              final hole = _to;
              final center = hole == null;
              return Positioned(
                left: 0,
                right: 0,
                top: center ? size.height * 0.2 : null,
                bottom: center ? null : size.height - hole.top + 10,
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 360),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0, 0.05),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: KeyedSubtree(
                    key: ValueKey(_index),
                    child: center
                        ? _centerText(stop, last)
                        : _targetText(stop, hole, size.width),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _controls({required bool last, required bool center}) {
    return Row(
      mainAxisAlignment: center
          ? MainAxisAlignment.center
          : MainAxisAlignment.spaceBetween,
      children: [
        if (!last)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => Navigator.of(context).pop(),
            child: Padding(
              padding: EdgeInsets.fromLTRB(0, 12, center ? 28 : 12, 12),
              child: Text(
                '跳過',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  letterSpacing: 2,
                ),
              ),
            ),
          ),
        // 不做實心按鈕：只有文字加一條青綠細線和箭頭，像書籍的翻頁提示。
        Pressable(
          onTap: _next,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.only(bottom: 6),
                  decoration: const BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: hualaTeal, width: 1.5),
                    ),
                  ),
                  child: Text(
                    last ? '開始使用' : (center ? '出發' : '下一步'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 3,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Padding(
                  padding: EdgeInsets.only(bottom: 6),
                  child: Icon(
                    Icons.east_rounded,
                    size: 18,
                    color: hualaTeal,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 開場、結尾：花拉在上、文字置中。
  Widget _centerText(_Stop stop, bool last) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 36),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MascotFace.happy(size: 150, variant: stop.mascot, animate: false),
          const SizedBox(height: 22),
          Text(
            stop.title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            stop.body,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.72),
              fontSize: 15,
              height: 1.8,
            ),
          ),
          const SizedBox(height: 18),
          _controls(last: last, center: true),
        ],
      ),
    );
  }

  /// 指向底部按鈕：大大的編號、標題、說明，一條細線連到被照亮的按鈕。
  Widget _targetText(_Stop stop, Rect hole, double width) {
    final n = _index.toString().padLeft(2, '0');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 30),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      n,
                      style: TextStyle(
                        fontSize: 68,
                        height: 0.95,
                        fontWeight: FontWeight.w200,
                        color: hualaTeal.withValues(alpha: 0.95),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      stop.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 27,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      stop.body,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.74),
                        fontSize: 14.5,
                        height: 1.75,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MascotFace.happy(size: 104, variant: stop.mascot, animate: false),
            ],
          ),
          const SizedBox(height: 6),
          _controls(last: false, center: false),
          // 細線從文字一路連到目標。
          SizedBox(
            height: 30,
            width: double.infinity,
            child: CustomPaint(painter: _LinePainter(hole.center.dx - 30)),
          ),
        ],
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  final double x;

  _LinePainter(this.x);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromLTWH(x - 0.75, 0, 1.5, size.height);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [hualaTeal.withValues(alpha: 0), hualaTeal],
        ).createShader(rect),
    );
    canvas.drawCircle(
      Offset(x, size.height - 1),
      3.5,
      Paint()..color = hualaTeal,
    );
  }

  @override
  bool shouldRepaint(_LinePainter old) => old.x != x;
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
                child: WalkSprite(height: widget.size),
              ),
            ),
          ),
        );
      },
    );
  }
}
