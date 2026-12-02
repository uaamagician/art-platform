import 'package:flutter/material.dart';

import '../models/user_profile.dart';
import '../screens/user_profile_screen.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import 'follow_button.dart';
import 'user_avatar.dart';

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
            const Text('讀取失敗，請確認網路連線'),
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
      return const Center(child: CircularProgressIndicator());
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
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 24),
              itemCount: creators.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final p = creators[index];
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
                                      iconColor: AppPalette.likeColor,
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
