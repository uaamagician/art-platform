import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';

import 'package:material_ui/material_ui.dart';

import '../models/group.dart';
import '../screens/image_viewer_screen.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import 'chat_stickers.dart';
import 'user_avatar.dart';
import 'mascot.dart';

/// Group chat room (no one-to-one messages by design).
class GroupChatView extends StatefulWidget {
  final Group group;

  const GroupChatView({super.key, required this.group});

  @override
  State<GroupChatView> createState() => _GroupChatViewState();
}

class _GroupChatViewState extends State<GroupChatView> {
  final _service = GroupService();
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _sending = false;
  bool _showStickers = false;

  @override
  void initState() {
    super.initState();
    // 點輸入欄叫出鍵盤時，貼圖面板就收起來。
    _focus.addListener(() {
      if (_focus.hasFocus && _showStickers) {
        setState(() => _showStickers = false);
      }
    });
  }

  /// 把鍵盤和貼圖面板都收起來，回到只看訊息。
  void _dismissInput() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (_showStickers) setState(() => _showStickers = false);
  }

  void _toggleStickers() {
    if (_showStickers) {
      _focus.requestFocus();
    } else {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _showStickers = true);
    }
  }

  Future<void> _sendSticker(ChatSticker sticker) async {
    final user = AuthService().currentUser;
    if (user == null || _sending) return;
    try {
      await _service.sendMessage(widget.group.id, user, sticker.messageText);
    } catch (_) {
      _snack('貼圖送出失敗，請稍後再試');
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    final user = AuthService().currentUser;
    if (text.isEmpty || user == null || _sending) return;

    setState(() => _sending = true);
    try {
      await _service.sendMessage(widget.group.id, user, text);
      _controller.clear();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('訊息送出失敗，請稍後再試')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// 傳圖片：原檔上傳，大家點開可以下載原圖。
  Future<void> _sendImage() async {
    final user = AuthService().currentUser;
    if (user == null || _sending) return;
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      if (bytes.length > 20 * 1024 * 1024) {
        _snack('圖片太大（超過 20MB）');
        return;
      }
      setState(() => _sending = true);
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final w = frame.image.width, h = frame.image.height;
      frame.image.dispose();
      codec.dispose();
      final ext = file.name.contains('.') ? file.name.split('.').last : 'jpg';
      await _service.sendImage(
        widget.group.id,
        user,
        bytes: bytes,
        contentType: StorageService.imageMimeType(ext),
        width: w,
        height: h,
      );
    } catch (_) {
      _snack('圖片傳送失敗，請稍後再試');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _deleteMessage(GroupMessage message) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('刪除這則訊息？'),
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
    if (ok != true) return;
    try {
      await _service.deleteMessage(widget.group.id, message.id);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('刪除失敗，請稍後再試')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = AuthService().currentUser?.uid;
    final isOwner = widget.group.canManage(me);

    return Column(
      children: [
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTap: _dismissInput,
            child: StreamBuilder<List<GroupMessage>>(
              stream: _service.messagesStream(widget.group.id),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const Center(child: MascotNotice.sad('讀取失敗，請確認網路連線'));
                }
                if (!snapshot.hasData) {
                  return const MascotLoading();
                }
                final messages = snapshot.data!;
                if (messages.isEmpty) {
                  return Center(
                    child: Text(
                      '還沒有訊息，說聲哈囉吧',
                      style: TextStyle(color: context.appColors.muted),
                    ),
                  );
                }
                return ListView.builder(
                  reverse: true,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final m = messages[index];
                    final mine = m.userId == me;
                    return GestureDetector(
                      onLongPress: (mine || isOwner)
                          ? () => _deleteMessage(m)
                          : null,
                      child: _Bubble(message: m, mine: mine),
                    );
                  },
                );
              },
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
            decoration: BoxDecoration(
              color: context.appColors.panel,
              border: Border(top: BorderSide(color: context.appColors.line)),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: '傳圖片',
                  onPressed: _sending ? null : _sendImage,
                  icon: const Icon(Icons.image_outlined),
                ),
                IconButton(
                  tooltip: '貼圖',
                  onPressed: _toggleStickers,
                  icon: Icon(
                    _showStickers
                        ? Icons.keyboard_alt_outlined
                        : Icons.emoji_emotions_outlined,
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 1000,
                    textInputAction: TextInputAction.send,
                    decoration: const InputDecoration(
                      hintText: '傳訊息給大家…',
                      isDense: true,
                      counterText: '',
                    ),
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 4),
                _sending
                    ? const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : TextButton(onPressed: _send, child: const Text('送出')),
              ],
            ),
          ),
        ),
        if (_showStickers) StickerPanel(onPick: _sendSticker),
      ],
    );
  }
}

class _Bubble extends StatelessWidget {
  final GroupMessage message;
  final bool mine;

  const _Bubble({required this.message, required this.mine});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sticker = message.hasImage ? null : ChatSticker.parse(message.text);
    final bubble = sticker != null
        ? StickerView(sticker: sticker, size: 132)
        : Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.68,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: mine ? scheme.primaryContainer : context.appColors.card,
              border: mine ? null : Border.all(color: context.appColors.line),
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(18),
                topRight: const Radius.circular(18),
                bottomLeft: Radius.circular(mine ? 18 : 4),
                bottomRight: Radius.circular(mine ? 4 : 18),
              ),
            ),
            child: message.hasImage
                ? _ImageContent(message: message)
                : Text(message.text, style: const TextStyle(height: 1.45)),
          );
    final time = Text(
      timeAgo(message.createdAt),
      style: TextStyle(fontSize: 11, color: context.appColors.muted),
    );

    if (mine) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [bubble, const SizedBox(height: 2), time],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          UserAvatar(
            photoUrl: message.userPhotoUrl,
            name: message.userName,
            radius: 16,
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                message.userName.isNotEmpty ? message.userName : '成員',
                style: TextStyle(fontSize: 12, color: context.appColors.muted),
              ),
              const SizedBox(height: 2),
              bubble,
              const SizedBox(height: 2),
              time,
            ],
          ),
        ],
      ),
    );
  }
}

/// 圖片訊息：縮圖，點開看大圖、下載原圖。白板發布的畫布會標示「畫布」。
class _ImageContent extends StatelessWidget {
  final GroupMessage message;

  const _ImageContent({required this.message});

  @override
  Widget build(BuildContext context) {
    final ratio = message.imageWidth > 0 && message.imageHeight > 0
        ? message.imageWidth / message.imageHeight
        : 1.0;
    void open() => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ImageViewerScreen(
          imageUrls: [message.imageUrl],
          allowDownload: true,
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (message.kind == 'board')
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.brush_outlined,
                  size: 16,
                  color: context.appColors.primary,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    '畫布「${message.text}」',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        GestureDetector(
          onTap: open,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 260, maxHeight: 320),
              child: AspectRatio(
                aspectRatio: ratio,
                child: CachedNetworkImage(
                  imageUrl: message.imageUrl,
                  fit: BoxFit.cover,
                  placeholder: (context, _) =>
                      Container(color: context.appColors.fill),
                ),
              ),
            ),
          ),
        ),
        if (message.kind == 'board')
          TextButton.icon(
            onPressed: open,
            icon: const Icon(Icons.download_outlined, size: 18),
            label: Text('原畫質 ${message.imageWidth} × ${message.imageHeight}'),
          ),
      ],
    );
  }
}
