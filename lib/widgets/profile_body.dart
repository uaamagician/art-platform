import 'package:material_ui/material_ui.dart';

import '../models/commission.dart';
import '../models/post.dart';
import '../models/user_profile.dart';
import '../screens/commission_detail_screen.dart';
import '../screens/follow_list_screen.dart';
import '../services/auth_service.dart';
import '../services/commission_service.dart';
import '../services/content_filter_service.dart';
import '../services/post_service.dart';
import '../services/profile_service.dart';
import '../theme/app_theme.dart';
import '../utils/level.dart';
import 'achievement_carousel.dart';
import 'commission_card.dart';
import 'follow_button.dart';
import 'post_grid.dart';
import 'prompt_dialogs.dart';
import 'segment_tabs.dart';
import '../screens/image_viewer_screen.dart';
import '../services/avatar_service.dart';

import 'package:image_picker/image_picker.dart' show ImageSource;

import 'user_avatar.dart';
import 'mascot.dart';
import 'mascot_dialogs.dart';
import 'motion.dart';
import 'tutorial.dart';

/// Profile header + stats + level + achievements + content tabs.
/// Used for the signed-in user's own tab and for anyone else's page.
class ProfileBody extends StatefulWidget {
  final String uid;
  final String fallbackName;
  final String fallbackPhoto;
  final String fallbackBio;

  const ProfileBody({
    super.key,
    required this.uid,
    this.fallbackName = '',
    this.fallbackPhoto = '',
    this.fallbackBio = '',
  });

  @override
  State<ProfileBody> createState() => ProfileBodyState();
}

class ProfileBodyState extends State<ProfileBody> {
  final _profiles = ProfileService();
  final _posts = PostService();
  final _commissions = CommissionService();

  UserProfile? _profile;
  UserStats _stats = const UserStats();
  bool _headerLoaded = false;
  Object? _error;

  int _tab = 0;
  List<Post>? _myPosts;

  bool get _isMe => AuthService().currentUser?.uid == widget.uid;

  List<String> get _tabLabels => _isMe ? ['作品', '收藏', '委託'] : ['作品'];

  late Stream<List<Post>> _bookmarksStream;
  late Stream<List<Commission>> _myCommissionsStream;

  @override
  void initState() {
    super.initState();
    _watchLiveLists();
    _refresh();
  }

  Future<void> refresh() {
    if (!_headerLoaded) return Future<void>.value();
    return _refresh();
  }

