// 一張共享畫布的狀態：圖層、每層的快取圖、正在畫的筆畫、復原／重做、選取範圍。
//
// 每個圖層存一張「到目前為止」的點陣圖。新操作接在最後面時，只把那一筆畫上去（很快）；
// 如果中間有操作被刪掉（復原）或順序插隊，才整層重播一次。
//
// 自己畫的東西先放在「還沒儲存」清單，只有自己看得到；按「儲存」才一次送給群組。
// 圖層的新增、刪除、設定會馬上同步（很少發生，而且別人的畫面要知道有這個圖層）。

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:uuid/uuid.dart';

import 'brushes.dart';
import 'dabs.dart';
import 'flood.dart';
import 'model.dart';
import 'render.dart';
import 'sync.dart';

/// 目前選的筆刷（內建或群組匯入）。
class ActiveBrush {
  final String key;
  final String name;
  final BrushParams params;
  final bool eraser;
  final double defaultSize;
  final double defaultOpacity;
  final double streamline;

  /// 分類名稱（群組匯入的是「匯入」）。
  final String category;

  const ActiveBrush({
    required this.key,
    required this.name,
    required this.params,
    required this.eraser,
    required this.defaultSize,
    required this.defaultOpacity,
    required this.streamline,
    required this.category,
  });

  factory ActiveBrush.preset(BrushPreset p) => ActiveBrush(
        key: 'builtin:${p.id}',
        name: p.name,
        params: p.params,
        eraser: p.eraser,
        defaultSize: p.defaultSize,
        defaultOpacity: p.defaultOpacity,
        streamline: p.streamline,
        category: p.category.label,
      );

  factory ActiveBrush.group(BrushDoc d) => ActiveBrush(
        key: d.tipId,
        name: d.name,
        // 筆尖和紋理指到這支群組筆刷自己的圖。
        params: d.params.copyWith(
          tip: d.tipId,
          grain: d.grainPng != null ? d.grainId : null,
          clearGrain: d.grainPng == null,
        ),
        eraser: false,
        defaultSize: d.defaultSize,
        defaultOpacity: 1,
        streamline: 0.3,
        category: '匯入',
      );
}

/// 目前的工具。
enum ToolMode {
  brush('筆刷', 'brush'),
  lasso('套索選取', 'lasso'),
  lassoFill('套索填色', 'lassoFill'),
  lassoErase('套索擦除', 'lassoErase'),
  gradient('漸層', 'gradient'),
  bucket('油漆桶', 'bucket'),
  move('移動變形', 'move'),
  liquify('液化', 'liquify');

  final String label;
  final String key;
  const ToolMode(this.label, this.key);
}

/// 筆刷、顏色、大小等工具設定（每個人自己的，不同步）。
class PaintTools extends ChangeNotifier {
  ToolMode mode = ToolMode.brush;

  /// 對稱尺規：畫一邊，另一邊自動畫出來。
  bool symmetry = false;

  /// 對稱軸通過的點（畫布座標，null = 畫布正中間）和方向（弧度，π/2 = 垂直線、0 = 水平線）。
  /// 可以在畫布上拖曳圓點移動、拖曳小圓圈旋轉。
  Offset? symmetryCenter;
  double symmetryAngle = math.pi / 2;

  void setSymmetryAxis({Offset? center, double? angle}) {
    if (center != null) symmetryCenter = center;
    if (angle != null) symmetryAngle = angle;
    notifyListeners();
  }

  void resetSymmetryAxis({double angle = math.pi / 2}) {
    symmetryCenter = null;
    symmetryAngle = angle;
    notifyListeners();
  }

  /// 切回畫筆（不是橡皮擦）。
  void useBrush() => selectBrush(_lastDrawBrush);

  /// 切到橡皮擦。
  void useEraser() => selectBrush(_lastEraser);

  /// 油漆桶：顏色容許差異、範圍往外擴幾像素、要不要參照所有圖層。
  double bucketTolerance = 0.1;
  int bucketExpand = 2;
  bool bucketAllLayers = true;

  /// 漸層：false = 前景色到透明，true = 圓形。
  bool gradientRadial = false;

  /// 液化：模式、強度（筆的大小就是液化的範圍）。
  LiquifyMode liquifyMode = LiquifyMode.push;
  double liquifyStrength = 0.5;

  void setLiquify({LiquifyMode? mode, double? strength}) {
    liquifyMode = mode ?? liquifyMode;
    liquifyStrength = strength ?? liquifyStrength;
    notifyListeners();
  }

  ActiveBrush _brush = ActiveBrush.preset(defaultBrush);
  ActiveBrush _lastDrawBrush = ActiveBrush.preset(defaultBrush);
  ActiveBrush _lastEraser = ActiveBrush.preset(builtinBrushes.firstWhere((b) => b.eraser));
  final Map<String, (double, double)> _sizeMemory = {};

  double size = defaultBrush.defaultSize;
  double opacity = 1;
  double streamline = defaultBrush.streamline;
  Color color = const Color(0xFF1B1B1F);
  final List<Color> recentColors = [];

  /// 壓力曲線：<1 比較容易變粗，>1 要比較用力。
  double pressureGamma = 1.0;

  /// 吸管模式：下一次點畫布會吸顏色。
  bool eyedropper = false;

  ActiveBrush get brush => _brush;
  bool get erasing => _brush.eraser;

  void setMode(ToolMode m) {
    mode = m;
    eyedropper = false;
    notifyListeners();
  }

  void setSymmetry(bool on) {
    symmetry = on;
    notifyListeners();
  }

  void setBucket({double? tolerance, int? expand, bool? allLayers}) {
    bucketTolerance = tolerance ?? bucketTolerance;
    bucketExpand = expand ?? bucketExpand;
    bucketAllLayers = allLayers ?? bucketAllLayers;
    notifyListeners();
  }

  void setGradientRadial(bool on) {
    gradientRadial = on;
    notifyListeners();
  }

  static const minSize = 0.1, maxSize = 400.0;

  /// 大小加減一格：5 以下一次 0.1，越大一次加越多。
  void stepSize(int dir) {
    // 往下減時用減完那一側的格子（例如 5 → 4.9、20 → 19）。
    final s0 = dir < 0 ? size - 1e-9 : size;
    final step = s0 < 5
        ? 0.1
        : s0 < 20
            ? 1.0
            : s0 < 60
                ? 2.0
                : s0 < 150
                    ? 5.0
                    : 10.0;
    final v = ((size + dir * step) / step).round() * step;
    // 0.1 的倍數用整數算，避免 2.3000000004 這種小數。
    setSize(((v * 10).round() / 10).clamp(minSize, maxSize));
  }

