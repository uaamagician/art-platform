import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';

import '../models/post.dart';
import '../theme/app_theme.dart';

class PostCard extends StatelessWidget {
  final Post post;
  final VoidCallback? onTap;
  final bool styleLayout;
  final bool showIconStats;

  const PostCard({
    super.key,
    required this.post,
    this.onTap,
    this.styleLayout = false,
    this.showIconStats = false,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    if (styleLayout) {
      return _buildStyleCard(context);
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                _buildCover(context),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Row(
                    children: [
                      if (post.isNsfw) _badge('成人', context.appColors.danger),
                      if (post.isNsfw && post.isAiGenerated)
                        const SizedBox(width: 4),
                      if (post.isAiGenerated) _badge('AI', Colors.blueGrey),
                    ],
                  ),
                ),
                if (post.imageUrls.length > 1)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: _badge('${post.imageUrls.length} 張', Colors.black54),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    post.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 10,
                        backgroundColor: colorScheme.primaryContainer,
                        backgroundImage: post.userPhotoUrl.isNotEmpty
                            ? CachedNetworkImageProvider(post.userPhotoUrl)
                            : null,
                        child: post.userPhotoUrl.isEmpty
                            ? Text(
                                post.userName.isNotEmpty
                                    ? post.userName[0]
                                    : '?',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          post.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Flexible(
                        child: Chip(
                          label: Text(
                            post.category,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 11),
                          ),
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (showIconStats) ...[
                        Icon(
                          Icons.favorite_border,
                          size: 14,
                          color: context.appColors.muted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${post.likesCount}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        const SizedBox(width: 7),
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 14,
                          color: context.appColors.muted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${post.commentsCount}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ] else
                        Text(
                          '讚 ${post.likesCount}  留言 ${post.commentsCount}',
                          style: Theme.of(context).textTheme.bodySmall,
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

  Widget _buildStyleCard(BuildContext context) {
    return Card(
      color: Colors.transparent,
      elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Stack(
                children: [
                  _buildCover(context, aspectRatio: 0.9),
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Row(
                      children: [
                        if (post.isNsfw) _badge('成人', context.appColors.danger),
                        if (post.isNsfw && post.isAiGenerated)
                          const SizedBox(width: 4),
                        if (post.isAiGenerated) _badge('AI', Colors.blueGrey),
                      ],
                    ),
                  ),
                  if (post.imageUrls.length > 1)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: _badge(
                        '${post.imageUrls.length} 張',
                        Colors.black54,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          post.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.favorite,
                        size: 15,
                        color: context.appColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${post.likesCount}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          post.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: context.appColors.muted,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chat_bubble_outline,
                        size: 14,
                        color: context.appColors.muted,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${post.commentsCount}',
                        style: TextStyle(
                          color: context.appColors.muted,
                          fontSize: 12,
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

  Widget _buildCover(BuildContext context, {double aspectRatio = 1.2}) {
    final image = CachedNetworkImage(
      imageUrl: post.imageUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      placeholder: (context, url) => Container(
        color: context.appColors.fill,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(strokeWidth: 2),
      ),
      errorWidget: (context, url, error) => Container(
        color: context.appColors.fill,
        alignment: Alignment.center,
        child: Text('圖片載入失敗', style: TextStyle(color: context.appColors.muted)),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(1.5),
      decoration: BoxDecoration(
        color: context.appColors.fillLine,
        borderRadius: BorderRadius.circular(15),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: AspectRatio(aspectRatio: aspectRatio, child: image),
      ),
    );
  }

  Widget _badge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Colors.white, fontSize: 10),
      ),
    );
  }
}
