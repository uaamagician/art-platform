import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/post.dart';
import '../theme/app_theme.dart';
import 'app_badge.dart';
import 'user_avatar.dart';

/// Grid card used by category pages, search results and profile pages.
class PostCard extends StatelessWidget {
  final Post post;
  final VoidCallback? onTap;

  const PostCard({super.key, required this.post, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: cardDecoration(radius: 16),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              children: [
                _buildCover(),
                Positioned(
                  top: 8,
                  left: 8,
                  child: Row(
                    children: [
                      if (post.isNsfw)
                        ImageTag('成人', color: AppColors.danger.withValues(alpha: 0.85)),
                      if (post.isNsfw && post.isAiGenerated) const SizedBox(width: 4),
                      if (post.isAiGenerated) const ImageTag('AI'),
                    ],
                  ),
                ),
                if (post.imageUrls.length > 1)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: ImageTag('${post.imageUrls.length} 張'),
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
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      UserAvatar(photoUrl: post.userPhotoUrl, name: post.userName, radius: 10),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          post.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _meta,
                        ),
                      ),
                      Text('讚 ${post.likesCount}', style: _meta),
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

  static const _meta = TextStyle(fontSize: 12, color: AppColors.faint);

  Widget _buildCover() {
    final ratio = post.aspectRatio;
    if (post.imageUrl.isEmpty) {
      return AspectRatio(
        aspectRatio: (ratio ?? 1).clamp(0.6, 1.6).toDouble(),
        child: Container(color: AppColors.fill),
      );
    }
    final image = CachedNetworkImage(
      imageUrl: post.imageUrl,
      fit: BoxFit.cover,
      width: double.infinity,
      placeholder: (context, url) => Container(
        color: AppColors.fill,
        height: ratio == null ? 160 : null,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(strokeWidth: 2),
      ),
      errorWidget: (context, url, error) => Container(
        color: AppColors.fill,
        height: ratio == null ? 160 : null,
        alignment: Alignment.center,
        child: const Text('圖片載入失敗', style: TextStyle(color: AppColors.faint)),
      ),
    );
    if (ratio == null) return image;
    return AspectRatio(aspectRatio: ratio.clamp(0.6, 1.6).toDouble(), child: image);
  }
}
