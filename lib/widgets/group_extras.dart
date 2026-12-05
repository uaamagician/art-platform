
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../models/group.dart';
import '../services/group_service.dart';
import '../theme/app_theme.dart';

// 群組的附加功能：頭像、公開／私人、邀請碼（傳送碼）。
// 都放在這個檔案，原本的群組畫面只多接幾行。

/// 選一張圖當群組頭像。取消回傳 null。
Future<({Uint8List bytes, String type})?> pickGroupPhoto() async {
  final file = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 600,
    maxHeight: 600,
    imageQuality: 88,
  );
  if (file == null) return null;
  final bytes = await file.readAsBytes();
  final name = file.name.toLowerCase();
  final type = name.endsWith('.png')
      ? 'image/png'
      : name.endsWith('.webp')
          ? 'image/webp'
          : 'image/jpeg';
  return (bytes: bytes, type: type);
}

/// 群組頭像：有圖顯示圖，沒有就顯示名稱第一個字。
class GroupAvatar extends StatelessWidget {
  final String name;
  final String photoUrl;
  final double size;
  final bool isPrivate;

  const GroupAvatar({
    super.key,
    required this.name,
    this.photoUrl = '',
    this.size = 52,
    this.isPrivate = false,
  });

  Widget _letter(BuildContext context) {
    final colors = context.appColors;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      color: colors.tileTints[name.hashCode.abs() % colors.tileTints.length],
      child: Text(
        name.isNotEmpty ? name.characters.first : '群',
        style: TextStyle(
          fontSize: size * 0.42,
          fontWeight: FontWeight.w900,
          color: colors.ink,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final image = photoUrl.isEmpty
        ? _letter(context)
        : CachedNetworkImage(
            imageUrl: photoUrl,
            width: size,
            height: size,
            fit: BoxFit.cover,
            placeholder: (context, _) => _letter(context),
            errorWidget: (context, _, _) => _letter(context),
          );
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(size * 0.3),
            child: image,
          ),
          if (isPrivate)
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: context.appColors.card,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.appColors.line),
                ),
                child: Icon(
                  Icons.lock_rounded,
                  size: size * 0.24,
                  color: context.appColors.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 建立群組表單的結果。
class NewGroupInput {
  final String name;
  final String description;
  final bool isPrivate;
  final Uint8List? photo;
  final String photoType;

  const NewGroupInput({
    required this.name,
    required this.description,
    required this.isPrivate,
    this.photo,
    this.photoType = 'image/jpeg',
  });
}

/// 建立群組：可以選頭像、名稱、簡介、公開或私人。
Future<NewGroupInput?> showCreateGroupSheet(BuildContext context) {
  return showDialog<NewGroupInput>(
    context: context,
    builder: (context) => const _CreateGroupSheet(),
  );
}

class _CreateGroupSheet extends StatefulWidget {
  const _CreateGroupSheet();

  @override
  State<_CreateGroupSheet> createState() => _CreateGroupSheetState();
}

class _CreateGroupSheetState extends State<_CreateGroupSheet> {
  final _name = TextEditingController();
  final _description = TextEditingController();
  bool _private = false;
  Uint8List? _photo;
  String _photoType = 'image/jpeg';

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await pickGroupPhoto();
    if (picked == null || !mounted) return;
    setState(() {
      _photo = picked.bytes;
      _photoType = picked.type;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final canCreate = _name.text.trim().isNotEmpty;
    return AlertDialog(
      title: const Text('建立群組'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: GestureDetector(
                onTap: _pick,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(26),
                      child: _photo != null
                          ? Image.memory(_photo!, width: 88, height: 88, fit: BoxFit.cover)
                          : Container(
                              width: 88,
                              height: 88,
                              color: colors.tint,
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 34,
                                color: colors.muted,
                              ),
                            ),
                    ),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: CircleAvatar(
                        radius: 14,
                        backgroundColor: colors.primary,
                        child: Icon(Icons.edit, size: 14, color: colors.onPrimary),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Center(
              child: Text(
                '點一下選群組頭像（選填）',
                style: TextStyle(fontSize: 12, color: colors.muted),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _name,
              maxLength: 30,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: '群組名稱'),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _description,
              maxLines: 3,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: '簡介（選填）',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(
                    value: false,
                    icon: Icon(Icons.public, size: 18),
                    label: Text('公開'),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: Icon(Icons.lock_outline, size: 18),
                    label: Text('私人'),
                  ),
                ],
                selected: {_private},
                onSelectionChanged: (v) => setState(() => _private = v.first),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              _private
                  ? '私人群組不會出現在「探索群組」，只有拿到邀請碼的人才能加入。'
                  : '公開群組會出現在「探索群組」，任何人都可以直接加入；也可以用邀請碼邀朋友。',
              style: TextStyle(fontSize: 12, color: colors.muted, height: 1.5),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          style: cancelButtonStyle(context),
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: canCreate
              ? () => Navigator.pop(
                    context,
                    NewGroupInput(
                      name: _name.text.trim(),
                      description: _description.text.trim(),
                      isPrivate: _private,
                      photo: _photo,
                      photoType: _photoType,
                    ),
                  )
              : null,
          child: const Text('建立'),
        ),
      ],
    );
  }
}

/// 輸入邀請碼加入群組。取消回傳 null。
Future<String?> showJoinByCodeDialog(BuildContext context) {
  return showDialog<String>(
    context: context,
    builder: (context) => const _JoinByCodeDialog(),
  );
}

class _JoinByCodeDialog extends StatefulWidget {
  const _JoinByCodeDialog();

  @override
  State<_JoinByCodeDialog> createState() => _JoinByCodeDialogState();
}

class _JoinByCodeDialogState extends State<_JoinByCodeDialog> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('用邀請碼加入'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '向群組成員要一組 6 碼的邀請碼，輸入後就能加入，私人群組也可以。',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: context.appColors.muted,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _code,
            autofocus: true,
            maxLength: 12,
            textCapitalization: TextCapitalization.characters,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              letterSpacing: 6,
            ),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
            ],
            onSubmitted: (v) => Navigator.pop(context, v.trim()),
            decoration: const InputDecoration(hintText: 'ABC234', counterText: ''),
          ),
        ],
      ),
      actions: [
        TextButton(
          style: cancelButtonStyle(context),
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _code.text.trim()),
          child: const Text('加入'),
        ),
      ],
    );
  }
}

