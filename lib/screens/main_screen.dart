import 'package:material_ui/material_ui.dart';

import '../widgets/app_bottom_nav.dart';
import '../widgets/auth_guard.dart';
import '../widgets/profile_body.dart';
import 'explore_screen.dart';
import 'group_screen.dart';
import 'home_feed_screen.dart';
import 'profile_screen.dart';
import 'upload_screen.dart';

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  // Pages in swipe order (same left-to-right order as the bottom nav, Publish is an action).
  // Home sits in the middle as two adjacent pages (following / recommended)
  // so swiping left/right on the feed switches between them.
  static const _explorePage = 0;
  static const _groupPage = 1;
  static const _followingPage = 2;
  static const _recommendedPage = 3;
  static const _profilePage = 4;

  static const _publishNavIndex = 3;

  final _pageController = PageController(initialPage: _recommendedPage);
  final _followingKey = GlobalKey<HomeFeedScreenState>();
  final _recommendedKey = GlobalKey<HomeFeedScreenState>();
  final _profileBodyKey = GlobalKey<ProfileBodyState>();

  int _page = _recommendedPage;
  int _lastHomePage = _recommendedPage;

  late final List<Widget> _pages = [
    const _KeepAlive(child: ExploreScreen()),
    const _KeepAlive(child: GroupScreen()),
    _KeepAlive(
      child: HomeFeedScreen(
        key: _followingKey,
        mode: FeedMode.following,
        onSwitchMode: _switchFeed,
      ),
    ),
    _KeepAlive(
      child: HomeFeedScreen(
        key: _recommendedKey,
        mode: FeedMode.recommended,
        onSwitchMode: _switchFeed,
      ),
    ),
    _KeepAlive(child: ProfileScreen(profileBodyKey: _profileBodyKey)),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool get _onHome => _page == _followingPage || _page == _recommendedPage;

  int get _navIndex => switch (_page) {
    _explorePage => 0,
    _groupPage => 1,
    _followingPage || _recommendedPage => 2,
    _ => 4,
  };

  void _switchFeed(FeedMode mode) {
    _goToPage(mode == FeedMode.following ? _followingPage : _recommendedPage);
  }

  void _goToPage(int page) {
    if (!_pageController.hasClients || page == _page) return;
    if ((page - _page).abs() == 1) {
      _pageController.animateToPage(
        page,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } else {
      _pageController.jumpToPage(page);
    }
  }

  void _onNavTap(int navIndex) {
    switch (navIndex) {
      case 0:
        _goToPage(_explorePage);
      case 1:
        _goToPage(_groupPage);
      case 2:
        if (_onHome) {
          (_page == _followingPage ? _followingKey : _recommendedKey)
              .currentState
              ?.scrollToTop();
        } else {
          _goToPage(_lastHomePage);
        }
      case _publishNavIndex:
        _openPublish();
      case 4:
        _goToPage(_profilePage);
    }
  }

  Future<void> _openPublish() async {
    if (!await ensureSignedIn(context)) return;
    if (!mounted) return;
    final published = await Navigator.of(
      context,
    ).push<bool>(MaterialPageRoute(builder: (context) => const UploadScreen()));
    if (published != true || !mounted) return;

    _followingKey.currentState?.refresh(silent: true);
    _recommendedKey.currentState?.refresh(silent: true);
    _goToPage(_recommendedPage);
    _recommendedKey.currentState?.scrollToTop();
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('發布成功')));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: PageView(
        controller: _pageController,
        onPageChanged: (page) {
          setState(() {
            _page = page;
            if (page == _followingPage || page == _recommendedPage) {
              _lastHomePage = page;
            }
          });
          if (page == _profilePage) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _page == _profilePage) {
                _profileBodyKey.currentState?.refresh();
              }
            });
          }
        },
        children: _pages,
      ),
      bottomNavigationBar: AppBottomNav(selected: _navIndex, onTap: _onNavTap),
    );
  }
}

class _KeepAlive extends StatefulWidget {
  final Widget child;

  const _KeepAlive({required this.child});

  @override
  State<_KeepAlive> createState() => _KeepAliveState();
}

class _KeepAliveState extends State<_KeepAlive>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