  /// 不透明度加減 5%。
  void stepOpacity(int dir) {
    final v = ((opacity * 100 + dir * 5) / 5).round() * 5 / 100;
    setOpacity(v.clamp(0.05, 1.0));
  }

  void selectBrush(ActiveBrush b) {
    mode = ToolMode.brush;
    _sizeMemory[_brush.key] = (size, opacity);
    _brush = b;
    if (b.eraser) {
      _lastEraser = b;
    } else {
      _lastDrawBrush = b;
    }
    final mem = _sizeMemory[b.key];
    size = mem?.$1 ?? b.defaultSize;
    opacity = mem?.$2 ?? b.defaultOpacity;
    streamline = b.streamline;
    notifyListeners();
  }

  void toggleEraser() =>
      selectBrush(erasing && mode == ToolMode.brush ? _lastDrawBrush : _lastEraser);

  void setSize(double v) {
    size = v;
    notifyListeners();
  }

  void setOpacity(double v) {
    opacity = v;
    notifyListeners();
  }

  void setStreamline(double v) {
    streamline = v;
    notifyListeners();
  }

  void setPressureGamma(double v) {
    pressureGamma = v;
    notifyListeners();
  }

  void setColor(Color c, {bool remember = true}) {
    color = c;
    if (remember) {
      recentColors.remove(c);
      recentColors.insert(0, c);
      if (recentColors.length > 12) recentColors.removeLast();
    }
    if (erasing && mode == ToolMode.brush) selectBrush(_lastDrawBrush);
    notifyListeners();
  }

  void setEyedropper(bool on) {
    eyedropper = on;
    notifyListeners();
  }
}

class _LayerCache {
  List<String> ids = const [];
  ui.Image? image;

  /// 有操作因為筆刷圖還沒下載好而跳過，筆刷到了要重畫。
  bool missing = false;
}

/// 一筆正在畫的筆畫。
class _Active {
  final StrokeOp meta;
  final DabGenerator gen;

  /// 已經算好的印子位置，每一格畫面只補新的（不用整筆重算）。
  final atlas = AtlasCache();

  _Active(this.meta)
      : gen = DabGenerator(params: meta.brush, baseSize: meta.size, seed: meta.seed);
}

class _Liquify {
  final String layerId;
  final LiquifyMesh mesh;
  final double radius;
  final double strength;
  final LiquifyMode mode;
  final List<PaintPoint> points = [];

  _Liquify({
    required this.layerId,
    required this.mesh,
    required this.radius,
    required this.strength,
    required this.mode,
  });
}

/// 濾鏡預覽（還沒套用）。
class FilterPreview {
  final String layerId;
  final FilterSpec spec;

  const FilterPreview(this.layerId, this.spec);
}

class _Tick extends ChangeNotifier {
  void tick() => notifyListeners();
}

class PaintDocument extends ChangeNotifier {
  final PaintSync sync;

  /// 畫筆移動時只通知這個（只重畫畫布），不通知整個文件，
  /// 不然工具列、滑桿每一點都要重建，會卡。
  final _strokeTick = _Tick();
  Listenable get strokeChanges => _strokeTick;

  void _tickStroke() => _strokeTick.tick();

  // ---- 畫面加速：目前圖層以下、以上各合成一張圖 ----
  // 畫的時候每一格畫面只要畫：下面一張、目前圖層、正在畫的筆畫、上面一張。
  // 不然每一格都要把每個大圖層重畫一次，圖層一多就會卡。
  ui.Image? _flatBelow;
  ui.Image? _flatAbove;
  int _flatIndex = -1;
  bool _flatDirty = true;

  void _markFlatDirty() => _flatDirty = true;

  /// 目前圖層可以單獨拿出來畫嗎（剪裁相關、上面有特殊混合模式的圖層時不行）。
  int? get _flatSplit {
    final i = layers.indexWhere((l) => l.id == currentLayerId);
    if (i < 0) return null;
    if (layers[i].clip) return null;
    if (i + 1 < layers.length && layers[i + 1].clip) return null;
    for (var k = i + 1; k < layers.length; k++) {
      final l = layers[k];
      if (l.visible && !l.clip && l.blend != LayerBlend.normal) return null;
    }
    return i;
  }

  void _buildFlats(int i) {
    _flatBelow?.dispose();
    _flatAbove?.dispose();
    var rec = ui.PictureRecorder();
    var c = Canvas(rec, rect)..drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
    _paintLayers(c, FilterQuality.medium, includeActive: false, end: i);
    var pic = rec.endRecording();
    _flatBelow = pic.toImageSync(width, height);
    pic.dispose();
    if (i + 1 < layers.length) {
      rec = ui.PictureRecorder();
      c = Canvas(rec, rect);
      _paintLayers(c, FilterQuality.medium, includeActive: false, start: i + 1);
      pic = rec.endRecording();
      _flatAbove = pic.toImageSync(width, height);
      pic.dispose();
    } else {
      _flatAbove = null;
    }
    _flatIndex = i;
    _flatDirty = false;
  }

  /// 畫布元件用的快速畫法（結果跟 [paint] 一樣）。
  void paintFast(Canvas canvas, {FilterQuality quality = FilterQuality.medium}) {
    final i = _flatSplit;
    if (i == null) {
      paint(canvas, quality: quality);
      return;
    }
    if (_flatDirty || _flatIndex != i || _flatBelow == null) _buildFlats(i);
    final p = Paint()..filterQuality = quality;
    canvas.drawImage(_flatBelow!, Offset.zero, p);
    final cur = layers[i];
    if (cur.visible) {
      canvas.save();
      canvas.clipRect(rect);
      final actives = <String, List<_Active>>{cur.id: _local};
      _paintLayer(canvas, cur, quality, actives, cur.blend.blendMode);
      canvas.restore();
    }
    final above = _flatAbove;
    if (above != null) canvas.drawImage(above, Offset.zero, p);
  }
  final int width;
  final int height;

  /// 沒有畫畫權限（訪客、被禁畫、白板鎖定）時是 false。
  bool canDraw;

  /// 圖層上限（畫布越大越少，手機記憶體才夠）。
  final int maxLayers;

  /// 我開始畫東西時呼叫（用來顯示「誰正在畫」）。
  final VoidCallback? onActivity;

  PaintDocument({
    required this.sync,
    this.width = kCanvasWidth,
    this.height = kCanvasHeight,
    this.canDraw = true,
    this.maxLayers = 20,
    this.onActivity,
  });