/// 群組成員頁最上面的「群組資料」：頭像（服主／管理員可以換）、公開／私人（服主）、邀請碼。
class GroupInfoCard extends StatefulWidget {
  final Group group;
  final String uid;

  const GroupInfoCard({super.key, required this.group, required this.uid});

  @override
  State<GroupInfoCard> createState() => _GroupInfoCardState();
}

class _GroupInfoCardState extends State<GroupInfoCard> {
  final _service = GroupService();
  String? _code;
  bool _codeLoaded = false;
  bool _busy = false;

  Group get _group => widget.group;
  bool get _isOwner => _group.ownerId == widget.uid;
  bool get _canManage => _group.canManage(widget.uid);

  @override
  void initState() {
    super.initState();
    _loadCode();
  }

  Future<void> _loadCode() async {
    final code = await _service.inviteCode(_group.id);
    if (!mounted) return;
    setState(() {
      _code = code;
      _codeLoaded = true;
    });
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _run(Future<void> Function() action, {String? error}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (_) {
      if (mounted) _toast(error ?? '操作失敗，請稍後再試');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changePhoto() => _run(() async {
        final picked = await pickGroupPhoto();
        if (picked == null) return;
        await _service.setPhoto(_group.id, widget.uid, picked.bytes, picked.type);
        if (mounted) _toast('已更新群組頭像');
      }, error: '更新頭像失敗，請稍後再試');

  Future<void> _makeCode({bool regenerate = false}) => _run(() async {
        final code = await _service.ensureInviteCode(_group.id, regenerate: regenerate);
        if (mounted) setState(() => _code = code);
      }, error: '產生邀請碼失敗：資料庫規則可能還沒更新到 Firebase');

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _code!));
    if (mounted) _toast('已複製邀請碼');
  }

  Future<void> _share() => SharePlus.instance.share(
        ShareParams(
          text: '來「畫啦」加入我的群組「${_group.name}」！在群組頁點「邀請碼」輸入：$_code',
        ),
      );

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.line),
      ),
      // 讓裡面的開關自己畫水波紋，不被外框的底色蓋住。
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                GroupAvatar(
                  name: _group.name,
                  photoUrl: _group.photoUrl,
                  size: 64,
                  isPrivate: _group.isPrivate,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _group.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            _group.isPrivate ? Icons.lock_outline : Icons.public,
                            size: 14,
                            color: colors.muted,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _group.isPrivate ? '私人群組' : '公開群組',
                            style: TextStyle(fontSize: 12, color: colors.muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (_canManage)
                  OutlinedButton(
                    onPressed: _busy ? null : _changePhoto,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 34),
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    child: const Text('換頭像'),
                  ),
              ],
            ),
            if (_isOwner) ...[
              const SizedBox(height: 6),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('私人群組'),
                subtitle: const Text(
                  '不會出現在探索，只能用邀請碼加入',
                  style: TextStyle(fontSize: 12),
                ),
                value: _group.isPrivate,
                onChanged: _busy
                    ? null
                    : (v) => _run(() => _service.setPrivate(_group.id, v)),
              ),
            ],
            const Divider(height: 24),
            Text(
              '邀請碼',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: colors.muted,
              ),
            ),
            const SizedBox(height: 8),
            if (!_codeLoaded)
              const SizedBox(
                height: 36,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              )
            else if (_code == null)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _isOwner ? '還沒有邀請碼，產生一組讓朋友加入。' : '服主還沒有產生邀請碼。',
                      style: TextStyle(fontSize: 13, color: colors.muted),
                    ),
                  ),
                  if (_isOwner)
                    FilledButton(
                      onPressed: _busy ? null : _makeCode,
                      child: const Text('產生'),
                    ),
                ],
              )
            else
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(
                      color: colors.tint,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: SelectableText(
                      _code!,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 4,
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    tooltip: '複製',
                    onPressed: _copy,
                    icon: const Icon(Icons.copy_rounded, size: 20),
                  ),
                  IconButton(
                    tooltip: '分享',
                    onPressed: _share,
                    icon: const Icon(Icons.ios_share_rounded, size: 20),
                  ),
                  if (_isOwner)
                    IconButton(
                      tooltip: '換一組新的（舊的會失效）',
                      onPressed: _busy ? null : () => _makeCode(regenerate: true),
                      icon: const Icon(Icons.refresh_rounded, size: 20),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
