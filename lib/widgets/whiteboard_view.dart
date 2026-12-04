import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/group.dart';
import '../paint/board.dart';
import '../paint/document.dart';
import '../paint/firestore_paint_sync.dart';
import '../paint/ui/paint_canvas.dart';
import '../paint/ui/paint_studio.dart';
import '../screens/upload_screen.dart';
import '../services/auth_service.dart';
import '../services/group_service.dart';
import '../theme/app_theme.dart';
import 'user_avatar.dart';

/// 群組的共享白板（茶繪）。程式在 lib/paint/，可以用 lib/dev/paint_playground.dart 單獨測試。
///
/// - 一個群組可以有很多張畫布（上面的分頁切換），畫完一張可以開下一張。
/// - 畫的東西按「儲存」才會給群組成員看到。
/// - 誰可以畫畫看群組的設定（身分、禁畫、鎖定），在「成員」分頁調整。
/// - 有人正在畫的畫布，分頁上會顯示他的頭像。
class WhiteboardView extends StatefulWidget {
  final Group group;
  final String uid;

  const WhiteboardView({super.key, required this.group, required this.uid});

  @override
  State<WhiteboardView> createState() => _WhiteboardViewState();
}

class _WhiteboardViewState extends State<WhiteboardView> {
  late final BoardService _boards = BoardService(widget.group.id);
  final _tools = PaintTools();
  final _view = CanvasView();

  StreamSubscription<List<Board>>? _boardSub;
  StreamSubscription<List<Presence>>? _presenceSub;
  List<Board> _boardList = const [];
  bool _boardsLoaded = false;
  List<Presence> _presence = const [];
  String? _boardId;
  PaintDocument? _doc;
  Object? _error;
  Timer? _presenceTick;

  Group get group => widget.group;
  bool get _canDraw => group.canPaint(widget.uid);

  String? get _readOnlyReason {
    if (_canDraw) return null;
    final role = group.roleOf(widget.uid);
    if (group.isPaintBanned(widget.uid)) return '你被服主或管理員禁止畫畫';
    if (group.locked) return '白板鎖定中，只有服主和管理員能畫';
    if (role == GroupRole.guest) return '訪客只能看，不能畫畫';
    return '這個群組只有服主和管理員能畫畫';
  }

  Board? get _board {
    for (final b in _boardList) {
      if (b.id == _boardId) return b;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    _boardSub = _boards.boards().listen(_onBoards, onError: (Object e) => setState(() => _error = e));
    _presenceSub = _boards.presence().listen((p) => setState(() => _presence = p), onError: (_) {});
    // 「誰正在畫」超過 60 秒沒更新就拿掉，每 20 秒重新整理一次畫面。
    _presenceTick = Timer.periodic(const Duration(seconds: 20), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      setState(() => _presence = _presence.where((p) => now.difference(p.at).inSeconds < 60).toList());
    });
  }

  void _onBoards(List<Board> list) {
    setState(() {
      _boardList = list;
      _boardsLoaded = true;
      _error = null;
    });
    if (_boardId == null || !list.any((b) => b.id == _boardId)) {
      if (list.isNotEmpty) _open(list.first);
    }
  }

  void _open(Board board) {
    if (board.id == _boardId && _doc != null) return;
    _closeDoc();
    final user = AuthService().currentUser;
    final doc = PaintDocument(
      sync: FirestorePaintSync(groupId: group.id, boardId: board.id, userId: widget.uid),
      width: board.width,
      height: board.height,
      canDraw: _canDraw,
      maxLayers: board.maxLayers,
      onActivity: () => _boards.markDrawing(
        widget.uid,
        board.id,
        name: user?.displayName ?? '',
        photoUrl: user?.photoURL ?? '',
      ),
    )..attach();
    _view.userMoved = false;
    _view.scale = 1;
    setState(() {
      _boardId = board.id;
      _doc = doc;
    });
  }

  /// 換畫布或離開時：還沒儲存的自動存起來，免得畫了半天不見。
  void _closeDoc() {
    final doc = _doc;
    if (doc == null) return;
    _doc = null;
    if (doc.hasUnsaved) {
      doc.save().whenComplete(doc.dispose);
    } else {
      doc.dispose();
    }
  }

  @override
  void didUpdateWidget(WhiteboardView old) {
    super.didUpdateWidget(old);
    final doc = _doc;
    if (doc != null && doc.canDraw != _canDraw) {
      doc.canDraw = _canDraw;
      if (!_canDraw) doc.cancelStroke();
      setState(() {});
    }
  }

