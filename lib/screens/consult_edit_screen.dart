import 'dart:async';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:material_ui/material_ui.dart';

import '../models/consult.dart';
import '../paint/document.dart';
import '../paint/sync.dart';
import '../paint/ui/paint_canvas.dart';
import '../paint/ui/paint_studio.dart';
import '../services/auth_service.dart';
import '../services/consult_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../widgets/mascot.dart';

class ConsultEditScreen extends StatefulWidget {
  final Consult consult;
  final String userId;

  const ConsultEditScreen({
    super.key,
    required this.consult,
    required this.userId,
  });

  @override
  State<ConsultEditScreen> createState() => _ConsultEditScreenState();
}

class _ConsultEditScreenState extends State<ConsultEditScreen> {
  static const _maxImageBytes = 20 * 1024 * 1024;

  final _tools = PaintTools();
  final _view = CanvasView();
  final _ready = Completer<void>();
  late final LoopbackPaintHub _hub;
  late final PaintDocument _doc;

  bool _loading = true;
  bool _sending = false;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _hub = LoopbackPaintHub();
    _doc = PaintDocument(sync: _hub.client(widget.userId));
    _doc.addListener(_onDocumentChanged);
    _doc.attach();
    unawaited(_loadSourceImage());
  }

  @override
  void dispose() {
    if (!_ready.isCompleted) _ready.complete();
    _doc.removeListener(_onDocumentChanged);
    _doc.dispose();
    _tools.dispose();
    _view.dispose();
    super.dispose();
  }

  void _onDocumentChanged() {
    if (_ready.isCompleted) return;
    if (_doc.loadError != null) {
      _ready.completeError(StateError(_doc.loadError!));
    } else if (_doc.layersLoaded && _doc.opsLoaded && _doc.layers.isNotEmpty) {
      _ready.complete();
    }
  }

  Future<void> _loadSourceImage() async {
    try {
      await _ready.future;
      if (!mounted) return;
      final bytes = await FirebaseStorage.instance
          .refFromURL(widget.consult.imageUrl)
          .getData(_maxImageBytes);
      if (bytes == null) throw StateError('原圖下載失敗');
      if (!mounted) return;

      final error = await _doc.importImage(bytes);
      if (error != null) throw StateError(error);
      if (!mounted) return;
      setState(() => _loading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadError = '原圖載入失敗，請檢查網路或稍後重試';
        _loading = false;
      });
    }
  }

  void _message(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _sendDraft() async {
    if (_sending || _loading || _loadError != null) return;

    var commentText = '';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('送出改圖'),
        content: TextField(
          autofocus: true,
          minLines: 2,
          maxLines: 5,
          maxLength: 500,
          onChanged: (value) => commentText = value,
          decoration: const InputDecoration(
            hintText: '留言（選填）',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: context.appColors.sub),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.of(context).pop(true),
            icon: const Icon(Icons.send_outlined),
            label: const Text('送出'),
          ),
        ],
      ),
    );
    final text = commentText.trim();
    if (confirmed != true || !mounted) return;

    final user = AuthService().currentUser;
    if (user == null || user.uid != widget.userId) {
      _message('登入狀態已變更，請重新登入後再送出');
      return;
    }

    setState(() => _sending = true);
    String? uploadedPath;
    final storage = StorageService();
    try {
      final png = await _doc.exportPng();
      if (png.lengthInBytes >= _maxImageBytes) {
        _message('改圖超過 20MB，請縮小圖片或簡化圖層後再送出');
        return;
      }

      final file = await storage.uploadBytes(
        path:
            'consults/${user.uid}/${widget.consult.id}/floors/${DateTime.now().microsecondsSinceEpoch}.png',
        bytes: png,
        contentType: 'image/png',
      );
      uploadedPath = file.path;
      await ConsultService().addFloor(
        widget.consult.id,
        user: user,
        text: text,
        imageUrl: file.url,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (uploadedPath != null) await storage.deleteQuietly(uploadedPath);
      if (mounted) _message('送出失敗，請檢查網路後再試');
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('改圖工作室'),
        actions: [
          IconButton(
            tooltip: '送出改圖',
            onPressed: _loading || _loadError != null || _sending
                ? null
                : _sendDraft,
            icon: _sending
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.send_outlined),
          ),
        ],
      ),
      body: _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(_loadError!, textAlign: TextAlign.center),
              ),
            )
          : _loading
          ? const MascotLoading()
          : AbsorbPointer(
              absorbing: _sending,
              child: PaintStudio(
                doc: _doc,
                tools: _tools,
                view: _view,
                showSaveButton: false,
              ),
            ),
    );
  }
}
