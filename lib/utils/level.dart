import 'dart:math';

import '../models/user_profile.dart';

/// Experience is never shown as a number; only the level and a progress bar are.
class LevelInfo {
  final int level;
  final double progress;

  const LevelInfo(this.level, this.progress);
}

int _xp(UserStats s) =>
    30 * s.posts + 5 * s.comments + 2 * s.liked + 4 * s.followers + s.following;

int _xpForLevel(int level) => 20 * (level - 1) * (level - 1);

LevelInfo computeLevel(UserStats stats) {
  final xp = _xp(stats);
  final level = 1 + sqrt(xp / 20).floor();
  final base = _xpForLevel(level);
  final next = _xpForLevel(level + 1);
  return LevelInfo(level, ((xp - base) / (next - base)).clamp(0.0, 1.0));
}

class Achievement {
  final String title;
  final String description;
  final bool unlocked;

  /// 圖示種類：posts／followers／liked／comments／following／all／level。
  final String kind;

  const Achievement(this.title, this.description, this.unlocked, [this.kind = 'all']);
}

List<Achievement> achievementsFor(UserStats s) => [
      // 發布
      Achievement('初次發布', '發布第一件作品', s.posts >= 1, 'posts'),
      Achievement('三件作品', '發布 3 件作品', s.posts >= 3, 'posts'),
      Achievement('多產創作者', '發布 10 件作品', s.posts >= 10, 'posts'),
      Achievement('創作大師', '發布 30 件作品', s.posts >= 30, 'posts'),
      // 粉絲
      Achievement('第一位粉絲', '獲得第 1 位粉絲', s.followers >= 1, 'followers'),
      Achievement('小有名氣', '獲得 5 位粉絲', s.followers >= 5, 'followers'),
      Achievement('人氣新星', '獲得 10 位粉絲', s.followers >= 10, 'followers'),
      Achievement('萬人迷', '獲得 50 位粉絲', s.followers >= 50, 'followers'),
      // 按讚
      Achievement('第一個讚', '按讚第 1 件作品', s.liked >= 1, 'liked'),
      Achievement('熱心讀者', '按讚 20 件作品', s.liked >= 20, 'liked'),
      Achievement('按讚達人', '按讚 100 件作品', s.liked >= 100, 'liked'),
      // 留言
      Achievement('開口說話', '留下第 1 則留言', s.comments >= 1, 'comments'),
      Achievement('話題製造機', '留言 20 次', s.comments >= 20, 'comments'),
      Achievement('資深評論家', '留言 100 次', s.comments >= 100, 'comments'),
      // 追蹤
      Achievement('初識同好', '追蹤第 1 位創作者', s.following >= 1, 'following'),
      Achievement('社群之友', '追蹤 10 位創作者', s.following >= 10, 'following'),
      // 綜合
      Achievement(
        '全方位玩家',
        '發布、留言、按讚、追蹤都做過',
        s.posts >= 1 && s.comments >= 1 && s.liked >= 1 && s.following >= 1,
        'all',
      ),
      Achievement('升到 Lv.5', '等級達到 5', computeLevel(s).level >= 5, 'level'),
    ];
