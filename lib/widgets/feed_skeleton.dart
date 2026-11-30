import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Pulsing placeholder cards shown while the feed loads.
class FeedSkeleton extends StatefulWidget {
  const FeedSkeleton({super.key});

  @override
  State<FeedSkeleton> createState() => _FeedSkeletonState();
}

class _FeedSkeletonState extends State<FeedSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: Tween<double>(begin: 0.45, end: 1).animate(_controller),
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 6),
        children: [
          for (var i = 0; i < 2; i++)
            Container(
              height: 280,
              margin: const EdgeInsets.fromLTRB(14, 7, 14, 14),
              padding: const EdgeInsets.fromLTRB(9, 78, 9, 62),
              decoration: cardDecoration(radius: 24),
              child: Container(decoration: cardDecoration(radius: 16)),
            ),
        ],
      ),
    );
  }
}
