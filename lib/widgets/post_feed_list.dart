import 'package:material_ui/material_ui.dart';

import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';


import '../models/post.dart';
import '../screens/post_detail_screen.dart';
import '../services/content_filter_service.dart';
import '../theme/app_theme.dart';
import 'feed_post_card.dart';
import 'feed_post_tile.dart';

/// Single-column feed of [FeedPostCard]s with pull-to-refresh and the content filter applied.
class PostFeedList extends StatelessWidget {
  final List<Post> posts;
  final Future<void> Function() onRefresh;
  final String emptyText;
  final ScrollController? controller;

  const PostFeedList({
    super.key,
    required this.posts,
    required this.onRefresh,
    this.emptyText = '目前還沒有作品',
    this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ContentFilterService.instance,
      builder: (context, _) {
        final filter = ContentFilterService.instance;
        final visible = posts.where(filter.allows).toList();
        final hidden = posts.length - visible.length;

        final Widget list;
        if (visible.isEmpty) {
          list = ListView(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 160),
              Center(
                child: Text(
                  hidden > 0 ? '$hidden 件作品因內容篩選被隱藏' : emptyText,
                  style: TextStyle(color: context.appColors.muted),
                ),
              ),
            ],
          );
        } else if (filter.homeTwoColumn) {
          list = LayoutBuilder(
            builder: (context, constraints) {
              const horizontalPadding = 6.0;
              const crossAxisSpacing = 8.0;
              const tileDetailsHeight = 132.0;
              final tileWidth =
                  (constraints.maxWidth -
                      horizontalPadding * 2 -
                      crossAxisSpacing) /
                  2;
              return GridView.builder(
                controller: controller,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  horizontalPadding,
                  horizontalPadding,
                  MediaQuery.paddingOf(context).bottom + 16,
                ),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 8,
                  crossAxisSpacing: crossAxisSpacing,
                  mainAxisExtent: tileWidth + tileDetailsHeight,
                ),
                itemCount: visible.length,
                itemBuilder: (context, index) {
                  final post = visible[index];
                  return FeedPostTile(
                    key: ValueKey(post.id),
                    post: post,
                    onTap: () => _open(context, post),
                  );
                },
              );
            },
          );
        } else {
          list = ListView.builder(
            controller: controller,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(top: 6, bottom: 24),
            itemCount: visible.length,
            itemBuilder: (context, index) {
              final post = visible[index];
              return FeedPostCard(
                post: post,
                onTap: () => _open(context, post),
              );
            },
          );
        }

        return RefreshIndicator(
          color: context.appColors.vermilion,
          onRefresh: onRefresh,
          child: list,
        );
      },
    );
  }

  Future<void> _open(BuildContext context, Post post) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => PostDetailScreen(post: post)),
    );
    if (context.mounted) await onRefresh();
  }
}
