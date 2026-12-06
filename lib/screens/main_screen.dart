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
  // Home is a single page; 追蹤中 / 推薦 are switched by tapping the tabs (no swipe),
  // so swiping from 群組 lands straight on the feed.
  static const _explorePage = 0;
  static const _groupPage = 1;
  static const _homePage = 2;
  static const _profilePage = 3;

  static const _publishNavIndex = 3;

  final _pageController = PageController(initialPage: _homePage);
  final _homeKey = GlobalKey<HomeShellState>();
  final _profileBodyKey = GlobalKey<ProfileBodyState>();

  int _page = _homePage;

  late final List<Widget> _pages = [
    const _KeepAlive(child: ExploreScreen()),
    const _KeepAlive(child: GroupScreen()),
    _KeepAlive(child: HomeShell(key: _homeKey)),
    _KeepAlive(child: ProfileScreen(profileBodyKey: _profileBodyKey)),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  bool get _onHome => _page == _homePage;

  int get _navIndex => switch (_page) {
    _explorePage => 0,
    _groupPage => 1,
    _homePage => 2,
    _ => 4,
  };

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
          _homeKey.currentState?.scrollToTop();
        } else {
          _goToPage(_homePage);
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

    _homeKey.currentState?.showRecommendedAndRefresh();
    _goToPage(_homePage);
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('發布成功')));
  }

  @override
  Widget build(BuildContext context) {
    // 內容鋪滿整個畫面，導覽列疊在上面：圓鈕周圍的弧形缺口和藥丸兩端都看得到後面的內容。
    // 各頁的清單用 MediaQuery 的底部邊距（= 導覽列高度）留白，最後一項不會被蓋住。
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    final barSpace =
        AppBottomNav.barHeight + (safeBottom < 8 ? 8 : safeBottom) + 10;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: MediaQuery(
              data: MediaQuery.of(context).copyWith(
                padding: MediaQuery.paddingOf(context)
                    .copyWith(bottom: barSpace),
              ),
              child: PageView(
                controller: _pageController,
                onPageChanged: (page) {
                  setState(() {
                    _page = page;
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
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AppBottomNav(selected: _navIndex, onTap: _onNavTap),
          ),
        ],
      ),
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
