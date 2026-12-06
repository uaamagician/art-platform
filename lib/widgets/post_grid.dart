import 'package:material_ui/material_ui.dart';

import '../models/post.dart';
import '../screens/post_detail_screen.dart';
import '../services/content_filter_service.dart';
import '../theme/app_theme.dart';
import 'post_card.dart';

/// Two-column staggered grid that sizes itself to its content (for use inside another scroll view).
class PostMasonry extends StatelessWidget {
  final List<Post> posts;
  final VoidCallback? onChanged;
  final bool showIconStats;

  const PostMasonry({
    super.key,
    required this.posts,
    this.onChanged,
    this.showIconStats = false,
  });

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.68,
      ),
      itemCount: posts.length,
      itemBuilder: (context, index) {
        final post = posts[index];
        return PostCard(
          post: post,
          showIconStats: showIconStats,
          onTap: () async {
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => PostDetailScreen(post: post),
              ),
            );
            onChanged?.call();
          },
        );
      },
    );
  }
}

/// Staggered grid of posts with pull-to-refresh and the global adult/AI content filter applied.
class PostGrid extends StatelessWidget {
  final List<Post> posts;
  final Future<void> Function() onRefresh;
  final String emptyText;
  final ScrollController? controller;
  final bool stylePostCards;

  const PostGrid({
    super.key,
    required this.posts,
    required this.onRefresh,
    this.emptyText = '目前還沒有作品',
    this.controller,
    this.stylePostCards = false,
  });

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ContentFilterService.instance,
      builder: (context, _) {
        final filter = ContentFilterService.instance;
        final visible = posts.where(filter.allows).toList();
        final hidden = posts.length - visible.length;

        return RefreshIndicator(
          onRefresh: onRefresh,
          child: visible.isEmpty
              ? ListView(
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
                )
              : GridView.builder(
                  controller: controller,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.fromLTRB(8, 8, 8, 8 + MediaQuery.paddingOf(context).bottom),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 8,
                    crossAxisSpacing: 8,
                    childAspectRatio: 0.68,
                  ),
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final post = visible[index];
                    return PostCard(
                      post: post,
                      styleLayout: stylePostCards,
                      onTap: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => PostDetailScreen(post: post),
                          ),
                        );
                        if (context.mounted) await onRefresh();
                      },
                    );
                  },
                ),
        );
      },
    );
  }
}
