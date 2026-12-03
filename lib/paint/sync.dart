// 畫布同步：把操作送出去、收別人的操作。
//
// 畫的過程只在自己手機上，按「儲存」才用 [PaintSync.commit] 一次送出（省資料庫讀寫次數）。
//
// PaintDocument 只認得 PaintSync 這個介面，所以可以換不同的傳輸方式：
// - LoopbackPaintHub：在同一台機器裡模擬多人（離線白板、雙畫布測試頁）。
// - FirestorePaintSync（firestore_paint_sync.dart）：真的群組，用 Firestore。
// 之後做語音聊天時，可以再加一個用 WebRTC data channel 的版本，延遲會更低。

import 'dart:async';
import 'dart:typed_data';

import 'model.dart';

abstract class PaintSync {
  String get userId;

  /// 每次有變動就給完整清單（跟 Firestore 的 snapshot 一樣）。
  Stream<List<LayerInfo>> get layers;
  Stream<List<PaintOp>> get ops;

  Stream<List<BrushDoc>> get brushes;

  /// 儲存：一次送出新的操作、刪掉復原的操作。
  Future<void> commit({List<PaintOp> add = const [], List<String> remove = const []});
  Future<void> upsertLayer(LayerInfo layer);
  Future<void> deleteLayer(String id);
  Future<void> addBrush(BrushDoc brush);

  /// 上傳匯入的圖片，回傳網址（存進操作裡，別人用網址下載）。
  Future<String> uploadImage(String name, Uint8List png);
  Future<Uint8List> downloadImage(String url);

  void dispose();
}

/// 在記憶體裡模擬一個房間。每個 client 是一個「使用者」。
///
/// 為了跟真的網路一樣，資料一律序列化再解析（toMap → fromMap），
/// 自己的變更馬上回來，別人的變更延遲 [latency] 才到。
class LoopbackPaintHub {
  final Duration latency;

  LoopbackPaintHub({this.latency = Duration.zero});

  final Map<String, Map<String, Object?>> _ops = {};
  final Map<String, Map<String, Object?>> _layers = {};
  final Map<String, Map<String, Object?>> _brushes = {};
  final Map<String, Uint8List> _files = {};
  final List<LoopbackPaintSync> _clients = [];

  LoopbackPaintSync client(String userId) {
    final c = LoopbackPaintSync._(this, userId);
    _clients.add(c);
    return c;
  }

  void _changed(String from, void Function(LoopbackPaintSync c) deliver) {
    for (final c in List.of(_clients)) {
      if (c.userId == from || latency == Duration.zero) {
        deliver(c);
      } else {
        Timer(latency, () {
          if (!c._disposed) deliver(c);
        });
      }
    }
  }

  List<PaintOp> _opsSnapshot() => [
        for (final e in _ops.entries) ?PaintOp.fromMap(e.key, e.value),
      ];

  List<LayerInfo> _layersSnapshot() => [
        for (final e in _layers.entries) LayerInfo.fromMap(e.key, e.value),
      ];

  List<BrushDoc> _brushesSnapshot() => [
        for (final e in _brushes.entries) ?BrushDoc.fromMap(e.key, e.value),
      ];
}

class LoopbackPaintSync implements PaintSync {
  final LoopbackPaintHub _hub;
  @override
  final String userId;
  bool _disposed = false;

  LoopbackPaintSync._(this._hub, this.userId);

  late final _layers = _Replay<List<LayerInfo>>(() => _hub._layersSnapshot());
  late final _ops = _Replay<List<PaintOp>>(() => _hub._opsSnapshot());
  late final _brushes = _Replay<List<BrushDoc>>(() => _hub._brushesSnapshot());

  @override
  Stream<List<LayerInfo>> get layers => _layers.stream;
  @override
  Stream<List<PaintOp>> get ops => _ops.stream;
  @override
  Stream<List<BrushDoc>> get brushes => _brushes.stream;

  /// 測試用：總共送出幾次（模擬資料庫寫入次數）。
  int writes = 0;

  @override
  Future<void> commit({List<PaintOp> add = const [], List<String> remove = const []}) async {
    if (add.isEmpty && remove.isEmpty) return;
    for (final op in add) {
      _hub._ops[op.id] = op.toMap();
    }
    for (final id in remove) {
      _hub._ops.remove(id);
    }
    writes += add.length + remove.length;
    final snap = _hub._opsSnapshot();
    _hub._changed(userId, (c) => c._ops.emit(snap));
  }

  @override
  Future<void> upsertLayer(LayerInfo layer) async {
    _hub._layers[layer.id] = layer.toMap();
    final snap = _hub._layersSnapshot();
    _hub._changed(userId, (c) => c._layers.emit(snap));
  }

  @override
  Future<void> deleteLayer(String id) async {
    _hub._layers.remove(id);
    final snap = _hub._layersSnapshot();
    _hub._changed(userId, (c) => c._layers.emit(snap));
  }

  @override
  Future<void> addBrush(BrushDoc brush) async {
    _hub._brushes[brush.id] = brush.toMap();
    final snap = _hub._brushesSnapshot();
    _hub._changed(userId, (c) => c._brushes.emit(snap));
  }

  @override
  Future<String> uploadImage(String name, Uint8List png) async {
    final url = 'mem:$name';
    _hub._files[url] = png;
    return url;
  }

  @override
  Future<Uint8List> downloadImage(String url) async {
    final bytes = _hub._files[url];
    if (bytes == null) throw StateError('找不到圖片 $url');
    return bytes;
  }

  @override
  void dispose() {
    _disposed = true;
    _hub._clients.remove(this);
    for (final r in [_layers, _ops, _brushes]) {
      r.close();
    }
  }
}

/// 訂閱時先送一次目前的值（跟 Firestore snapshot 一樣）。
class _Replay<T> {
  final T Function() _current;
  late final StreamController<T> _controller = StreamController<T>.broadcast(
    onListen: () => scheduleMicrotask(() {
      if (!_controller.isClosed) _controller.add(_current());
    }),
  );

  _Replay(this._current);

  Stream<T> get stream => _controller.stream;

  void emit(T value) {
    if (!_controller.isClosed && _controller.hasListener) _controller.add(value);
  }

  void close() => _controller.close();
}
