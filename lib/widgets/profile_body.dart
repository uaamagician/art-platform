import 'package:flutter/material.dart';

import '../screens/follow_list_screen.dart';
import '../services/auth_service.dart';
import '../theme/app_theme.dart';
import 'coming_soon.dart';
import 'follow_button.dart';
import 'prompt_dialogs.dart';
import 'segment_tabs.dart';
import 'user_avatar.dart';

/// 個人檔案內容（框架）。自己的分頁和別人的頁面共用。
///
/// TODO(個人中心)：
/// - 讀取個人資料（ProfileService.fetchProfile）和儲存自我介紹（ProfileService.updateBio）
/// - 作品數、粉絲數、追蹤中人數
/// - 等級與經驗條（經驗值不顯示數字）。profiles 文件已經有在累計
///   postCount、commentCount、likedCount
/// - 成就解鎖條件
/// - 作品／收藏／委託三個分頁（PostService.fetchByUser、fetchBookmarked，搭配 PostMasonry）
/// - 註冊時間、自訂大頭貼、切換帳號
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
  State<ProfileBody> createState() => _ProfileBodyState();
}

class _ProfileBodyState extends State<ProfileBody> {
  /// 成就格子：目前只放名稱和說明，全部顯示為未解鎖。
  static const _achievements = [
    ('初次發布', '發布第一件作品'),
    ('多產創作者', '發布 10 件作品'),
    ('人氣新星', '獲得 10 位粉絲'),
    ('熱心讀者', '按讚 20 件作品'),
    ('話題製造機', '留言 20 次'),
    ('社群之友', '追蹤 10 位創作者'),
  ];

  int _tab = 0;

  bool get _isMe => AuthService().currentUser?.uid == widget.uid;

  String get _name {
    if (widget.fallbackName.isNotEmpty) return widget.fallbackName;
    if (_isMe) return AuthService().currentUser?.displayName ?? '創作者';
    return '創作者';
  }

  String get _photo {
    if (widget.fallbackPhoto.isNotEmpty) return widget.fallbackPhoto;
    if (_isMe) return AuthService().currentUser?.photoURL ?? '';
    return '';
  }

  Future<void> _editBio() async {
    final result = await showTextPrompt(
      context,
      title: '自我介紹',
      hint: '一句話讓大家認識你',
      maxLength: 40,
    );
    if (result != null && mounted) showComingSoon(context);
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _isMe ? const ['作品', '收藏', '委託'] : const ['作品'];

    return ListView(
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom + 24),
      children: [
        _header(),
        const SizedBox(height: 16),
        _stats(),
        const SizedBox(height: 16),
        _achievementGrid(),
        const SizedBox(height: 20),
        if (tabs.length > 1)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: SegmentTabs(
              labels: tabs,
              selected: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
          )
        else
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('作品', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 36),
          child: Center(
            child: Text('「${tabs[_tab]}」列表開發中',
                style: const TextStyle(color: AppColors.faint)),
          ),
        ),
      ],
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Column(
        children: [
          UserAvatar(photoUrl: _photo, name: _name, radius: 44, ring: true),
          const SizedBox(height: 14),
          Text(_name, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          _levelPlaceholder(),
          const SizedBox(height: 14),
          if (_isMe)
            _myBio()
          else if (widget.fallbackBio.isNotEmpty)
            Text(widget.fallbackBio,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.sub, height: 1.45)),
          if (!_isMe) ...[
            const SizedBox(height: 14),
            FollowButton(targetUid: widget.uid),
          ],
          if (_isMe && AuthService().currentUser?.email != null) ...[
            const SizedBox(height: 10),
            Text(AuthService().currentUser!.email!,
                style: const TextStyle(color: AppColors.faint, fontSize: 12)),
          ],
        ],
      ),
    );
  }

  Widget _levelPlaceholder() {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: AppColors.cyanBg,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.primary),
          ),
          child: const Text('Lv.－',
              style: TextStyle(
                  color: AppColors.primary, fontSize: 12, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 10),
        const SizedBox(
          width: 110,
          child: LinearProgressIndicator(value: 0, minHeight: 6),
        ),
      ],
    );
  }

  Widget _myBio() {
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 6, 6, 6),
      decoration: cardDecoration(),
      child: Row(
        children: [
          const Expanded(
            child: Text('一句話讓大家認識你', style: TextStyle(color: AppColors.faint)),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.sub),
            onPressed: _editBio,
            child: const Text('編輯'),
          ),
        ],
      ),
    );
  }

  Widget _stats() {
    Widget cell(String label, VoidCallback? onTap) => Expanded(
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                children: [
                  const Text('－', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.faint)),
                ],
              ),
            ),
          ),
        );

    void openList(bool followers) => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => FollowListScreen(uid: widget.uid, followers: followers),
          ),
        );

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: cardDecoration(),
      child: Row(
        children: [
          cell('作品', null),
          cell('粉絲', () => openList(true)),
          cell('追蹤中', () => openList(false)),
        ],
      ),
    );
  }

  Widget _achievementGrid() {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(16),
      decoration: cardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('成就', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 10) / 2;
              return Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final (title, description) in _achievements)
                    Container(
                      width: width,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: AppColors.panel,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: const TextStyle(
                                  fontSize: 13.5, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(description,
                              style:
                                  const TextStyle(fontSize: 11.5, color: AppColors.faint)),
                        ],
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
