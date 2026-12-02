import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../models/post.dart';
import '../screens/user_profile_screen.dart';
import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import 'feed_like_button.dart';
import 'follow_button.dart';
import 'user_avatar.dart';

/// Narrow home feed card used by the two-column layout.
class FeedPostTile extends StatelessWidget {
  final Post post;
  final VoidCallback onTap;

  const FeedPostTile({super.key, required this.post, required this.onTap});

  static const _footerStyle = TextStyle(fontSize: 11, color: AppColors.faint);

  @override
  Widget build(BuildContext context) {
    final name = post.userName.isNotEmpty ? post.userName : '創作者';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: cardDecoration(radius: 16),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildArtwork(
              (post.aspectRatio ?? 1.0).clamp(0.75, 1.4).toDouble(),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: GestureDetector(
                          onTap: () => _openAuthor(context),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              UserAvatar(
                                photoUrl: post.userPhotoUrl,
                                name: name,
                                radius: 11,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      FollowButton(targetUid: post.userId, compact: true),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    post.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (post.description.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      post.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: _footerStyle,
                    ),
                  ],
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      FeedLikeButton(post: post, compact: true),
                      Text('留言 ${post.commentsCount}', style: _footerStyle),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          timeAgo(post.createdAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: _footerStyle,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArtwork(double aspectRatio) => AspectRatio(
    aspectRatio: aspectRatio,
    child: CachedNetworkImage(
      imageUrl: post.imageUrl,
      width: double.infinity,
      fit: BoxFit.cover,
      placeholder: (context, url) => const ColoredBox(
        color: AppColors.tint,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      errorWidget: (context, url, error) => const ColoredBox(
        color: AppColors.tint,
        child: Center(child: Icon(Icons.image_not_supported_outlined)),
      ),
    ),
  );

  void _openAuthor(BuildContext context) {
    if (post.userId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => UserProfileScreen(
          uid: post.userId,
          fallbackName: post.userName,
          fallbackPhoto: post.userPhotoUrl,
          fallbackBio: post.userBio,
        ),
      ),
    );
  }
}
