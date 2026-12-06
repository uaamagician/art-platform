import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../screens/user_profile_screen.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import 'follow_button.dart';
import 'user_avatar.dart';
import 'mascot.dart';
import 'motion.dart';

/// 創作者名錄: creators ranked by how many works they have published.
class CreatorDirectory extends StatefulWidget {
  const CreatorDirectory({super.key});

  @override
  State<CreatorDirectory> createState() => _CreatorDirectoryState();
}

class _CreatorDirectoryState extends State<CreatorDirectory> {
  List<UserProfile>? _creators;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await ProfileService().topCreators();
      if (!mounted) return;
      setState(() {
        _creators = list;
        _error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (_creators == null) _error = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null && _creators == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const MascotNotice.sad('讀取失敗，請確認網路連線'),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () {
                setState(() => _error = null);
                _load();
              },
              child: const Text('重試'),
            ),
          ],
        ),
      );
    }
    final creators = _creators;
    if (creators == null) {
      return const MascotLoading();
    }

    return RefreshIndicator(
      color: context.appColors.vermilion,
      onRefresh: _load,
      child: creators.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                SizedBox(height: 120),
                Center(
                  child: Text(
                    '還沒有創作者',
                    style: TextStyle(color: context.appColors.muted),
                  ),
                ),
              ],
            )
          : ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: EdgeInsets.fromLTRB(14, 8, 14, 24 + MediaQuery.paddingOf(context).bottom),
              itemCount: creators.length + 1,
              separatorBuilder: (context, index) =>
                  SizedBox(height: index == 0 ? 14 : 8),
              itemBuilder: (context, index) {
                if (index == 0) return _buildHot(creators);
                final p = creators[index - 1];
                return Material(
                  color: context.appColors.card,
                  borderRadius: BorderRadius.circular(22),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => UserProfileScreen(
                          uid: p.uid,
                          fallbackName: p.displayName,
                          fallbackPhoto: p.photoUrl,
                          fallbackBio: p.bio,
                        ),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          UserAvatar(
                            photoUrl: p.photoUrl,
                            name: p.nameOrDefault,
                            radius: 25,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  p.nameOrDefault,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Wrap(
                                  spacing: 10,
                                  children: [
                                    _stat(
                                      Icons.people_alt_outlined,
                                      p.postCount,
                                    ),
                                    _stat(
                                      Icons.favorite,
                                      p.likedCount,
                                    ),
                                    _stat(
                                      Icons.chat_bubble_outline,
                                      p.commentCount,
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          FollowButton(
                            targetUid: p.uid,
                            primaryColor: context.appColors.primary,
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
    );
  }

  void _openProfile(UserProfile p) => Navigator.of(context).push(
    MaterialPageRoute(
      builder: (context) => UserProfileScreen(
        uid: p.uid,
        fallbackName: p.displayName,
        fallbackPhoto: p.photoUrl,
        fallbackBio: p.bio,
      ),
    ),
  );

  /// 熱門創作者：作品最多的前 10 位，橫向滑動，沒有外框。
  Widget _buildHot(List<UserProfile> creators) {
    final hot = creators.take(10).toList();
    final colors = context.appColors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(2, 4, 2, 10),
          child: Row(
            children: [
              Container(
                width: 3,
                height: 15,
                decoration: BoxDecoration(
                  color: hualaTeal,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 8),
              const Text(
                '熱門創作者',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
              const SizedBox(width: 6),
              Text(
                '依作品數排名',
                style: TextStyle(fontSize: 11, color: colors.faint),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            itemCount: hot.length,
            separatorBuilder: (context, index) => const SizedBox(width: 14),
            itemBuilder: (context, i) {
              final p = hot[i];
              return Pressable(
                onTap: () => _openProfile(p),
                child: SizedBox(
                  width: 74,
                  child: Column(
                    children: [
                      Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(2.5),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: i < 3
                                  ? const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [hualaTeal, Color(0xFFF2C14E)],
                                    )
                                  : null,
                              color: i < 3 ? null : colors.fillLine,
                            ),
                            child: UserAvatar(
                              photoUrl: p.photoUrl,
                              name: p.nameOrDefault,
                              radius: 29,
                            ),
                          ),
                          Positioned(
                            right: -2,
                            bottom: -2,
                            child: Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: i < 3 ? hualaTeal : colors.muted,
                                border: Border.all(
                                  color: Theme.of(context)
                                      .scaffoldBackgroundColor,
                                  width: 2,
                                ),
                              ),
                              child: Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 7),
                      Text(
                        p.nameOrDefault,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '${p.postCount} 件作品',
                        style: TextStyle(fontSize: 10.5, color: colors.faint),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _stat(IconData icon, int count, {Color? iconColor}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 13, color: iconColor ?? context.appColors.muted),
      const SizedBox(width: 3),
      Text(
        '$count',
        style: TextStyle(fontSize: 11, color: context.appColors.muted),
      ),
    ],
  );
}
