import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../models/post.dart';
import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import 'app_badge.dart';
import 'author_header.dart';
import 'feed_like_button.dart';

/// Single-column home feed card: author row, the artwork, then the details.
class FeedPostCard extends StatelessWidget {
  final Post post;
  final VoidCallback onTap;

  const FeedPostCard({super.key, required this.post, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 7, 14, 7),
      decoration: cardDecoration(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AuthorHeader(
            post: post,
            padding: const EdgeInsets.fromLTRB(12, 14, 12, 12),
          ),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: FeedArtwork(
                      post: post,
                      aspectRatio: (post.aspectRatio ?? 1.0).clamp(0.75, 1.4).toDouble(),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 12),
                  child: _buildDetails(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetails() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          post.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, height: 1.3),
        ),
        if (post.description.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            post.description,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 14, height: 1.45, color: AppColors.sub),
          ),
        ],
        if (post.tags.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            post.tags.map((t) => '#$t').join(' '),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
        const SizedBox(height: 10),
        Row(
          children: [
            FeedLikeButton(post: post),
            const SizedBox(width: 20),
            Text('留言 ${post.commentsCount}', style: _footerStyle),
            const Spacer(),
            Text(timeAgo(post.createdAt), style: _footerStyle),
          ],
        ),
      ],
    );
  }

  static const _footerStyle = TextStyle(fontSize: 12.5, color: AppColors.faint);
}

/// Cover image with the labels laid over it. Shared by both home layouts.
class FeedArtwork extends StatelessWidget {
  final Post post;
  final double aspectRatio;

  const FeedArtwork({super.key, required this.post, required this.aspectRatio});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        AspectRatio(
          aspectRatio: aspectRatio,
          child: CachedNetworkImage(
            imageUrl: post.imageUrl,
            fit: BoxFit.cover,
            width: double.infinity,
            placeholder: (context, url) => Container(
              color: AppColors.fill,
              alignment: Alignment.center,
              child: const CircularProgressIndicator(strokeWidth: 2),
            ),
            errorWidget: (context, url, error) => Container(
              color: AppColors.fill,
              alignment: Alignment.center,
              child: const Text('圖片載入失敗', style: TextStyle(color: AppColors.faint)),
            ),
          ),
        ),
        Positioned(
          top: 8,
          left: 8,
          child: Row(
            children: [
              if (post.isNsfw)
                ImageTag('成人', color: AppColors.danger.withValues(alpha: 0.85)),
              if (post.isNsfw && post.isAiGenerated) const SizedBox(width: 6),
              if (post.isAiGenerated) const ImageTag('AI'),
            ],
          ),
        ),
        if (post.imageUrls.length > 1)
          Positioned(top: 8, right: 8, child: ImageTag('${post.imageUrls.length} 張')),
        if (post.category.isNotEmpty)
          Positioned(left: 8, bottom: 8, child: ImageTag(post.category)),
      ],
    );
  }
}