  @override
  void dispose() {
    _boardSub?.cancel();
    _presenceSub?.cancel();
    _presenceTick?.cancel();
    _boards.clearPresence(widget.uid);
    _closeDoc();
    _tools.dispose();
    _view.dispose();
    super.dispose();
  }

  void _msg(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  // ---- 畫布：新增、改名、刪除 ------------------------------------------------

  Future<void> _createBoard() async {
    final result = await showDialog<(String, BoardSize)>(
      context: context,
      builder: (context) => _NewBoardDialog(defaultName: '畫布 ${_boardList.length + 1}'),
    );
    if (result == null) return;
    try {
      final order = _boardList.isEmpty ? 0.0 : _boardList.last.order + 1;
      final id = await _boards.create(name: result.$1, size: result.$2, uid: widget.uid, order: order);
      if (!mounted) return;
      _boardId = null;
      final created = Board(
        id: id,
        name: result.$1,
        width: result.$2.width,
        height: result.$2.height,
        createdBy: widget.uid,
        order: order,
      );
      _open(created);
    } catch (_) {
      _msg('新增畫布失敗，請檢查網路或權限');
    }
  }

  Future<void> _boardMenu(Board b) async {
    final canEdit = b.createdBy == widget.uid || group.canManage(widget.uid);
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: context.appColors.panel,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(b.name, style: const TextStyle(fontWeight: FontWeight.w800)),
              subtitle: Text('${b.width} × ${b.height}'),
            ),
            if (canEdit)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('重新命名'),
                onTap: () => Navigator.pop(context, 'rename'),
              ),
            if (canEdit)
              ListTile(
                leading: Icon(Icons.delete_outline, color: context.appColors.danger),
                title: Text('刪除畫布', style: TextStyle(color: context.appColors.danger)),
                onTap: () => Navigator.pop(context, 'delete'),
              ),
            if (!canEdit)
              const ListTile(title: Text('只有建立的人、服主和管理員可以改名或刪除')),
          ],
        ),
      ),
    );
    if (!mounted || action == null) return;
    if (action == 'rename') {
      final controller = TextEditingController(text: b.name);
      final name = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('畫布名稱'),
          content: TextField(controller: controller, autofocus: true, maxLength: 30),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
            TextButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('確定')),
          ],
        ),
      );
      if (name != null && name.isNotEmpty) {
        await _boards.rename(b.id, name).catchError((_) => _msg('改名失敗'));
      }
    } else if (action == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('刪除「${b.name}」？'),
          content: const Text('上面所有人畫的東西都會一起刪掉，無法復原。'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppPalette.deleteColor),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('刪除'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      if (b.id == _boardId) {
        final doc = _doc;
        _doc = null;
        _boardId = null;
        doc?.dispose();
        setState(() {});
      }
      try {
        await _boards.delete(b.id);
      } catch (_) {
        _msg('刪除失敗，請檢查權限');
      }
    }
  }

  // ---- 發布 -----------------------------------------------------------------

  void _publish(Uint8List png) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => UploadScreen(
        seed: UploadSeed(imageName: 'whiteboard.png', imageBytes: png),
      ),
    ));
  }

  /// 發布到群組：原畫質 PNG 放到聊天室，大家都可以下載。
  Future<void> _postToGroup(Uint8List png) async {
    final user = AuthService().currentUser;
    final board = _board;
    if (user == null || board == null) return;
    try {
      _msg('上傳中…');
      await GroupService().sendImage(
        group.id,
        user,
        bytes: png,
        contentType: 'image/png',
        width: board.width,
        height: board.height,
        kind: 'board',
        caption: board.name,
      );
      if (mounted) _msg('已發布到群組聊天室，大家可以下載原圖');
    } catch (_) {
      if (mounted) _msg('發布失敗，請檢查網路');
    }
  }

  void _fullscreen() {
    final doc = _doc;
    if (doc == null) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (context) => Scaffold(
        body: SafeArea(
          child: PaintStudio(
            doc: doc,
            tools: _tools,
            // 全螢幕的畫面大小不同，用自己的縮放位置。
            view: CanvasView(),
            fullscreen: true,
            onToggleFullscreen: () => Navigator.of(context).pop(),
            onPublish: _publish,
            onPostToGroup: _postToGroup,
            readOnlyReason: _readOnlyReason,
          ),
        ),
      ),
    ));
  }

  // ---- 畫面 -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    return Column(
      children: [
        _boardStrip(),
        Expanded(
          child: _error != null
              ? _centerText('白板讀取失敗。\n資料庫規則（firestore.rules）可能還沒更新到 Firebase。')
              : !_boardsLoaded
                  ? const Center(child: CircularProgressIndicator())
                  : _boardList.isEmpty
                      ? _empty()
                      : doc == null
                          ? const Center(child: CircularProgressIndicator())
                          : PaintStudio(
                              key: ValueKey(_boardId),
                              doc: doc,
                              tools: _tools,
                              view: _view,
                              onToggleFullscreen: _fullscreen,
                              onPublish: _publish,
                              onPostToGroup: _postToGroup,
                              readOnlyReason: _readOnlyReason,
                            ),
        ),
      ],
    );
  }

  Widget _centerText(String text) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(text, textAlign: TextAlign.center, style: TextStyle(color: context.appColors.muted)),
        ),
      );

  Widget _empty() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('還沒有畫布', style: TextStyle(color: context.appColors.muted)),
            const SizedBox(height: 12),
            if (_canDraw)
              FilledButton.icon(
                onPressed: _createBoard,
                icon: const Icon(Icons.add),
                label: const Text('開一張新畫布'),
              )
            else
              Text(_readOnlyReason ?? '', style: TextStyle(color: context.appColors.muted)),
          ],
        ),
      );

  /// 上面的畫布分頁：名稱＋正在畫的人的頭像。長按（或點選中的那張）開選單。
  Widget _boardStrip() {
    return SizedBox(
      height: 46,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 6),
        children: [
          for (final b in _boardList) _boardChip(b),
          if (_canDraw)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: ActionChip(
                avatar: const Icon(Icons.add, size: 18),
                label: const Text('新畫布'),
                onPressed: _createBoard,
              ),
            ),
        ],
      ),
    );
  }

  Widget _boardChip(Board b) {
    final selected = b.id == _boardId;
    final drawing = _presence.where((p) => p.boardId == b.id && p.uid != widget.uid).toList();
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onLongPress: () => _boardMenu(b),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => selected ? _boardMenu(b) : _open(b),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: selected ? context.appColors.cyanBg : context.appColors.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: selected ? context.appColors.primary : context.appColors.line),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(b.name, style: TextStyle(fontWeight: selected ? FontWeight.w800 : FontWeight.w500)),
                if (drawing.isNotEmpty) ...[
                  const SizedBox(width: 6),
                  _avatars(drawing),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 疊在一起的小頭像，最多 3 個，再多顯示 +N。
  Widget _avatars(List<Presence> list) {
    final shown = list.take(3).toList();
    return Tooltip(
      message: '${list.map((p) => p.name.isEmpty ? '有人' : p.name).join('、')} 正在畫',
      child: SizedBox(
        height: 24,
        width: 24.0 + (shown.length - 1) * 14 + (list.length > 3 ? 22 : 0),
        child: Stack(
          children: [
            for (var i = 0; i < shown.length; i++)
              Positioned(
                left: i * 14.0,
                child: Container(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: context.appColors.primary, width: 1.5),
                  ),
                  child: UserAvatar(photoUrl: shown[i].photoUrl, name: shown[i].name, radius: 10.5),
                ),
              ),
            if (list.length > 3)
              Positioned(
                left: shown.length * 14.0 + 10,
                top: 4,
                child: Text('+${list.length - 3}', style: const TextStyle(fontSize: 11)),
              ),
          ],
        ),
      ),
    );
  }
}

class _NewBoardDialog extends StatefulWidget {
  final String defaultName;

  const _NewBoardDialog({required this.defaultName});

  @override
  State<_NewBoardDialog> createState() => _NewBoardDialogState();
}

class _NewBoardDialogState extends State<_NewBoardDialog> {
  late final _name = TextEditingController(text: widget.defaultName);
  var _size = BoardSize.large;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('開新畫布'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _name,
            maxLength: 30,
            decoration: const InputDecoration(labelText: '名稱'),
          ),
          const SizedBox(height: 8),
          const Text('大小（橫式）'),
          const SizedBox(height: 6),
          for (final s in BoardSize.values)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: Icon(
                _size == s ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                color: _size == s ? context.appColors.primary : null,
              ),
              title: Text('${s.label}　${s.width} × ${s.height}'),
              subtitle: Text('最多 ${s.maxLayers} 個圖層${s == BoardSize.huge ? '，舊手機可能會比較卡' : ''}'),
              onTap: () => setState(() => _size = s),
            ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () {
            final name = _name.text.trim();
            Navigator.pop(context, (name.isEmpty ? widget.defaultName : name, _size));
          },
          child: const Text('建立'),
        ),
      ],
    );
  }
}