  @override
  void didUpdateWidget(ProfileBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _myPosts = null;
      _watchLiveLists();
      _headerLoaded = false;
      _refresh();
    }
  }

  void _watchLiveLists() {
    _bookmarksStream = _posts.bookmarkedPostsStream(widget.uid);
    _myCommissionsStream = _commissions.streamByUser(widget.uid);
  }

  void _retryLiveLists() {
    setState(_watchLiveLists);
  }

  Future<void> _refresh() async {
    try {
      final profile = await _profiles.fetchProfile(widget.uid);
      final stats = await _profiles.fetchStats(widget.uid, profile: profile);
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _stats = stats;
        _headerLoaded = true;
        _error = null;
      });
      // 自己的個人頁：等級變高了就跳升級動畫。
      if (_isMe) LevelUpWatcher.check(context, stats);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _headerLoaded = true;
        _error = e;
      });
    }
    await _loadTab(_tab, force: true);
  }

  Future<void> _loadTab(int tab, {bool force = false}) async {
    if (tab != 0 || (!force && _myPosts != null)) return;

    try {
      final posts = await _posts.fetchByUser(widget.uid);
      if (mounted) setState(() => _myPosts = posts);
    } catch (_) {
      if (!mounted) return;
      setState(() => _myPosts ??= []);
    }
  }

  String get _name {
    final fromProfile = _profile?.displayName ?? '';
    if (fromProfile.isNotEmpty) return fromProfile;
    if (widget.fallbackName.isNotEmpty) return widget.fallbackName;
    if (_isMe) return AuthService().currentUser?.displayName ?? '創作者';
    return '創作者';
  }

  String get _photo {
    final fromProfile = _profile?.photoUrl ?? '';
    if (fromProfile.isNotEmpty) return fromProfile;
    if (widget.fallbackPhoto.isNotEmpty) return widget.fallbackPhoto;
    if (_isMe) return AuthService().currentUser?.photoURL ?? '';
    return '';
  }

  String get _bio => _profile?.bio ?? widget.fallbackBio;

  Future<void> _editName() async {
    final result = await showTextPrompt(
      context,
      title: '名稱',
      initialText: _name,
      hint: '大家會看到的名字',
      maxLength: ProfileService.maxNameLength,
    );
    final user = AuthService().currentUser;
    if (result == null || result.isEmpty || result == _name) return;
    if (user == null || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _profiles.updateName(user, result);
      messenger.showSnackBar(const SnackBar(content: Text('已更新名稱')));
      await _refresh();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('儲存失敗，請稍後再試')));
    }
  }

  /// 封面橫幅：從相簿換一張，或換回預設。
  Future<void> _coverMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('從相簿選擇橫幅'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            if ((_profile?.coverUrl ?? '').isNotEmpty)
              ListTile(
                leading: const Icon(Icons.restart_alt),
                title: const Text('恢復預設橫幅'),
                onTap: () => Navigator.pop(context, 'reset'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (choice == 'reset') {
        await _profiles.updateCoverUrl(widget.uid, '');
      } else if (await AvatarService.pickAndUploadCover() == null) {
        return;
      }
      messenger.showSnackBar(const SnackBar(content: Text('已更新橫幅')));
      await _refresh();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('橫幅更新失敗，請稍後再試')));
    }
  }

  Future<void> _editBio() async {
    final result = await showTextPrompt(
      context,
      title: '自我介紹',
      initialText: _bio,
      hint: '一句話讓大家認識你',
      maxLength: ProfileService.maxBioLength,
    );
    if (result == null || result == _bio || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    try {
      await _profiles.updateBio(widget.uid, result);
      messenger.showSnackBar(const SnackBar(content: Text('已更新自我介紹')));
      await _refresh();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('儲存失敗，請稍後再試')));
    }
  }

  void _openFollowList(bool followers) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) =>
            FollowListScreen(uid: widget.uid, followers: followers),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_headerLoaded) return const MascotLoading();

    final level = computeLevel(_stats);

    return RefreshIndicator(
      color: context.appColors.vermilion,
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.only(
          bottom: 32 + MediaQuery.paddingOf(context).bottom,
        ),
        children: [
          if (_error != null)
            Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                '部分資料讀取失敗，下拉可重新整理',
                textAlign: TextAlign.center,
                style: TextStyle(color: context.appColors.muted, fontSize: 12),
              ),
            ),
          FadeInUp(child: _buildHeader(level)),
          const SizedBox(height: 8),
          FadeInUp(index: 2, child: _buildAchievements()),
          const SizedBox(height: 6),
          if (_tabLabels.length > 1)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SegmentTabs(
                labels: _tabLabels,
                selected: _tab,
                onChanged: (i) {
                  setState(() => _tab = i);
                  _loadTab(i);
                },
              ),
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                '作品',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          const SizedBox(height: 8),
          _buildTabContent(),
        ],
      ),
    );
  }

  Widget _buildHeader(LevelInfo level) {
    final colors = context.appColors;
    final bio = _bio;
    // 版面：全部置中。封面滿版，頭像壓在封面中央；
    // 往下依序是名字、等級、自我介紹、三個數字，左右都留邊。
    return Padding(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 0),
      child: Column(
        children: [
          _buildCover(),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 左邊留一樣寬的空位，名字才會在正中央。
              if (_isMe) const SizedBox(width: 40),
              Flexible(
                child: Text(
                  _name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              if (_isMe)
                IconButton(
                  tooltip: '編輯名稱',
                  visualDensity: VisualDensity.compact,
                  onPressed: _editName,
                  icon: Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: colors.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(width: 170, child: _buildLevelRow(level)),
          if (!_isMe) ...[
            const SizedBox(height: 10),
            FollowButton(targetUid: widget.uid),
          ],
          const SizedBox(height: 8),
          if (_isMe)
            _buildMyBio()
          else if (bio.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Text(
                bio,
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.sub, height: 1.55),
              ),
            ),
          const SizedBox(height: 10),
          _buildStats(),
        ],
      ),
    );
  }

  Widget _buildLevelRow(LevelInfo level) {
    final colors = context.appColors;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: colors.vermilion,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Text(
            'Lv.${level.level}',
            style: TextStyle(
              color: colors.card,
              fontSize: 12,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: level.progress,
              minHeight: 6,
              color: colors.vermilion,
              backgroundColor: colors.tint,
            ),
          ),
        ),
      ],
    );
  }

  // ---- 大頭貼 ----------------------------------------------------------------

  void _viewAvatar() {
    if (_photo.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ImageViewerScreen(imageUrls: [_photo])),
    );
  }

  /// 右下角的相機：檢視大頭貼、從相簿選、拍照。
  Future<void> _avatarMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_photo.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.visibility_outlined),
                title: const Text('檢視大頭貼'),
                onTap: () => Navigator.pop(context, 'view'),
              ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('從相簿選擇'),
              onTap: () => Navigator.pop(context, 'gallery'),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('拍照'),
              onTap: () => Navigator.pop(context, 'camera'),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'view') {
      _viewAvatar();
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      final url = await AvatarService.pickAndUpload(
        choice == 'camera' ? ImageSource.camera : ImageSource.gallery,
      );
      if (url == null || !mounted) return;
      messenger.showSnackBar(const SnackBar(content: Text('已更新大頭貼')));
      await _refresh();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('大頭貼更新失敗，請稍後再試')));
    }
  }

  /// 個人頁最上面：青綠漸層封面（變色龍在上面散步），頭像壓在封面底邊中央。
  Widget _buildCover() {
    final colors = context.appColors;
    const coverHeight = 100.0;
    const radius = 40.0;
    const avatarBox = (radius + 4) * 2; // 含外圈
    const overlap = 44.0;
    final coverUrl = _profile?.coverUrl ?? '';
    return SizedBox(
      height: coverHeight - overlap + avatarBox,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: coverHeight,
            child: Container(
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(26),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF6FD9DA), hualaTeal, Color(0xFF2A9B9C)],
                ),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (coverUrl.isNotEmpty)
                    Image.network(
                      coverUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stack) =>
                          const SizedBox.shrink(),
                    ),
                  if (coverUrl.isEmpty) ...[
                    Positioned(
                      right: -18,
                      top: -16,
                      child: Opacity(
                        opacity: 0.2,
                        child: ColorFiltered(
                          colorFilter: const ColorFilter.mode(
                            Colors.white,
                            BlendMode.srcIn,
                          ),
                          child: const HualaLogo(size: 160),
                        ),
                      ),
                    ),
                    const Positioned(
                      left: 10,
                      right: 10,
                      bottom: 0,
                      child: MascotWalker(size: 60),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (_isMe)
            Positioned(
              top: 8,
              right: 8,
              child: Pressable(
                onTap: _coverMenu,
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.black45,
                  ),
                  child: const Icon(
                    Icons.photo_camera_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          Positioned(
            top: coverHeight - overlap,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: avatarBox,
                height: avatarBox,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    GestureDetector(
                      onTap: _viewAvatar,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colors.paper,
                        ),
                        child: UserAvatar(
                          photoUrl: _photo,
                          name: _name,
                          radius: radius,
                        ),
                      ),
                    ),
                    if (_isMe)
                      Positioned(
                        right: 2,
                        bottom: 4,
                        child: Pressable(
                          onTap: _avatarMenu,
                          child: Container(
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: hualaTeal,
                              border: Border.all(
                                color: colors.paper,
                                width: 2.5,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: hualaTeal.withValues(alpha: 0.4),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.photo_camera_rounded,
                              size: 15,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMyBio() {
    // 不加外框，文字直接放在畫面上，右邊一個小小的編輯鈕。
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: Text(
            _bio.isEmpty ? '還沒有自我介紹，寫一句話讓大家認識你' : _bio,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _bio.isEmpty
                  ? context.appColors.muted
                  : context.appColors.ink,
              height: 1.5,
            ),
          ),
        ),
        IconButton(
          tooltip: '編輯自我介紹',
          visualDensity: VisualDensity.compact,
          onPressed: _editBio,
          icon: Icon(
            Icons.edit_outlined,
            size: 18,
            color: context.appColors.muted,
          ),
        ),
      ],
    );
  }

  Widget _buildStats() {
    Widget cell(String label, int value, VoidCallback? onTap) => Expanded(
      child: Pressable(
        onTap: onTap,
        scale: 0.92,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              Text(
                '$value',
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  color: context.appColors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    // 不加外框，三個數字中間只用細細的分隔線。
    Widget divider() =>
        Container(width: 1, height: 26, color: context.appColors.line);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          cell('作品', _stats.posts, null),
          divider(),
          cell('粉絲', _stats.followers, () => _openFollowList(true)),
          divider(),
          cell('追蹤中', _stats.following, () => _openFollowList(false)),
        ],
      ),
    );
  }

  Widget _buildAchievements() =>
      AchievementCarousel(achievements: achievementsFor(_stats));

  Widget _buildTabContent() {
    switch (_tab) {
      case 0:
        return _postsSection(_myPosts, '還沒有作品');
      case 1:
        return StreamBuilder<List<Post>>(
          stream: _bookmarksStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _streamFailure('收藏', _retryLiveLists);
            }
            if (!snapshot.hasData) return _loading();
            return _postsSection(snapshot.data!, '還沒有收藏的作品');
          },
        );
      default:
        return StreamBuilder<List<Commission>>(
          stream: _myCommissionsStream,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return _streamFailure('委託', _retryLiveLists);
            }
            if (!snapshot.hasData) return _loading();
            final commissions = snapshot.data!;
            if (commissions.isEmpty) return _empty('還沒有發布過委託');
            return Column(
              children: [
                for (final commission in commissions)
                  CommissionCard(
                    commission: commission,
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) =>
                            CommissionDetailScreen(commissionId: commission.id),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
    }
  }

  Widget _streamFailure(String label, VoidCallback onRetry) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextButton(onPressed: onRetry, child: Text('$label讀取失敗，點擊重試')),
        ],
      ),
    );
  }

  Widget _postsSection(List<Post>? posts, String emptyText) {
    if (posts == null) return _loading();
    return ListenableBuilder(
      listenable: ContentFilterService.instance,
      builder: (context, _) {
        final visible = posts
            .where(ContentFilterService.instance.allows)
            .toList();
        if (visible.isEmpty) {
          final hidden = posts.length - visible.length;
          return _empty(hidden > 0 ? '$hidden 件作品因內容篩選被隱藏' : emptyText);
        }
        return PostMasonry(
          posts: visible,
          onChanged: _refresh,
          showIconStats: true,
        );
      },
    );
  }

  Widget _loading() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 40),
    child: MascotLoading(size: 72),
  );

  Widget _empty(String text) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40),
    child: Center(
      child: Text(text, style: TextStyle(color: context.appColors.muted)),
    ),
  );
}
