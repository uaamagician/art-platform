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

  TextStyle _footerStyle(BuildContext context) =>
      TextStyle(fontSize: 11, color: context.appColors.faint);

  @override
  Widget build(BuildContext context) {
    final name = post.userName.isNotEmpty ? post.userName : '創作者';

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: cardDecoration(context, radius: 16),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildArtwork(context),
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
                  const SizedBox(height: 2),
                  SizedBox(
                    height: 14,
                    child: post.description.isEmpty
                        ? null
                        : Text(
                            post.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: _footerStyle(context),
                          ),
                  ),
                  const SizedBox(height: 2),
                  Row(
                    children: [
                      FeedLikeButton(post: post, compact: true),
                      const SizedBox(width: 6),
                      Tooltip(
                        message: '留言 ${post.commentsCount}',
                        child: Semantics(
                          label: '留言 ${post.commentsCount}',
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline,
                                size: 12,
                                color: context.appColors.faint,
                              ),
                              const SizedBox(width: 3),
                              Text(
                                '${post.commentsCount}',
                                style: _footerStyle(context),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          timeAgo(post.createdAt),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: _footerStyle(context),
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

  Widget _buildArtwork(BuildContext context) => Container(
    padding: const EdgeInsets.all(1.5),
    decoration: BoxDecoration(
      color: context.appColors.fillLine,
      borderRadius: BorderRadius.circular(15),
    ),
    child: ClipRRect(
      borderRadius: BorderRadius.circular(13),
      child: AspectRatio(
        aspectRatio: 1,
        child: ColoredBox(
          color: context.appColors.fill,
          child: CachedNetworkImage(
            imageUrl: post.imageUrl,
            width: double.infinity,
            fit: BoxFit.contain,
            placeholder: (context, url) => ColoredBox(
              color: context.appColors.tint,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            errorWidget: (context, url, error) => ColoredBox(
              color: context.appColors.tint,
              child: Center(child: Icon(Icons.image_not_supported_outlined)),
            ),
          ),
        ),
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
