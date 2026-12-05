import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_profile.dart';
import '../services/auth_service.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../utils/level.dart';
import 'mascot.dart';

/// 失敗時的提示：花拉哭哭＋一句說明。
Future<void> showSadDialog(
  BuildContext context, {
  String title = '哎呀，失敗了',
  required String message,
}) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MascotFace.sad(size: 130, seed: DateTime.now().millisecond),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(color: context.appColors.muted, height: 1.5),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('知道了'),
        ),
      ],
    ),
  );
}

/// 升級動畫：花拉開心跳、彩帶往外噴、等級數字彈出來。
Future<void> showLevelUpDialog(BuildContext context, int level) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '升級',
    barrierColor: Colors.black54,
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (context, _, _) => _LevelUpCard(level: level),
    transitionBuilder: (context, animation, _, child) => FadeTransition(
      opacity: animation,
      child: ScaleTransition(
        scale: CurvedAnimation(parent: animation, curve: Curves.easeOutBack),
        child: child,
      ),
    ),
  );
}

class _LevelUpCard extends StatefulWidget {
  final int level;

  const _LevelUpCard({required this.level});

  @override
  State<_LevelUpCard> createState() => _LevelUpCardState();
}

class _LevelUpCardState extends State<_LevelUpCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  )..forward();

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Center(
      child: Material(
        color: Colors.transparent,
        child: SizedBox(
          width: 300,
          height: 380,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              Container(
                decoration: BoxDecoration(
                  color: colors.card,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: colors.line),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _burst,
                    builder: (context, _) => CustomPaint(
                      painter: _ConfettiPainter(
                        _burst.value,
                        [colors.primary, colors.auxiliary, colors.vermilion],
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const MascotFace.happy(size: 150),
                  const SizedBox(height: 14),
                  Text(
                    '升級了！',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: colors.primary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.2, end: 1),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.elasticOut,
                    builder: (context, v, child) =>
                        Transform.scale(scale: v, child: child),
                    child: Text(
                      'Lv.${widget.level}',
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '繼續創作，花拉陪你！',
                    style: TextStyle(color: colors.muted),
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('太棒了'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  final List<Color> colors;

  _ConfettiPainter(this.t, this.colors);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.34);
    final fade = (1 - ((t - 0.55) / 0.45)).clamp(0.0, 1.0);
    final ease = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 28; i++) {
      final angle = (i / 28) * math.pi * 2 + (i.isEven ? 0.12 : -0.08);
      final reach = 90 + (i % 5) * 26.0;
      final fall = 40 * t * t;
      final p =
          center + Offset(math.cos(angle), math.sin(angle)) * reach * ease +
          Offset(0, fall);
      final paint = Paint()
        ..color = colors[i % colors.length].withValues(alpha: fade);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(angle + t * 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 12, height: 7),
          const Radius.circular(2),
        ),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}

/// 記住每個人上次看到的等級，變高了就跳升級動畫。
/// 第一次看到（還沒記錄）只記下來，不會跳。
class LevelUpWatcher {
  static bool _showing = false;

  /// 已經算好統計時用這個（例如個人頁剛載完）。
  static Future<void> check(BuildContext context, UserStats stats) async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null || _showing) return;
    final level = computeLevel(stats).level;
    try {
      final prefs = await SharedPreferences.getInstance();
      final key = 'lastSeenLevel_$uid';
      final last = prefs.getInt(key);
      await prefs.setInt(key, level);
      if (last == null || level <= last) return;
      if (!context.mounted) return;
      _showing = true;
      await showLevelUpDialog(context, level);
    } catch (_) {
      // 升級動畫只是加分，出錯就算了。
    } finally {
      _showing = false;
    }
  }

  /// 做完一件會加經驗的事（例如發布）之後用這個：自己去抓最新統計。
  static Future<void> checkCurrentUser(BuildContext context) async {
    final uid = AuthService().currentUser?.uid;
    if (uid == null) return;
    try {
      final service = ProfileService();
      final profile = await service.fetchProfile(uid);
      final stats = await service.fetchStats(uid, profile: profile);
      if (!context.mounted) return;
      await check(context, stats);
    } catch (_) {}
  }
}
