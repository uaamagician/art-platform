import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../models/commission_comment.dart';
import '../models/commission_application.dart';
import '../models/commission.dart';
import '../services/auth_service.dart';
import '../services/commission_service.dart';
import '../theme/app_theme.dart';
import '../utils/disclaimer.dart';
import '../utils/time_utils.dart';
import '../widgets/auth_guard.dart';
import '../widgets/follow_button.dart';
import '../widgets/report_sheet.dart';
import '../widgets/user_avatar.dart';
import 'commission_edit_screen.dart';
import 'image_viewer_screen.dart';
import 'search_results_screen.dart';
import 'user_profile_screen.dart';
import '../widgets/mascot.dart';

class CommissionDetailScreen extends StatefulWidget {
  final String commissionId;

  const CommissionDetailScreen({super.key, required this.commissionId});

  @override
  State<CommissionDetailScreen> createState() => _CommissionDetailScreenState();
}

class _CommissionDetailScreenState extends State<CommissionDetailScreen> {
  final _service = CommissionService();
  final _commentController = TextEditingController();
  final _commentFocusNode = FocusNode();
  Timer? _expiryTimer;
  DateTime? _scheduledDeadline;
  CommissionComment? _replyTo;
  bool _sendingComment = false;

  @override
  void dispose() {
    _expiryTimer?.cancel();
    _commentController.dispose();
    _commentFocusNode.dispose();
    super.dispose();
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _delete(Commission c) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除這則委託？'),
        content: const Text('刪除後無法復原。'),
        actions: [
          TextButton(
            style: cancelButtonStyle(context),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.deleteColor,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.delete(c);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('刪除失敗，請稍後再試')));
      }
    }
  }

  Future<void> _toggleOpen(Commission c) async {
    if (!c.isOpen && c.expired) {
      _message('請先編輯並更新期限，再重新開放委託');
      return;
    }
    try {
      await _service.setOpen(c.id, !c.isOpen);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('操作失敗，請稍後再試')));
      }
    }
  }

  Future<void> _edit(Commission commission) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (context) => CommissionEditScreen(commission: commission),
      ),
    );
    if (saved == true && mounted) _message('委託已更新');
  }

  Future<void> _apply(Commission commission) async {
    if (!await ensureSignedIn(context)) return;
    if (!mounted) return;
    final user = AuthService().currentUser;
    if (user == null) return;
    final controller = TextEditingController();
    final message = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          commission.type == CommissionType.request ? '我要應徵' : '我要詢問',
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 3,
          maxLines: 5,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: '簡單介紹自己或說明想詢問的內容',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            style: cancelButtonStyle(context),
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () {
              final text = controller.text.trim();
              if (text.isNotEmpty) Navigator.pop(context, text);
            },
            child: const Text('送出'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (message == null || !mounted) return;
    try {
      await _service.apply(
        commission: commission,
        userId: user.uid,
        userName: user.displayName ?? '',
        userPhotoUrl: user.photoURL ?? '',
        message: message,
      );
      if (mounted) _message('已送出，等待發布者回覆');
    } catch (_) {
      if (mounted) _message('送出失敗，委託可能已截止，請重新整理後再試');
    }
  }

  Future<void> _respondToApplication(
    Commission commission,
    CommissionApplication application,
    bool accept,
  ) async {
    try {
      await _service.respondToApplication(
        commissionId: commission.id,
        applicantId: application.userId,
        accept: accept,
      );
      if (mounted) {
        _message(accept ? '已接受應徵，委託狀態更新為洽談中' : '已婉拒應徵');
      }
    } catch (_) {
      if (mounted) _message('處理失敗，委託狀態可能已變更');
    }
  }

  Future<void> _withdrawApplication(
    Commission commission,
    String userId,
  ) async {
    try {
      await _service.withdrawApplication(commission.id, userId);
      if (mounted) _message('已撤回應徵');
    } catch (_) {
      if (mounted) _message('撤回失敗，請稍後再試');
    }
  }

  Future<void> _sendComment(Commission commission) async {
    final text = _commentController.text.trim();
    if (text.isEmpty || _sendingComment) return;
    if (!await ensureSignedIn(context)) {
      if (mounted) setState(() {});
      return;
    }
    if (!mounted) return;
    final user = AuthService().currentUser;
    if (user == null) return;

    setState(() => _sendingComment = true);
    try {
      await _service.addComment(
        commissionId: commission.id,
        userId: user.uid,
        userName: user.displayName ?? '',
        userPhotoUrl: user.photoURL ?? '',
        text: text,
        parentId: _replyTo?.id,
      );
      _commentController.clear();
      if (mounted) {
        setState(() => _replyTo = null);
        FocusScope.of(context).unfocus();
      }
    } catch (_) {
      if (mounted) _message('留言失敗，請稍後再試');
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  Future<void> _confirmDeleteComment(
    Commission commission,
    CommissionComment comment,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除留言？'),
        content: const Text('留言會標示為已刪除，現有回覆會保留。'),
        actions: [
          TextButton(
            style: cancelButtonStyle(context),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: AppPalette.deleteColor,
            ),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('刪除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.deleteComment(commission.id, comment.id);
    } catch (_) {
      if (mounted) _message('刪除留言失敗，請稍後再試');
    }
  }

  Future<void> _markCompleted(Commission commission) async {
    try {
      await _service.setStatus(commission.id, CommissionStatus.completed);
      if (mounted) _message('委託已標記完成');
    } catch (_) {
      if (mounted) _message('更新狀態失敗，請稍後再試');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('委託詳情')),
      body: StreamBuilder<Commission?>(
        stream: _service.stream(widget.commissionId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: MascotNotice.sad('讀取失敗，請確認網路連線'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const MascotLoading();
          }
          final c = snapshot.data;
          if (c == null) return const Center(child: Text('這則委託已被刪除'));
          return _buildBody(c);
        },
      ),
    );
  }

  Widget _buildBody(Commission c) {
    _scheduleExpiry(c);
    final isMe = AuthService().currentUser?.uid == c.userId;
    final isRequest = c.type == CommissionType.request;
    final typeColor = isRequest
        ? context.appColors.vermilion
        : context.appColors.green;

    return Stack(
      children: [
        ListView(
          padding: EdgeInsets.fromLTRB(20, 8, 20, isMe ? 132 : 40),
          children: [
            Row(
              children: [
                _badge(c.type.label, typeColor),
                if (c.isOpen && c.expired) ...[
                  const SizedBox(width: 6),
                  _badge('已過期', context.appColors.muted),
                ] else if (!c.isOpen) ...[
                  const SizedBox(width: 6),
                  _badge(c.status.label, context.appColors.muted),
                ],
                if (c.isNsfw) ...[
                  const SizedBox(width: 6),
                  _badge('成人', context.appColors.danger),
                ],
              ],
            ),
            const SizedBox(height: 14),
            Text(
              c.title,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w800,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(24),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => UserProfileScreen(
                        uid: c.userId,
                        fallbackName: c.userName,
                        fallbackPhoto: c.userPhotoUrl,
                      ),
                    ),
                  ),
                  child: UserAvatar(
                    photoUrl: c.userPhotoUrl,
                    name: c.userName,
                    radius: 20,
                    ring: true,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.userName.isNotEmpty ? c.userName : '創作者',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        timeAgo(c.createdAt),
                        style: TextStyle(
                          fontSize: 12,
                          color: context.appColors.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                FollowButton(targetUid: c.userId),
              ],
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: context.appColors.card,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.appColors.line),
              ),
              child: Column(
                children: [
                  _row('預算', c.budgetLabel),
                  if (c.deadline != null)
                    _row(
                      isRequest ? '期限' : '可接單至',
                      '${formatDate(c.deadline!)}（${deadlineLabel(c.deadline!)}）',
                    ),
                  if (c.category.isNotEmpty) _row('分類', c.category),
                ],
              ),
            ),
            if (c.description.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                c.description,
                style: const TextStyle(fontSize: 15, height: 1.65),
              ),
            ],
            if (c.tags.isNotEmpty) ...[
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  for (final tag in c.tags)
                    ActionChip(
                      label: Text('#$tag'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                      builder: (context) => SearchResultsScreen(query: '#$tag'),
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (c.imageUrls.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                isRequest ? '參考圖' : '作品範例',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: 130,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: c.imageUrls.length,
              separatorBuilder: (context, index) => const SizedBox(width: 10),
                  itemBuilder: (context, i) => GestureDetector(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => ImageViewerScreen(
                          imageUrls: c.imageUrls,
                          initialIndex: i,
                        ),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: CachedNetworkImage(
                        imageUrl: c.imageUrls[i],
                        width: 130,
                        height: 130,
                        fit: BoxFit.cover,
                    errorWidget: (context, url, error) =>
                        Container(width: 130, color: context.appColors.tint),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 22),
            if (isMe) _applicationManagement(c) else _applicationAction(c),
            const SizedBox(height: 16),
            if (c.isOpen && c.expired)
              _contactUnavailable('委託期限已過，聯絡方式已隱藏。發布者可編輯並更新期限。')
            else if (c.isOpen || c.inProgress)
              _contactCard(c.contact)
            else
              _contactUnavailable('此委託目前未開放聯絡。'),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.appColors.tint,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '免責聲明',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    commissionDisclaimer,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.6,
                      color: context.appColors.sub,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _buildComments(c),
            if (!isMe) ...[
              const SizedBox(height: 18),
              Center(
                child: TextButton(
                  onPressed: () => reportWithFeedback(
                    context,
                    reasons: CommissionService.reportReasons,
                    submit: (reason) {
                      final uid = AuthService().currentUser!.uid;
                      return _service.report(c, uid, reason);
                    },
                  ),
                  child: Text(
                    '檢舉這則委託',
                    style: TextStyle(color: context.appColors.muted),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (isMe)
          Positioned(
            left: 16,
            right: 16,
            bottom: 8,
            child: SafeArea(top: false, child: _buildActionIsland(c)),
          ),
      ],
    );
  }

  Widget _buildActionIsland(Commission commission) {
    final hasStatusAction =
        commission.status == CommissionStatus.open ||
        commission.status == CommissionStatus.closed ||
        commission.inProgress;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: context.appColors.card,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: context.appColors.line),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _edit(commission),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('編輯', maxLines: 1),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
          ),
          if (hasStatusAction) ...[
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.tonal(
                onPressed: commission.inProgress
                    ? () => _markCompleted(commission)
                    : !commission.isOpen && commission.expired
                    ? null
                    : () => _toggleOpen(commission),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                child: Text(
                  commission.inProgress
                      ? '完成'
                      : commission.isOpen
                      ? '結案'
                      : '重開',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => _delete(commission),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('刪除', maxLines: 1),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppPalette.deleteColor,
                side: const BorderSide(color: AppPalette.deleteColor),
                minimumSize: const Size(0, 44),
                padding: const EdgeInsets.symmetric(horizontal: 6),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildComments(Commission commission) {
    final userId = AuthService().currentUser?.uid;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        StreamBuilder<List<CommissionComment>>(
          stream: _service.commentsStream(commission.id),
          builder: (context, snapshot) {
            final comments = snapshot.data ?? const <CommissionComment>[];
            final roots = comments.where((comment) => comment.parentId == null);
            final repliesByParent = <String, List<CommissionComment>>{};
            for (final comment in comments) {
              final parentId = comment.parentId;
              if (parentId == null) continue;
              repliesByParent.putIfAbsent(parentId, () => []).add(comment);
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '留言${comments.isEmpty ? '' : ' ${comments.length}'}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (snapshot.hasError)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('留言讀取失敗，請稍後再試'),
                  )
                else if (snapshot.connectionState == ConnectionState.waiting)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: LinearProgressIndicator(),
                  )
                else if (comments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    child: Text(
                      '還沒有留言，來開始討論吧',
                      style: TextStyle(color: context.appColors.muted),
                    ),
                  )
                else
                  for (final comment in roots) ...[
                    _commentTile(
                      commission,
                      comment,
                      userId: userId,
                      isReply: false,
                    ),
                    for (final reply
                        in repliesByParent[comment.id] ??
                            const <CommissionComment>[])
                      Padding(
                        padding: const EdgeInsets.only(left: 30),
                        child: Container(
                          margin: const EdgeInsets.only(left: 8),
                          padding: const EdgeInsets.only(left: 12),
                          decoration: BoxDecoration(
                            border: Border(
                              left: BorderSide(color: context.appColors.line),
                            ),
                          ),
                          child: _commentTile(
                            commission,
                            reply,
                            userId: userId,
                            isReply: true,
                          ),
                        ),
                      ),
                  ],
              ],
            );
          },
        ),
        if (_replyTo != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '回覆 ${_replyTo!.userName.isEmpty ? '創作者' : _replyTo!.userName}',
                    style: TextStyle(color: context.appColors.muted),
                  ),
                ),
                IconButton(
                  tooltip: '取消回覆',
                  onPressed: () => setState(() => _replyTo = null),
                  icon: const Icon(Icons.close, size: 18),
                ),
              ],
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                controller: _commentController,
                focusNode: _commentFocusNode,
                readOnly: userId == null,
                minLines: 1,
                maxLines: 4,
                maxLength: 500,
                decoration: InputDecoration(
                  hintText: userId == null ? '登入後即可留言' : '寫下你的留言…',
                  isDense: true,
                  counterText: '',
                  border: const OutlineInputBorder(),
                ),
                onTap: userId == null
                    ? () async {
                        final signedIn = await ensureSignedIn(context);
                        if (signedIn && mounted) {
                          setState(() {});
                          _commentFocusNode.requestFocus();
                        }
                      }
                    : null,
              ),
            ),
            const SizedBox(width: 8),
            _sendingComment
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  )
                : IconButton.filled(
                    tooltip: '送出留言',
                    onPressed: () => _sendComment(commission),
                    icon: const Icon(Icons.send_outlined),
                  ),
          ],
        ),
      ],
    );
  }

  Widget _commentTile(
    Commission commission,
    CommissionComment comment, {
    required String? userId,
    required bool isReply,
  }) {
    final canDelete =
        userId != null &&
        !comment.deleted &&
        (userId == comment.userId || userId == commission.userId);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(
            photoUrl: comment.userPhotoUrl,
            name: comment.userName,
            radius: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        comment.userName.isEmpty ? '創作者' : comment.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (comment.userId == commission.userId) ...[
                      const SizedBox(width: 6),
                      Text(
                        '發布者',
                        style: TextStyle(
                          fontSize: 11,
                          color: context.appColors.muted,
                        ),
                      ),
                    ],
                    const SizedBox(width: 8),
                    Text(
                      timeAgo(comment.createdAt),
                      style: TextStyle(
                        fontSize: 11,
                        color: context.appColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  comment.deleted ? '此留言已刪除' : comment.text,
                  style: comment.deleted
                      ? TextStyle(color: context.appColors.muted)
                      : null,
                ),
                if (!comment.deleted) ...[
                  const SizedBox(height: 2),
                  Wrap(
                    spacing: 4,
                    children: [
                      if (!isReply)
                        TextButton(
                          onPressed: () {
                            setState(() => _replyTo = comment);
                            _commentFocusNode.requestFocus();
                          },
                          child: const Text('回覆'),
                        ),
                      if (canDelete)
                        TextButton(
                          onPressed: () =>
                              _confirmDeleteComment(commission, comment),
                          child: const Text(
                            '刪除',
                            style: TextStyle(color: AppPalette.deleteColor),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _scheduleExpiry(Commission commission) {
    final deadline = commission.deadline?.toDate();
    if (deadline == _scheduledDeadline) return;
    _expiryTimer?.cancel();
    _scheduledDeadline = deadline;
    if (deadline == null || !deadline.isAfter(DateTime.now())) return;
    _expiryTimer = Timer(
      deadline.difference(DateTime.now()) + const Duration(milliseconds: 1),
      () {
        if (mounted) setState(() {});
      },
    );
  }

  Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 72,
          child: Text(label, style: TextStyle(color: context.appColors.muted)),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );

  Widget _applicationAction(Commission commission) {
    final user = AuthService().currentUser;
    if (user == null) {
      if (!commission.available) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            commission.type == CommissionType.request ? '我要應徵' : '我要詢問',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: () => _apply(commission),
            icon: const Icon(Icons.send_outlined),
            label: Text(
              commission.type == CommissionType.request ? '送出應徵' : '送出詢問',
            ),
          ),
        ],
      );
    }

    return StreamBuilder<CommissionApplication?>(
      stream: _service.applicationStream(commission.id, user.uid),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Text('讀取應徵狀態失敗，請稍後再試');
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const LinearProgressIndicator();
        }
        final application = snapshot.data;
        if (application == null) {
          if (!commission.available) return const SizedBox.shrink();
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                commission.type == CommissionType.request ? '我要應徵' : '我要詢問',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              FilledButton.icon(
                onPressed: () => _apply(commission),
                icon: const Icon(Icons.send_outlined),
                label: Text(
                  commission.type == CommissionType.request ? '送出應徵' : '送出詢問',
                ),
              ),
            ],
          );
        }
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.appColors.tint,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '你的${commission.type == CommissionType.request ? '應徵' : '詢問'}：${application.status.label}',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              if (application.message.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(application.message),
              ],
              if (application.status ==
                  CommissionApplicationStatus.pending) ...[
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => _withdrawApplication(commission, user.uid),
                  child: const Text('撤回'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _applicationManagement(Commission commission) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '應徵與詢問',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        StreamBuilder<List<CommissionApplication>>(
          stream: _service.applicationsStream(commission.id),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Text('應徵資料讀取失敗，請稍後再試');
            }
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const LinearProgressIndicator();
            }
            final applications = snapshot.data ?? const [];
            if (applications.isEmpty) {
              return Text(
                '目前還沒有${commission.type == CommissionType.request ? '應徵' : '詢問'}',
                style: TextStyle(color: context.appColors.muted),
              );
            }
            return Column(
              children: [
                for (final application in applications)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: context.appColors.card,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: context.appColors.line),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            UserAvatar(
                              photoUrl: application.userPhotoUrl,
                              name: application.userName,
                              radius: 16,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                application.userName.isEmpty
                                    ? '創作者'
                                    : application.userName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            Text(
                              application.status.label,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.appColors.muted,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(application.message),
                        if (application.status ==
                            CommissionApplicationStatus.pending) ...[
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () => _respondToApplication(
                                  commission,
                                  application,
                                  false,
                                ),
                                child: const Text('婉拒'),
                              ),
                              FilledButton(
                                onPressed: commission.available
                                    ? () => _respondToApplication(
                                        commission,
                                        application,
                                        true,
                                      )
                                    : null,
                                child: const Text('接受'),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _contactCard(String contact) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primaryContainer,
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '站外聯絡方式',
          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: SelectableText(
                contact,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: contact));
                if (!mounted) return;
                _message('已複製聯絡方式');
              },
              child: const Text('複製'),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _contactUnavailable(String message) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: context.appColors.tint,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Text(message, style: TextStyle(color: context.appColors.muted)),
  );

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color),
    ),
  );
}
