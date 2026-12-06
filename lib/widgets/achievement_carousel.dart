import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import '../utils/level.dart';
import 'mascot.dart';
import 'motion.dart';

/// 成就區：一次只露出一張卡片，左右滑動切換（已解鎖的排前面），
/// 下面是進度條和頁點。比一次全部攤開整齊，也有「收集」的感覺。
class AchievementCarousel extends StatefulWidget {
  final List<Achievement> achievements;

  const AchievementCarousel({super.key, required this.achievements});

  @override
  State<AchievementCarousel> createState() => _AchievementCarouselState();
}

class _AchievementCarouselState extends State<AchievementCarousel> {
  final _controller = PageController(viewportFraction: 0.8);
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  static IconData _icon(String kind) => switch (kind) {
    'posts' => Icons.brush_rounded,
    'followers' => Icons.groups_rounded,
    'liked' => Icons.favorite_rounded,
    'comments' => Icons.chat_bubble_rounded,
    'following' => Icons.person_add_alt_1_rounded,
    'level' => Icons.emoji_events_rounded,
    _ => Icons.auto_awesome_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final sorted = [
      ...widget.achievements.where((a) => a.unlocked),
      ...widget.achievements.where((a) => !a.unlocked),
    ];
    final unlocked = widget.achievements.where((a) => a.unlocked).length;
    final total = widget.achievements.length;

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                const Text(
                  '成就',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.cyanBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '$unlocked / $total',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: colors.auxiliary,
                    ),
                  ),
                ),
                const Spacer(),
                Pressable(
                  onTap: () => _showAll(sorted),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '查看全部',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: colors.auxiliary,
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: colors.auxiliary,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: total == 0 ? 0 : unlocked / total),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => LinearProgressIndicator(
                  value: v,
                  minHeight: 6,
                  color: hualaTeal,
                  backgroundColor: colors.tint,
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 124,
            child: PageView.builder(
              controller: _controller,
              padEnds: false,
              itemCount: sorted.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) => AnimatedBuilder(
                animation: _controller,
                builder: (context, _) {
                  final page =
                      _controller.hasClients &&
                          _controller.position.haveDimensions
                      ? _controller.page ?? _page.toDouble()
                      : _page.toDouble();
                  final near = (1 - (page - i).abs()).clamp(0.0, 1.0);
                  return Padding(
                    padding: EdgeInsets.only(left: i == 0 ? 18 : 6, right: 6),
                    child: Transform.scale(
                      scale: 0.93 + 0.07 * near,
                      child: GestureDetector(
                        onTap: () => _showAll(sorted),
                        child: _card(sorted[i]),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(child: _dots(sorted.length)),
        ],
      ),
    );
  }

  void _goTo(int i) => _controller.animateToPage(
    i,
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutCubic,
  );

  /// 下面的頁點：可以直接點某一點跳過去，也可以在上面左右拖著切換。
  Widget _dots(int count) {
    final colors = context.appColors;
    const slot = 9.0; // 每個點佔的寬度（含間距）；選中的那個會拉長
    final width = count * slot + 12;
    int indexAt(double dx) =>
        ((dx - 6) / slot).floor().clamp(0, count - 1).toInt();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) => _goTo(indexAt(d.localPosition.dx)),
      onHorizontalDragUpdate: (d) {
        final i = indexAt(d.localPosition.dx);
        if (i != _page) _controller.jumpToPage(i);
      },
      child: Container(
        height: 30,
        width: width,
        alignment: Alignment.center,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < count; i++)
              AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: i == _page ? 14 : 5,
                height: 5,
                decoration: BoxDecoration(
                  color: i == _page ? hualaTeal : colors.line,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 全部成就：往上拉的清單，已解鎖在前面。
  void _showAll(List<Achievement> sorted) {
    final unlocked = sorted.where((a) => a.unlocked).length;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        minChildSize: 0.4,
        maxChildSize: 0.95,
        builder: (context, scroll) => ListView.separated(
          controller: scroll,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 28),
          itemCount: sorted.length + 1,
          separatorBuilder: (context, i) => const SizedBox(height: 10),
          itemBuilder: (context, i) {
            if (i == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Text(
                      '全部成就',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '已解鎖 $unlocked / ${sorted.length}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: this.context.appColors.auxiliary,
                      ),
                    ),
                  ],
                ),
              );
            }
            return SizedBox(height: 108, child: _card(sorted[i - 1]));
          },
        ),
      ),
    );
  }

  Widget _card(Achievement a) {
    final colors = context.appColors;
    final on = a.unlocked;
    final fg = on ? Colors.white : colors.muted;
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: on
            ? const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF58D0D1), hualaTeal, Color(0xFF2A9B9C)],
              )
            : null,
        color: on ? null : colors.tint.withValues(alpha: 0.7),
        boxShadow: on
            ? [
                BoxShadow(
                  color: hualaTeal.withValues(alpha: 0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: Stack(
        children: [
          // 右下角的變色龍浮水印。
          Positioned(
            right: -14,
            bottom: -12,
            child: Opacity(
              opacity: on ? 0.22 : 0.08,
              child: ColorFiltered(
                colorFilter: on
                    ? const ColorFilter.mode(Colors.white, BlendMode.srcIn)
                    : ColorFilter.mode(colors.muted, BlendMode.srcIn),
                child: const HualaLogo(size: 96),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: on
                        ? Colors.white.withValues(alpha: 0.25)
                        : colors.line.withValues(alpha: 0.6),
                  ),
                  child: Icon(
                    on ? _icon(a.kind) : Icons.lock_outline_rounded,
                    color: fg,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        a.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: on ? Colors.white : colors.ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        a.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: on
                              ? Colors.white.withValues(alpha: 0.9)
                              : colors.muted,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        on ? '已解鎖' : '還沒解鎖',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                          color: on
                              ? Colors.white.withValues(alpha: 0.95)
                              : colors.faint,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
