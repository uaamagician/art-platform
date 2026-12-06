import 'package:cached_network_image/cached_network_image.dart';

import 'package:file_picker/file_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'package:material_ui/material_ui.dart';
import '../widgets/mascot.dart';

class ImageViewerScreen extends StatefulWidget {
  final List<String> imageUrls;
  final int initialIndex;

  /// 顯示「下載原圖」按鈕（群組聊天室的圖片、畫布）。
  final bool allowDownload;

  const ImageViewerScreen({
    super.key,
    required this.imageUrls,
    this.initialIndex = 0,
    this.allowDownload = false,
  });

  @override
  State<ImageViewerScreen> createState() => _ImageViewerScreenState();
}

class _ImageViewerScreenState extends State<ImageViewerScreen> {
  late final PageController _controller = PageController(
    initialPage: widget.initialIndex,
  );
  late int _index = widget.initialIndex;
  bool _downloading = false;

  /// 下載原始檔案（不是縮圖），讓使用者選存在哪裡。
  Future<void> _download() async {
    if (_downloading) return;
    setState(() => _downloading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final url = widget.imageUrls[_index];
      final ref = FirebaseStorage.instance.refFromURL(url);
      final bytes = await ref.getData(60 * 1024 * 1024);
      if (bytes == null) throw StateError('empty');
      final name = ref.name.contains('.') ? ref.name : '${ref.name}.png';
      final ext = name.split('.').last.toLowerCase();
      final saved = await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: ext == 'png' ? 'image/png' : 'image/jpeg',
        dialogTitle: '儲存原圖',
      );
      if (saved != null) messenger.showSnackBar(const SnackBar(content: Text('已儲存原圖')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('下載失敗，請稍後再試')));
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          PageView.builder(
            controller: _controller,
            itemCount: widget.imageUrls.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => InteractiveViewer(
              minScale: 1,
              maxScale: 5,
              child: Center(
                child: CachedNetworkImage(
                  imageUrl: widget.imageUrls[i],
                  fit: BoxFit.contain,
                  placeholder: (context, url) =>
                      const MascotLoading(),
                ),
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Row(
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(foregroundColor: Colors.white),
                    child: const Text('關閉'),
                  ),
                  const Spacer(),
                  if (widget.imageUrls.length > 1)
                    Text(
                      '${_index + 1} / ${widget.imageUrls.length}',
                      style: const TextStyle(color: Colors.white),
                    ),
                  const SizedBox(width: 12),
                  if (widget.allowDownload)
                    _downloading
                        ? const Padding(
                            padding: EdgeInsets.all(12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                            ),
                          )
                        : TextButton.icon(
                            onPressed: _download,
                            style: TextButton.styleFrom(foregroundColor: Colors.white),
                            icon: const Icon(Icons.download_outlined),
                            label: const Text('下載原圖'),
                          ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