  Rect get rect => Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble());

  static const _uuid = Uuid();
  static String newId() => _uuid.v4().replaceAll('-', '');

  final List<StreamSubscription<Object?>> _subs = [];
  bool _disposed = false;

  /// 由下到上。
  List<LayerInfo> layers = const [];
  bool layersLoaded = false;
  bool opsLoaded = false;

  /// 我目前畫在哪一層（每個人自己選）。
  String? currentLayerId;

  /// 我鎖定透明度的圖層。
  final Set<String> alphaLocked = {};

  /// 選取範圍（自己的，不同步）。有的時候畫筆、填色都只會畫在範圍裡。
  ClipRegion? selection;

  final Map<String, _LayerCache> _cache = {};
  final Map<String, ui.Image> _textures = {};

  /// 匯入的圖片（網址 → 解碼後的圖）。
  final Map<String, ui.Image> _images = {};
  final Set<String> _loadingImages = {};

  /// 移動變形中（還沒按確定）。
  TransformSpec? movePreview;
  String? _moveLayerId;
  ClipRegion? _moveClip;
  bool get isMoving => movePreview != null;

  /// 液化拖曳中。
  _Liquify? _liq;
  final Map<String, BrushDoc> _groupBrushes = {};

  // ---- 操作清單 ----
  /// 群組裡已經存好的操作（依順序）。
  List<PaintOp> _synced = const [];
  Set<String> _syncedIds = const {};

  /// 按了儲存、正在送出的操作（資料庫回來之前先照樣顯示）。
  final Map<String, PaintOp> _inFlight = {};

  /// 還沒儲存的操作，只有自己看得到。
  final List<PaintOp> _pending = [];

  /// 已經存好、但被我復原掉的操作。儲存時會從資料庫刪掉。
  final Set<String> _hidden = {};
  final Set<String> _removalsSent = {};

  /// 現在畫面上的全部操作（依順序）。
  List<PaintOp> _effective = const [];
  Set<String> _effectiveIds = const {};

  /// 正在畫的筆畫；開對稱尺規時有兩筆。
  List<_Active> _local = const [];

  /// 每一格是一次動作（對稱尺規一次會有兩筆）。
  final List<List<PaintOp>> _undo = [];
  final List<List<PaintOp>> _redo = [];

  bool _saving = false;

  FilterPreview? _preview;
  FilterPreview? get preview => _preview;

  List<BrushDoc> get groupBrushes => _groupBrushes.values.toList();
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get isDrawing => _local.isNotEmpty;
  bool get isSaving => _saving;

  /// 有還沒儲存的變更。
  bool get hasUnsaved => _pending.isNotEmpty || _hidden.any((id) => !_removalsSent.contains(id));

  /// 還沒儲存的動作數（給畫面顯示）。
  int get unsavedCount =>
      _pending.length + _hidden.where((id) => !_removalsSent.contains(id)).length;

  LayerInfo? get currentLayer {
    for (final l in layers) {
      if (l.id == currentLayerId) return l;
    }
    return null;
  }

  ui.Image? layerImage(String id) => _cache[id]?.image;

  /// 讀取失敗的原因（例如資料庫權限不夠），畫面上會顯示，不會一直轉圈。
  String? loadError;

  void attach() {
    _subs
      ..add(sync.layers.listen(_onLayers, onError: _onError))
      ..add(sync.ops.listen(_onOps, onError: _onError))
      ..add(sync.brushes.listen(_onBrushes, onError: (_) {}));
  }

  void _onError(Object e) {
    final text = e.toString();
    loadError = text.contains('permission-denied') || text.contains('PERMISSION_DENIED')
        ? '沒有權限讀取白板。\n資料庫規則（firestore.rules）可能還沒更新到 Firebase。'
        : '白板載入失敗：$text';
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subs) {
      s.cancel();
    }
    for (final c in _cache.values) {
      c.image?.dispose();
    }
    for (final t in _textures.values) {
      t.dispose();
    }
    for (final i in _images.values) {
      i.dispose();
    }
    _strokeTick.dispose();
    _flatBelow?.dispose();
    _flatAbove?.dispose();
    sync.dispose();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // ---- 收到同步資料 ---------------------------------------------------------

  void _onLayers(List<LayerInfo> list) {
    _markFlatDirty();
    layers = [...list]..sort((a, b) {
        final c = a.order.compareTo(b.order);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    final first = !layersLoaded;
    layersLoaded = true;
    if (layers.isEmpty) {
      if (first && canDraw) {
        // 固定 id，兩個人同時打開也只會有一個「圖層 1」。
        sync.upsertLayer(LayerInfo(id: 'base', name: '圖層 1', order: 0, createdBy: sync.userId));
      }
    } else if (currentLayer == null) {
      currentLayerId = layers.last.id;
    }
    // 圖層被刪掉了，還沒儲存的東西也一起丟掉。
    final ids = {for (final l in layers) l.id};
    if (_pending.any((op) => !ids.contains(op.layerId)) && layers.isNotEmpty) {
      _pending.removeWhere((op) => !ids.contains(op.layerId));
      _refresh();
    }
    _notify();
  }

  void _onOps(List<PaintOp> list) {
    _synced = [...list]..sort(PaintOp.compare);
    _syncedIds = {for (final op in _synced) op.id};
    opsLoaded = true;
    _inFlight.removeWhere((id, _) => _syncedIds.contains(id));
    // 已經從資料庫刪掉的，就不用再記得要刪。
    _hidden.removeWhere((id) => !_syncedIds.contains(id) && !_inFlight.containsKey(id));
    _removalsSent.removeWhere((id) => !_syncedIds.contains(id));
    _refresh();
    _notify();
  }

  /// 重新算畫面上的操作，並更新每個圖層的快取圖。
  void _refresh() {
    final out = <PaintOp>[];
    final seen = <String>{};
    for (final op in [..._synced, ..._inFlight.values]) {
      if (_hidden.contains(op.id) || !seen.add(op.id)) continue;
      out.add(op);
    }
    for (final op in _pending) {
      if (seen.add(op.id)) out.add(op);
    }
    _effective = out;
    _effectiveIds = seen;

    final byLayer = <String, List<PaintOp>>{};
    for (final op in out) {
      (byLayer[op.layerId] ??= []).add(op);
    }
    for (final id in {...byLayer.keys, ..._cache.keys}) {
      final next = byLayer[id] ?? const <PaintOp>[];
      final cache = _cache[id] ??= _LayerCache();
      if (!cache.missing && _isPrefix(cache.ids, next)) {
        final extra = next.sublist(cache.ids.length);
        if (extra.isEmpty) continue;
        if (id != currentLayerId) _markFlatDirty();
        _setImage(cache, _bake(extra, base: cache.image, cache: cache));
      } else {
        cache.missing = false;
        _setImage(cache, _bake(next, cache: cache));
        if (id != currentLayerId) _markFlatDirty();
      }
      cache.ids = [for (final op in next) op.id];
    }
    // 房主刪掉了我的筆畫，就不能再復原它。
    _undo.removeWhere((entry) => !entry.any((op) => seen.contains(op.id)));
  }

  void _setImage(_LayerCache cache, ui.Image? image) {
    final old = cache.image;
    cache.image = image;
    if (old != null && !identical(old, image)) old.dispose();
  }

  static bool _isPrefix(List<String> ids, List<PaintOp> ops) {
    if (ids.length > ops.length) return false;
    for (var i = 0; i < ids.length; i++) {
      if (ids[i] != ops[i].id) return false;
    }
    return true;
  }

  Future<void> _onBrushes(List<BrushDoc> list) async {
    var added = false;
    for (final b in list) {
      if (_groupBrushes.containsKey(b.id)) continue;
      _groupBrushes[b.id] = b;
      await _decodeBrush(b);
      added = true;
    }
    if (_disposed) return;
    if (added) _rebuildMissing();
    _notify();
  }

  Future<void> _decodeBrush(BrushDoc b) async {
    try {
      _textures[b.tipId] ??= await _decode(b.tipPng);
      final grain = b.grainPng;
      if (grain != null) _textures[b.grainId] ??= await _decode(grain);
    } catch (_) {
      // 壞掉的筆刷圖：用到它的筆畫會被跳過。
    }
  }

  static Future<ui.Image> _decode(Uint8List png) async {
    final codec = await ui.instantiateImageCodec(png);
    final frame = await codec.getNextFrame();
    codec.dispose();
    return frame.image;
  }

  void _rebuildMissing() {
    _markFlatDirty();
    for (final entry in _cache.entries) {
      if (!entry.value.missing) continue;
      final ops = _effective.where((o) => o.layerId == entry.key).toList();
      entry.value.missing = false;
      _setImage(entry.value, _bake(ops, cache: entry.value));
    }
  }

  // ---- 重播 -----------------------------------------------------------------

  /// 筆尖或紋理圖。群組筆刷還沒下載好時回傳 null。
  ui.Image? _textureOrNull(String? id) {
    if (id == null) return null;
    final hit = _textures[id];
    if (hit != null) return hit;
    final built = buildBuiltinTexture(id);
    if (built != null) _textures[id] = built;
    return built;
  }

  /// 依筆的大小挑筆尖圖：筆很小時用先縮好的小張筆尖。
  /// 一次把 128 像素的筆尖縮成 10 像素，邊緣會一閃一閃像顆粒；先用高品質縮小就會平滑。
  /// 只看筆的大小決定，所以每支手機挑到的一樣。
  ui.Image? _tipFor(String id, double size) {
    final base = _textureOrNull(id);
    if (base == null) return null;
    final longest = math.max(base.width, base.height);
    var target = longest;
    while (target ~/ 2 >= size * 2 && target > 8) {
      target ~/= 2;
    }
    if (target == longest) return base;
    final key = '$id@$target';
    final hit = _textures[key];
    if (hit != null) return hit;
    final w = math.max(1, (base.width * target / longest).round());
    final h = math.max(1, (base.height * target / longest).round());
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      base,
      Rect.fromLTWH(0, 0, base.width.toDouble(), base.height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    final pic = recorder.endRecording();
    final img = pic.toImageSync(w, h);
    pic.dispose();
    return _textures[key] = img;
  }

  StrokeRenderable? _renderable(StrokeOp meta, DabList dabs) {
    final tip = _tipFor(meta.brush.tip, meta.size);
    if (tip == null) return null;
    ui.Image? grain;
    if (meta.brush.grain != null) {
      grain = _textureOrNull(meta.brush.grain);
      if (grain == null) return null;
    }
    return StrokeRenderable(
      dabs: dabs,
      tip: tip,
      grain: grain,
      grainScale: meta.brush.grainScale,
      color: Color(meta.color),
      opacity: meta.opacity,
      eraser: meta.eraser,
      alphaLock: meta.alphaLock,
    );
  }

  void _drawStrokeClipped(Canvas canvas, StrokeOp meta, StrokeRenderable r, [AtlasCache? cache]) {
    final clip = meta.clip;
    if (clip == null) {
      drawStroke(canvas, r, rect, cache: cache);
      return;
    }
    canvas.save();
    clipToRegion(canvas, clip, rect);
    drawStroke(canvas, r, rect, cache: cache);
    canvas.restore();
  }

  /// 把一串操作畫成圖層圖片（接在 base 後面）。全部都是空的就回傳 null。
  ui.Image? _bake(List<PaintOp> ops, {ui.Image? base, required _LayerCache cache}) {
    var recorder = ui.PictureRecorder();
    var canvas = Canvas(recorder, rect);
    var empty = base == null;
    if (base != null) canvas.drawImage(base, Offset.zero, Paint());
    final temps = <ui.Image>[];

    for (final op in ops) {
      switch (op) {
        case StrokeOp():
          final gen = DabGenerator(params: op.brush, baseSize: op.size, seed: op.seed)
            ..addAll(op.points)
            ..finish();
          final r = _renderable(op, gen.dabs);
          if (r == null) {
            cache.missing = true;
            continue;
          }
          _drawStrokeClipped(canvas, op, r);
          empty = false;
        case FillOp():
          if (op.eraser && empty) continue;
          drawFill(canvas, op, rect);
          empty = false;
        case ClearOp():
          recorder.endRecording().dispose();
          recorder = ui.PictureRecorder();
          canvas = Canvas(recorder, rect);
          empty = true;
        case FilterOp():
          if (empty) continue;
          final pic = recorder.endRecording();
          final img = pic.toImageSync(width, height);
          pic.dispose();
          temps.add(img);
          recorder = ui.PictureRecorder();
          canvas = Canvas(recorder, rect)..drawImage(img, Offset.zero, filterPaint(op.filter));
        case TransformOp():
          if (empty) continue;
          final pic = recorder.endRecording();
          final img = pic.toImageSync(width, height);
          pic.dispose();
          temps.add(img);
          recorder = ui.PictureRecorder();
          canvas = Canvas(recorder, rect);
          drawTransformed(canvas, img, op.spec, op.clip, rect);
        case LiquifyOp():
          if (empty) continue;
          final pic = recorder.endRecording();
          final img = pic.toImageSync(width, height);
          pic.dispose();
          temps.add(img);
          recorder = ui.PictureRecorder();
          canvas = Canvas(recorder, rect);
          LiquifyMesh(width, height)
            ..apply(op.points, op.radius, op.strength, op.mode)
            ..draw(canvas, img);
        case ImageOp():
          final img = _images[op.url];
          if (img == null) {
            cache.missing = true;
            _loadImage(op.url);
            continue;
          }
          canvas.drawImageRect(
            img,
            Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
            Rect.fromLTWH(op.x, op.y, op.w, op.h),
            Paint()..filterQuality = FilterQuality.high,
          );
          empty = false;
      }
    }
    final pic = recorder.endRecording();
    final result = empty ? null : pic.toImageSync(width, height);
    pic.dispose();
    for (final t in temps) {
      t.dispose();
    }
    if (identical(result, base)) return base;
    return result;
  }

  // ---- 畫面 -----------------------------------------------------------------

  /// 在畫布座標裡畫整張圖（紙＋所有圖層＋正在畫的筆畫）。
  void paint(Canvas canvas, {FilterQuality quality = FilterQuality.medium}) {
    canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
    canvas.save();
    canvas.clipRect(rect);
    _paintLayers(canvas, quality, includeActive: true);
    canvas.restore();
  }

  void _paintLayers(
    Canvas canvas,
    FilterQuality quality, {
    required bool includeActive,
    int start = 0,
    int? end,
  }) {
    final stop = end ?? layers.length;
    final actives = <String, List<_Active>>{};
    if (includeActive) {
      for (final a in _local) {
        (actives[a.meta.layerId] ??= []).add(a);
      }
    }
    var i = start;
    while (i < stop) {
      final base = layers[i];
      // 上面勾了「下一圖層剪裁」的圖層，都剪裁到這一層。
      var j = i + 1;
      final clipped = <LayerInfo>[];
      while (j < layers.length && layers[j].clip) {
        clipped.add(layers[j]);
        j++;
      }
      i = j;
      if (!base.visible) continue;
      final shown = clipped.where((l) => l.visible).toList();
      if (shown.isEmpty) {
        _paintLayer(canvas, base, quality, actives, base.blend.blendMode);
        continue;
      }
      canvas.saveLayer(rect, Paint()..blendMode = base.blend.blendMode);
      _paintLayer(canvas, base, quality, actives, BlendMode.srcOver);
      final baseImage = _cache[base.id]?.image;
      for (final c in shown) {
        canvas.saveLayer(rect, Paint()..blendMode = c.blend.blendMode);
        _paintLayer(canvas, c, quality, actives, BlendMode.srcOver);
        // 只留下底下圖層有顏色的地方。
        if (baseImage != null) {
          canvas.drawImage(baseImage, Offset.zero, Paint()..blendMode = BlendMode.dstIn);
        } else {
          canvas.drawPaint(Paint()..blendMode = BlendMode.clear);
        }
        canvas.restore();
      }
      canvas.restore();
    }
  }

  void _paintLayer(
    Canvas canvas,
    LayerInfo layer,
    FilterQuality quality,
    Map<String, List<_Active>> actives,
    BlendMode blend,
  ) {
    final image = _cache[layer.id]?.image;
    final list = actives[layer.id] ?? const <_Active>[];
    final preview = _preview?.layerId == layer.id ? _preview : null;
    if (image == null && list.isEmpty) return;

    final layerPaint = Paint()
      ..color = Color.fromRGBO(0, 0, 0, layer.opacity)
      ..blendMode = blend
      ..filterQuality = quality;

    // 移動變形、液化的預覽：畫面上先照變形後的樣子畫，按確定（或放開）才真的寫進去。
    final move = movePreview;
    final liq = _liq;
    if (image != null && move != null && _moveLayerId == layer.id) {
      canvas.saveLayer(rect, layerPaint);
      drawTransformed(canvas, image, move, _moveClip, rect);
      canvas.restore();
      return;
    }
    if (image != null && liq != null && liq.layerId == layer.id) {
      canvas.saveLayer(rect, layerPaint);
      liq.mesh.draw(canvas, image);
      canvas.restore();
      return;
    }

    if (list.isEmpty && preview == null) {
      canvas.drawImage(image!, Offset.zero, layerPaint);
      return;
    }
    // 一般圖層（正常、100%、沒有預覽）上用一般筆畫：直接畫，不用再開一張整頁大的暫存圖。
    final simple = preview == null &&
        blend == BlendMode.srcOver &&
        layer.opacity >= 1 &&
        list.every((a) => !a.meta.eraser && !a.meta.alphaLock);
    if (simple) {
      if (image != null) canvas.drawImage(image, Offset.zero, layerPaint);
      for (final a in list) {
        final r = _renderable(a.meta, a.gen.dabs);
        if (r != null) _drawStrokeClipped(canvas, a.meta, r, a.atlas);
      }
      return;
    }
    canvas.saveLayer(rect, layerPaint);
    if (image != null) {
      canvas.drawImage(
        image,
        Offset.zero,
        preview != null ? filterPaint(preview.spec) : (Paint()..filterQuality = quality),
      );
    }
    for (final a in list) {
      final r = _renderable(a.meta, a.gen.dabs);
      if (r != null) _drawStrokeClipped(canvas, a.meta, r, a.atlas);
    }
    canvas.restore();
  }

  /// 輸出成 PNG（含白底）。
  Future<Uint8List> exportPng({double scale = 1}) async {
    final w = (width * scale).round(), h = (height * scale).round();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..scale(scale);
    canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
    _paintLayers(canvas, FilterQuality.high, includeActive: false);
    final pic = recorder.endRecording();
    final image = await pic.toImage(w, h);
    pic.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  }

  /// 吸管：讀畫布某一點合成後的顏色。
  Future<Color> pickColor(Offset p) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)..translate(-p.dx.floorToDouble(), -p.dy.floorToDouble());
    canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
    _paintLayers(canvas, FilterQuality.none, includeActive: false);
    final pic = recorder.endRecording();
    final image = await pic.toImage(1, 1);
    pic.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    image.dispose();
    final b = data!.buffer.asUint8List();
    return Color.fromARGB(255, b[0], b[1], b[2]);
  }

  // ---- 我自己畫 --------------------------------------------------------------

  /// 目前圖層可以畫嗎（沒選圖層、隱藏、被房主鎖定都不行）。
  LayerInfo? get _drawableLayer {
    final layer = currentLayer;
    if (!canDraw || layer == null || !layer.visible) return null;
    return layer;
  }

  int get _now => DateTime.now().millisecondsSinceEpoch;

  // 這一筆的對稱軸（開始畫的時候決定，畫到一半移動尺規也不會影響這一筆）。
  Offset _mirrorC = Offset.zero;
  Offset _mirrorD = const Offset(0, 1);

  /// 把點對稱到軸的另一邊。
  PaintPoint _mirror(PaintPoint p) {
    final vx = p.x - _mirrorC.dx, vy = p.y - _mirrorC.dy;
    final dot = vx * _mirrorD.dx + vy * _mirrorD.dy;
    return PaintPoint(
      _mirrorC.dx + 2 * dot * _mirrorD.dx - vx,
      _mirrorC.dy + 2 * dot * _mirrorD.dy - vy,
      p.p,
    );
  }

  /// 開始一筆。這層不能畫時回傳 false。
  bool beginStroke(PaintPoint first, PaintTools tools) {
    final layer = _drawableLayer;
    if (layer == null) return false;
    StrokeOp meta(BrushParams brush) => StrokeOp(
          id: newId(),
          userId: sync.userId,
          layerId: layer.id,
          clientTs: _now,
          brush: brush,
          color: tools.color.toARGB32(),
          size: tools.size,
          opacity: tools.opacity,
          eraser: tools.brush.eraser,
          alphaLock: alphaLocked.contains(layer.id),
          seed: math.Random().nextInt(0x7fffffff),
          points: const [],
          clip: selection,
        );
    final params = tools.brush.params;
    _mirrorC = tools.symmetryCenter ?? Offset(width / 2, height / 2);
    _mirrorD = Offset(math.cos(tools.symmetryAngle), math.sin(tools.symmetryAngle));
    _local = [
      _Active(meta(params))..gen.add(first),
      if (tools.symmetry)
        _Active(meta(params.copyWith(
          // 筆尖角度也要對稱：跟著筆畫方向轉的筆反過來，固定角度的筆以軸為鏡子。
          angle: params.followDirection
              ? -params.angle
              : 2 * tools.symmetryAngle * 180 / math.pi - params.angle,
        )))..gen.add(_mirror(first)),
    ];
    onActivity?.call();
    _notify();
    return true;
  }

  void extendStroke(List<PaintPoint> points) {
    if (_local.isEmpty || points.isEmpty) return;
    for (final p in points) {
      for (var k = 0; k < _local.length; k++) {
        _local[k].gen.add(k == 0 ? p : _mirror(p));
      }
      if (_local.first.gen.points.length >= kMaxStrokePoints) {
        // 太長了：先收下這一段，從最後一點接著畫。
        final lasts = [for (final a in _local) a.gen.points.last];
        final metas = [for (final a in _local) a.meta];
        _commitLocal();
        _notify();
        _local = [
          for (var k = 0; k < metas.length; k++)
            _Active(metas[k].withPoints(const []).withNewIdentity())..gen.add(lasts[k]),
        ];
      }
    }
    _tickStroke();
  }

  void endStroke() {
    if (_local.isEmpty) return;
    _commitLocal();
    _notify();
  }

  /// 取消（例如第二根手指放下，代表要縮放而不是畫）。
  void cancelStroke() {
    if (_local.isEmpty) return;
    _local = const [];
    _notify();
  }

  void _commitLocal() {
    final ops = <PaintOp>[];
    for (final a in _local) {
      a.gen.finish();
      ops.add(a.meta.withPoints(List.of(a.gen.points)));
    }
    _local = const [];
    _record(ops);
  }

  void _record(List<PaintOp> ops) {
    if (ops.isEmpty) return;
    onActivity?.call();
    _undo.add(ops);
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
    _pending.addAll(ops);
    _refresh();
  }

  // ---- 儲存 -----------------------------------------------------------------

  /// 把還沒儲存的變更一次送給群組。失敗回傳 false（變更會留著，可以再按一次）。
  Future<bool> save() async {
    if (_saving) return false;
    final now = _now;
    // 用儲存的時間排序，存進去的東西會疊在別人已經存好的上面，跟自己畫面上一樣。
    final add = [for (var i = 0; i < _pending.length; i++) _pending[i].withClientTs(now + i)];
    final remove = _hidden.where((id) => !_removalsSent.contains(id)).toList();
    if (add.isEmpty && remove.isEmpty) return true;
    _saving = true;
    _pending.clear();
    for (final op in add) {
      _inFlight[op.id] = op;
    }
    _removalsSent.addAll(remove);
    _replaceInHistory(add);
    _refresh();
    _notify();
    try {
      await sync.commit(add: add, remove: remove);
      return true;
    } catch (_) {
      for (final op in add) {
        _inFlight.remove(op.id);
      }
      _pending.insertAll(0, add);
      _removalsSent.removeAll(remove);
      if (!_disposed) _refresh();
      return false;
    } finally {
      _saving = false;
      _notify();
    }
  }

  void _replaceInHistory(List<PaintOp> ops) {
    final byId = {for (final op in ops) op.id: op};
    for (final stack in [_undo, _redo]) {
      for (final entry in stack) {
        for (var i = 0; i < entry.length; i++) {
          entry[i] = byId[entry[i].id] ?? entry[i];
        }
      }
    }
  }

  // ---- 復原 -----------------------------------------------------------------

  void undo() {
    if (_undo.isEmpty || isDrawing) return;
    final entry = _undo.removeLast();
    _redo.add(entry);
    for (final op in entry) {
      final idx = _pending.indexWhere((p) => p.id == op.id);
      if (idx >= 0) {
        _pending.removeAt(idx);
      } else {
        _hidden.add(op.id);
      }
    }
    _refresh();
    _notify();
  }

  void redo() {
    if (_redo.isEmpty || isDrawing) return;
    final entry = _redo.removeLast();
    _undo.add(entry);
    for (final op in entry) {
      final stillThere = _syncedIds.contains(op.id) || _inFlight.containsKey(op.id);
      if (_hidden.contains(op.id) && !_removalsSent.contains(op.id) && stillThere) {
        _hidden.remove(op.id);
      } else {
        _hidden.remove(op.id);
        _pending.add(op);
      }
    }
    _refresh();
    _notify();
  }

  // ---- 選取、填色 -------------------------------------------------------------

  /// 太多點的多邊形先簡化（存進資料庫比較小）。
  static List<PaintPoint> simplifyPolygon(List<PaintPoint> pts, {int max = 1000}) {
    final out = <PaintPoint>[];
    for (final p in pts) {
      final q = p.quantized();
      if (out.isEmpty || (out.last.x - q.x).abs() + (out.last.y - q.y).abs() >= 2) out.add(q);
    }
    if (out.length <= max) return out;
    final step = out.length / max;
    return [for (var i = 0; i < max; i++) out[(i * step).floor()]];
  }

  void setSelection(List<PaintPoint>? polygon) {
    if (polygon == null || polygon.length < 3) {
      selection = null;
    } else {
      selection = ClipRegion(simplifyPolygon(polygon));
    }
    _notify();
  }

  void invertSelection() {
    final s = selection;
    if (s == null) return;
    selection = ClipRegion(s.polygon, invert: !s.invert);
    _notify();
  }

  FillOp? _fill(
    PaintTools tools, {
    required FillRegion region,
    bool eraser = false,
    GradientSpec? gradient,
  }) {
    final layer = _drawableLayer;
    if (layer == null) return null;
    final op = FillOp(
      id: newId(),
      userId: sync.userId,
      layerId: layer.id,
      clientTs: _now,
      region: region,
      color: tools.color.toARGB32(),
      opacity: tools.opacity,
      eraser: eraser,
      alphaLock: alphaLocked.contains(layer.id),
      gradient: gradient,
      clip: selection,
    );
    _record([op]);
    _notify();
    return op;
  }

  /// 套索填色／套索擦除。
  bool lassoFill(List<PaintPoint> polygon, PaintTools tools, {bool erase = false}) {
    final pts = simplifyPolygon(polygon, max: 2500);
    if (pts.length < 3) return false;
    return _fill(tools, region: PolygonRegion(pts), eraser: erase) != null;
  }

  /// 填滿選取範圍（沒有選取時填滿整個圖層）。
  bool fillSelection(PaintTools tools) => _fill(tools, region: const WholeLayer()) != null;

  /// 清除選取範圍裡的內容（沒有選取時清除整個圖層）。
  bool eraseSelection(PaintTools tools) =>
      _fill(tools, region: const WholeLayer(), eraser: true) != null;

  /// 漸層：從 [from] 的前景色漸變到 [to] 的透明。
  bool gradientFill(Offset from, Offset to, PaintTools tools) {
    if ((to - from).distance < 2) return false;
    final c = tools.color;
    return _fill(
          tools,
          region: const WholeLayer(),
          gradient: GradientSpec(
            from.dx,
            from.dy,
            to.dx,
            to.dy,
            color2: c.withValues(alpha: 0).toARGB32(),
            radial: tools.gradientRadial,
          ),
        ) !=
        null;
  }

  /// 油漆桶。回傳 null 表示成功，不然是要給使用者看的原因。
  Future<String?> bucketFill(Offset p, PaintTools tools) async {
    final layer = _drawableLayer;
    if (layer == null) return '這個圖層不能畫';
    if (!rect.contains(p)) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, rect);
    if (tools.bucketAllLayers) {
      _paintLayers(canvas, FilterQuality.none, includeActive: false);
    } else {
      final img = _cache[layer.id]?.image;
      if (img != null) canvas.drawImage(img, Offset.zero, Paint());
    }
    final pic = recorder.endRecording();
    final image = await pic.toImage(width, height);
    pic.dispose();
    final data = await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
    image.dispose();
    if (data == null || _disposed) return '讀不到畫面';
    final mask = await compute(
      floodFill,
      FloodRequest(
        rgba: data.buffer.asUint8List(),
        width: width,
        height: height,
        x: p.dx.floor(),
        y: p.dy.floor(),
        tolerance: tools.bucketTolerance,
        expand: tools.bucketExpand,
      ),
    );
    if (mask == null || mask.rectCount == 0 || _disposed) return null;
    if (mask.encode().length > 700 * 1024) return '這塊範圍太複雜了，請先用套索圈起來再填';
    _fill(tools, region: mask);
    return null;
  }

  // ---- 移動變形 -------------------------------------------------------------

  /// 開始移動目前圖層（有選取範圍時只移動範圍裡的東西）。
  bool startMove() {
    final layer = _drawableLayer;
    if (layer == null || _cache[layer.id]?.image == null) return false;
    var cx = width / 2.0, cy = height / 2.0;
    final sel = selection;
    if (sel != null && !sel.invert) {
      var l = double.infinity, t = double.infinity, r = -double.infinity, b = -double.infinity;
      for (final p in sel.polygon) {
        l = math.min(l, p.x);
        t = math.min(t, p.y);
        r = math.max(r, p.x);
        b = math.max(b, p.y);
      }
      cx = (l + r) / 2;
      cy = (t + b) / 2;
    }
    _moveLayerId = layer.id;
    _moveClip = selection;
    movePreview = TransformSpec(cx: cx, cy: cy);
    _notify();
    return true;
  }

  void updateMove(TransformSpec t) {
    if (movePreview == null) return;
    movePreview = t;
    _tickStroke();
    _notify();
  }

  /// 確定移動。
  void commitMove() {
    final t = movePreview, layerId = _moveLayerId;
    movePreview = null;
    _moveLayerId = null;
    if (t != null && layerId != null && !t.isIdentity) {
      _record([
        TransformOp(
          id: newId(),
          userId: sync.userId,
          layerId: layerId,
          clientTs: _now,
          spec: t,
          clip: _moveClip,
        ),
      ]);
      // 選取範圍跟著一起移過去。
      final sel = _moveClip;
      if (sel != null) selection = ClipRegion([for (final p in sel.polygon) t.apply(p)], invert: sel.invert);
    }
    _moveClip = null;
    _notify();
  }

  void cancelMove() {
    movePreview = null;
    _moveLayerId = null;
    _moveClip = null;
    _notify();
  }

  // ---- 液化 -----------------------------------------------------------------

  bool beginLiquify(PaintPoint p, PaintTools tools) {
    final layer = _drawableLayer;
    if (layer == null || _cache[layer.id]?.image == null) return false;
    _liq = _Liquify(
      layerId: layer.id,
      mesh: LiquifyMesh(width, height),
      radius: tools.size.clamp(4, 600).toDouble(),
      strength: tools.liquifyStrength,
      mode: tools.liquifyMode,
    )..points.add(p.quantized());
    _liq!.mesh.apply(_liq!.points, _liq!.radius, _liq!.strength, _liq!.mode);
    onActivity?.call();
    _notify();
    return true;
  }

  void extendLiquify(List<PaintPoint> pts) {
    final l = _liq;
    if (l == null) return;
    for (final p in pts) {
      if (l.points.length >= kMaxStrokePoints) break;
      final q = p.quantized();
      if (q == l.points.last) continue;
      l.points.add(q);
      l.mesh.apply(l.points, l.radius, l.strength, l.mode, from: l.points.length - 1);
    }
    _tickStroke();
  }

  void endLiquify() {
    final l = _liq;
    if (l == null) return;
    _liq = null;
    _record([
      LiquifyOp(
        id: newId(),
        userId: sync.userId,
        layerId: l.layerId,
        clientTs: _now,
        points: l.points,
        radius: l.radius,
        strength: l.strength,
        mode: l.mode,
      ),
    ]);
    _notify();
  }

  void cancelLiquify() {
    _liq = null;
    _notify();
  }

  // ---- 匯入圖片 -------------------------------------------------------------

  Future<void> _loadImage(String url) async {
    if (!_loadingImages.add(url)) return;
    try {
      final bytes = await sync.downloadImage(url);
      final img = await _decode(bytes);
      if (_disposed) return;
      _images[url] = img;
      _rebuildMissing();
      _notify();
    } catch (_) {
      // 下載失敗：這張圖先不顯示，下次打開再試。
    } finally {
      _loadingImages.remove(url);
    }
  }

  /// 匯入圖片：放在新圖層，縮到畫布裡放得下，置中。回傳錯誤訊息，成功是 null。
  Future<String?> importImage(Uint8List bytes) async {
    if (!canDraw) return '你現在不能畫畫';
    if (!canAddLayer) return '圖層已經滿了（最多 $maxLayers 個），先刪掉一些再匯入';
    ui.Image src;
    try {
      src = await _decode(bytes);
    } catch (_) {
      return '看不懂這個圖片格式';
    }
    final scale = math.min(1.0, math.min(width * 0.9 / src.width, height * 0.9 / src.height));
    final w = math.max(1, (src.width * scale).round()), h = math.max(1, (src.height * scale).round());
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      src,
      Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
      Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()),
      Paint()..filterQuality = FilterQuality.high,
    );
    src.dispose();
    final pic = recorder.endRecording();
    final img = await pic.toImage(w, h);
    pic.dispose();
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    if (png == null || _disposed) return '圖片處理失敗';
    final String url;
    try {
      url = await sync.uploadImage(newId(), png.buffer.asUint8List());
    } catch (e) {
      img.dispose();
      return '圖片上傳失敗，請檢查網路';
    }
    if (_disposed) return null;
    _images[url] = img;
    addLayer(name: '圖片');
    final layerId = currentLayerId;
    if (layerId == null) return '沒有圖層';
    _record([
      ImageOp(
        id: newId(),
        userId: sync.userId,
        layerId: layerId,
        clientTs: _now,
        url: url,
        x: (width - w) / 2,
        y: (height - h) / 2,
        w: w.toDouble(),
        h: h.toDouble(),
      ),
    ]);
    _notify();
    return null;
  }

  // ---- 圖層、濾鏡 ------------------------------------------------------------

  void selectLayer(String id) {
    currentLayerId = id;
    _markFlatDirty();
    _notify();
  }

  void setAlphaLock(String layerId, bool on) {
    on ? alphaLocked.add(layerId) : alphaLocked.remove(layerId);
    _notify();
  }

  bool get canAddLayer => canDraw && layers.length < maxLayers;

  void addLayer({String? name}) {
    if (!canAddLayer) return;
    final top = layers.isEmpty ? 0.0 : layers.last.order;
    // 加在目前圖層上面。
    final idx = layers.indexWhere((l) => l.id == currentLayerId);
    final double order;
    if (idx < 0 || idx == layers.length - 1) {
      order = top + 1;
    } else {
      order = (layers[idx].order + layers[idx + 1].order) / 2;
    }
    final layer = LayerInfo(
      id: newId(),
      name: name ?? '圖層 ${layers.length + 1}',
      order: order,
      createdBy: sync.userId,
    );
    currentLayerId = layer.id;
    sync.upsertLayer(layer);
    _notify();
  }

  void updateLayer(LayerInfo layer) => sync.upsertLayer(layer);

  void deleteLayer(String id) {
    if (layers.length <= 1) return;
    if (currentLayerId == id) {
      final rest = layers.where((l) => l.id != id).toList();
      currentLayerId = rest.last.id;
    }
    _pending.removeWhere((op) => op.layerId == id);
    sync.deleteLayer(id);
    _refresh();
    _notify();
  }

  /// 把圖層移到由下往上的第 [newIndex] 個位置。
  void moveLayer(String id, int newIndex) {
    final rest = layers.where((l) => l.id != id).toList();
    final layer = layers.firstWhere((l) => l.id == id);
    newIndex = newIndex.clamp(0, rest.length);
    final below = newIndex > 0 ? rest[newIndex - 1].order : null;
    final above = newIndex < rest.length ? rest[newIndex].order : null;
    final double order;
    if (below == null && above == null) {
      order = 0;
    } else if (below == null) {
      order = above! - 1;
    } else if (above == null) {
      order = below + 1;
    } else {
      order = (below + above) / 2;
    }
    // 先在本機排好，畫面不會跳一下。
    layers = [...rest]..insert(newIndex, layer.copyWith(order: order));
    _markFlatDirty();
    sync.upsertLayer(layer.copyWith(order: order));
    _notify();
  }

  void clearLayer(String layerId) {
    _record([
      ClearOp(id: newId(), userId: sync.userId, layerId: layerId, clientTs: _now),
    ]);
    _notify();
  }

  void setPreview(FilterPreview? p) {
    _preview = p;
    _markFlatDirty();
    _notify();
  }

  void applyFilter(String layerId, FilterSpec spec) {
    _preview = null;
    _record([
      FilterOp(id: newId(), userId: sync.userId, layerId: layerId, clientTs: _now, filter: spec),
    ]);
    _notify();
  }

  /// 加入匯入的筆刷：先在本機解碼（馬上能用），再分享給群組。
  Future<BrushDoc> addBrush(BrushDoc brush) async {
    _groupBrushes[brush.id] = brush;
    await _decodeBrush(brush);
    await sync.addBrush(brush);
    _notify();
    return brush;
  }

  /// 筆刷清單裡的預覽：在 [area] 畫一條 S 形、由輕到重再到輕的線。
  void paintBrushPreview(Canvas canvas, Rect area, ActiveBrush brush, Color color) {
    final size = math.min(area.height * 0.42, brush.defaultSize.clamp(4.0, 60.0));
    final gen = DabGenerator(params: brush.params, baseSize: size, seed: 42);
    const n = 40;
    for (var i = 0; i <= n; i++) {
      final t = i / n;
      gen.add(PaintPoint(
        area.left + size / 2 + t * (area.width - size),
        area.center.dy + math.sin(t * math.pi * 2) * (area.height / 2 - size / 2) * 0.7,
        math.sin(t * math.pi),
      ));
    }
    gen.finish();
    final meta = StrokeOp(
      id: '',
      userId: '',
      layerId: '',
      clientTs: 0,
      brush: brush.params,
      color: color.toARGB32(),
      size: size,
      opacity: brush.defaultOpacity,
      eraser: false,
      alphaLock: false,
      seed: 42,
      points: const [],
    );
    final r = _renderable(meta, gen.dabs);
    if (r != null) drawStroke(canvas, r, area);
  }

  @visibleForTesting
  int get appliedOpCount => _effectiveIds.length;
}

extension on StrokeOp {
  StrokeOp withNewIdentity() => StrokeOp(
        id: PaintDocument.newId(),
        userId: userId,
        layerId: layerId,
        clientTs: DateTime.now().millisecondsSinceEpoch,
        brush: brush,
        color: color,
        size: size,
        opacity: opacity,
        eraser: eraser,
        alphaLock: alphaLock,
        seed: math.Random().nextInt(0x7fffffff),
        points: points,
        clip: clip,
      );
}
