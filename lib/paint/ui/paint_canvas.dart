// 畫布元件：處理手指／觸控筆輸入、縮放旋轉、把文件畫出來。
//
// 手勢（跟 Procreate 類似）：
// - 一指（或觸控筆）畫畫；用過觸控筆之後，手指就只用來移動畫布（防手掌誤觸）。
// - 兩指：縮放、旋轉、移動。兩指點一下＝復原，三指點一下＝重做。
// - 觸控筆的另一端（有支援的筆）＝橡皮擦。
// - 電腦測試：滑鼠左鍵畫、滾輪縮放、右鍵拖曳移動。
//
// 其他工具：套索（圈範圍）、漸層（拉一條線）、油漆桶（點一下）。

import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../dabs.dart';
import '../document.dart';
import '../model.dart';
import '../render.dart';

/// 畫布在螢幕上的位置：縮放、旋轉、平移。
class CanvasView extends ChangeNotifier {
  double scale = 1;
  double rotation = 0;
  Offset translation = Offset.zero;

  /// 使用者動過就不自動置中。
  bool userMoved = false;

  /// 左右翻轉畫面（只翻自己看到的，不改圖）。
  bool flipped = false;

  /// 畫布寬度（翻轉時以中線為軸）。
  double docWidth = kCanvasWidth.toDouble();

  void toggleFlip() {
    flipped = !flipped;
    notifyListeners();
  }

  Matrix4 get matrix {
    final m = Matrix4.identity()
      ..translateByDouble(translation.dx, translation.dy, 0, 1)
      ..rotateZ(rotation)
      ..scaleByDouble(scale, scale, 1, 1);
    if (flipped) {
      m
        ..translateByDouble(docWidth, 0, 0, 1)
        ..scaleByDouble(-1, 1, 1, 1);
    }
    return m;
  }

  /// 螢幕座標 → 還沒翻轉的畫布座標（縮放旋轉用）。
  Offset toLocal(Offset screen) {
    final p = screen - translation;
    final c = math.cos(-rotation), s = math.sin(-rotation);
    return Offset((p.dx * c - p.dy * s) / scale, (p.dx * s + p.dy * c) / scale);
  }

  /// 螢幕座標 → 畫布像素座標。
  Offset toDoc(Offset screen) {
    final p = toLocal(screen);
    return flipped ? Offset(docWidth - p.dx, p.dy) : p;
  }

  Offset toScreen(Offset doc) {
    if (flipped) doc = Offset(docWidth - doc.dx, doc.dy);
    final c = math.cos(rotation), s = math.sin(rotation);
    final x = doc.dx * scale, y = doc.dy * scale;
    return Offset(x * c - y * s, x * s + y * c) + translation;
  }

  void fit(Size viewport, Size doc, {double margin = 12}) {
    docWidth = doc.width;
    scale = math.min(
      (viewport.width - margin * 2) / doc.width,
      (viewport.height - margin * 2) / doc.height,
    );
    rotation = 0;
    translation = Offset(
      (viewport.width - doc.width * scale) / 2,
      (viewport.height - doc.height * scale) / 2,
    );
    userMoved = false;
    notifyListeners();
  }

  void set(double scale, double rotation, Offset translation) {
    this.scale = scale;
    this.rotation = rotation;
    this.translation = translation;
    userMoved = true;
    notifyListeners();
  }

  /// 以 [focal]（螢幕座標）為中心縮放。
  void zoomAt(Offset focal, double factor) {
    final doc = toLocal(focal);
    final s = (scale * factor).clamp(0.05, 40.0);
    final c = math.cos(rotation), sn = math.sin(rotation);
    final x = doc.dx * s, y = doc.dy * s;
    set(s, rotation, focal - Offset(x * c - y * sn, x * sn + y * c));
  }
}

class PaintCanvas extends StatefulWidget {
  final PaintDocument doc;
  final PaintTools tools;
  final CanvasView view;

  /// 吸到顏色之後通知外面（例如關掉吸管提示）。
  final ValueChanged<Color>? onColorPicked;

  const PaintCanvas({
    super.key,
    required this.doc,
    required this.tools,
    required this.view,
    this.onColorPicked,
  });

  @override
  State<PaintCanvas> createState() => _PaintCanvasState();
}

class _Pointer {
  final PointerDeviceKind kind;
  final Offset start;
  Offset position;
  final Duration downTime;

  _Pointer(this.kind, this.start, this.downTime) : position = start;
}

class _PaintCanvasState extends State<PaintCanvas> {
  final Map<int, _Pointer> _pointers = {};

  /// 用過觸控筆之後，手指只用來移動畫布。
  bool _stylusSeen = false;

  int? _drawPointer;
  bool _drawIsTouch = false;
  Duration _drawStart = Duration.zero;
  StrokeSmoother? _smoother;
  PressureSimulator? _simulator;
  bool _tempEraser = false;
  PaintPoint? _lastPoint;

  // 多指手勢
  bool _gesturing = false;
  double _g0Scale = 1, _g0Rotation = 0, _g0Dist = 1, _g0Angle = 0;
  Offset _g0Doc = Offset.zero;
  int _gMaxTouches = 0;
  bool _gMoved = false;
  Duration _gStart = Duration.zero;

  // 滑鼠右鍵拖曳
  int? _panPointer;
  Offset _panLast = Offset.zero;

  Size? _lastSize;

  // 套索、漸層
  int? _toolPointer;
  Offset _moveLast = Offset.zero;

  // 拖曳對稱尺規：true = 移動、false = 旋轉。
  int? _axisPointer;
  bool _axisMoving = true;
  final _overlay = ToolOverlay();
  bool _bucketBusy = false;

  PaintDocument get doc => widget.doc;

  @override
  void dispose() {
    _overlay.dispose();
    super.dispose();
  }

  bool _isPen(PointerDeviceKind k) =>
      k == PointerDeviceKind.stylus || k == PointerDeviceKind.invertedStylus;

  void _onDown(PointerDownEvent e) {
    final kind = e.kind;
    if (kind == PointerDeviceKind.mouse && e.buttons & kSecondaryMouseButton != 0) {
      _panPointer = e.pointer;
      _panLast = e.localPosition;
      return;
    }
    if (_isPen(kind)) _stylusSeen = true;

    // 按到對稱尺規的把手：拖曳移動或旋轉尺規，不畫畫。
    final handle = _axisHandleAt(e.localPosition);
    if (handle != null && _drawPointer == null && _toolPointer == null) {
      _axisPointer = e.pointer;
      _axisMoving = handle;
      return;
    }
    _pointers[e.pointer] = _Pointer(kind, e.localPosition, e.timeStamp);

    if (widget.tools.eyedropper) {
      _pick(e.localPosition);
      return;
    }

    final touches = _pointers.values.where((p) => p.kind == PointerDeviceKind.touch).length;
    if (kind == PointerDeviceKind.touch && touches >= 2) {
      if (_toolPointer != null) {
        _toolPointer = null;
        _overlay.clear();
        doc.cancelLiquify();
      }
      // 第二根手指：剛開始畫的那筆取消（其實是要縮放），畫很久了就保留。
      if (_drawPointer != null && _drawIsTouch) {
        if (e.timeStamp - _drawStart < const Duration(milliseconds: 250)) {
          doc.cancelStroke();
        } else {
          doc.endStroke();
        }
        _endDrawState();
      }
      _beginGesture(e.timeStamp);
      return;
    }
    if (_gesturing) return;

    final canDrawWithThis = _isPen(kind) ||
        kind == PointerDeviceKind.mouse ||
        (kind == PointerDeviceKind.touch && !_stylusSeen);
    final mode = widget.tools.mode;
    if (mode != ToolMode.brush && _drawPointer == null && _toolPointer == null && canDrawWithThis) {
      _startTool(e);
    } else if (_drawPointer == null && _toolPointer == null && canDrawWithThis) {
      _startDrawing(e);
    } else if (kind == PointerDeviceKind.touch && _stylusSeen) {
      // 一指拖曳畫布（觸控筆模式）。
      _beginGesture(e.timeStamp);
    }
  }

  void _startDrawing(PointerDownEvent e) {
    _tempEraser = e.kind == PointerDeviceKind.invertedStylus && !widget.tools.erasing;
    if (_tempEraser) widget.tools.toggleEraser();
    // 小於 2 個螢幕像素的移動不收：手指、滑鼠的位置是一格一格跳的，全部收進來線會一顫一顫。
    _smoother = StrokeSmoother(
      streamline: widget.tools.streamline,
      minDistance: 2.0 / widget.view.scale.clamp(0.2, 4),
    );
    _simulator = _isPen(e.kind) ? null : PressureSimulator();
    final pts = _smoother!.add(
      widget.view.toDoc(e.localPosition).dx,
      widget.view.toDoc(e.localPosition).dy,
      _pressure(e),
    );
    if (pts.isEmpty || !doc.beginStroke(pts.first, widget.tools)) {
      _smoother = null;
      if (doc.currentLayer?.visible == false) _toast('這個圖層隱藏中，打開才能畫');
      if (_tempEraser) widget.tools.toggleEraser();
      _tempEraser = false;
      return;
    }
    _lastPoint = pts.first;
    _drawPointer = e.pointer;
    _drawIsTouch = e.kind == PointerDeviceKind.touch;
    _drawStart = e.timeStamp;
  }

  double _pressure(PointerEvent e) {
    double p;
    if (_isPen(e.kind) && e.pressureMax > e.pressureMin) {
      p = ((e.pressure - e.pressureMin) / (e.pressureMax - e.pressureMin)).clamp(0.0, 1.0);
    } else {
      final sim = _simulator ??= PressureSimulator();
      p = sim.update(e.localPosition.dx, e.localPosition.dy, e.timeStamp.inMicroseconds);
    }
    final gamma = widget.tools.pressureGamma;
    return gamma == 1 ? p : math.pow(p, gamma).toDouble();
  }

  void _onMove(PointerMoveEvent e) {
    if (e.pointer == _axisPointer) {
      _dragAxis(e.localPosition);
      return;
    }
    if (e.pointer == _panPointer) {
      final v = widget.view;
      v.set(v.scale, v.rotation, v.translation + (e.localPosition - _panLast));
      _panLast = e.localPosition;
      return;
    }
    final p = _pointers[e.pointer];
    if (p == null) return;
    p.position = e.localPosition;

    if (e.pointer == _toolPointer) {
      _moveTool(widget.view.toDoc(e.localPosition));
      return;
    }

    if (e.pointer == _drawPointer) {
      final pts = <PaintPoint>[];
      final d = widget.view.toDoc(e.localPosition);
      pts.addAll(_smoother!.add(d.dx, d.dy, _pressure(e)));
      if (pts.isNotEmpty) {
        _lastPoint = pts.last;
        doc.extendStroke(pts);
      }
      return;
    }
    if (_gesturing) _updateGesture();
  }

  void _onUp(PointerEvent e) {
    if (e.pointer == _axisPointer) {
      _axisPointer = null;
      return;
    }
    if (e.pointer == _panPointer) {
      _panPointer = null;
      return;
    }
    final p = _pointers.remove(e.pointer);
    if (e.pointer == _toolPointer) {
      _toolPointer = null;
      if (e is PointerUpEvent) _finishTool(widget.view.toDoc(e.localPosition));
      _overlay.clear();
      return;
    }
    if (e.pointer == _drawPointer) {
      if (e is PointerUpEvent) {
        final d = widget.view.toDoc(e.localPosition);
        final tail = _smoother!.finish(d.dx, d.dy, _lastPoint?.p ?? 0.5);
        doc.extendStroke(tail);
        doc.endStroke();
      } else {
        doc.endStroke();
      }
      _endDrawState();
      return;
    }
    if (_gesturing && p != null) {
      if (_pointers.values.where((q) => q.kind == PointerDeviceKind.touch).isEmpty) {
        _endGesture(e.timeStamp);
      } else {
        _beginGesture(_gStart, keepTapState: true);
      }
    }
  }

  void _endDrawState() {
    _drawPointer = null;
    _smoother = null;
    _simulator = null;
    _lastPoint = null;
    if (_tempEraser) widget.tools.toggleEraser();
    _tempEraser = false;
  }

  // ---- 對稱尺規的把手 ----

  /// 尺規中心（畫布座標）。
  Offset get _axisCenter =>
      widget.tools.symmetryCenter ?? Offset(doc.width / 2, doc.height / 2);

  /// 旋轉把手在中心沿著軸方向 90 個螢幕像素的地方。
  Offset get _axisKnob {
    final a = widget.tools.symmetryAngle;
    final len = 90 / widget.view.scale;
    return _axisCenter + Offset(math.cos(a), math.sin(a)) * -len;
  }

  /// 按到哪個把手：true = 中心（移動）、false = 旋轉把手、null = 都沒按到。
  bool? _axisHandleAt(Offset screen) {
    if (!widget.tools.symmetry) return null;
    final v = widget.view;
    if ((v.toScreen(_axisCenter) - screen).distance < 28) return true;
    if ((v.toScreen(_axisKnob) - screen).distance < 28) return false;
    return null;
  }

  void _dragAxis(Offset screen) {
    final d = widget.view.toDoc(screen);
    final tools = widget.tools;
    if (_axisMoving) {
      tools.setSymmetryAxis(
        center: Offset(d.dx.clamp(0, doc.width.toDouble()), d.dy.clamp(0, doc.height.toDouble())),
      );
    } else {
      final v = _axisCenter - d;
      if (v.distance < 4) return;
      var a = math.atan2(v.dy, v.dx);
      // 接近 15 度的倍數時吸附（垂直、水平、45 度最常用）。
      const step = math.pi / 12;
      final snapped = (a / step).roundToDouble() * step;
      if ((a - snapped).abs() < 0.07) a = snapped;
      tools.setSymmetryAxis(angle: a);
    }
  }

  // ---- 套索、漸層、油漆桶 ----

  void _startTool(PointerDownEvent e) {
    final d = widget.view.toDoc(e.localPosition);
    final tools = widget.tools;
    if (tools.mode != ToolMode.lasso && (doc.currentLayer?.visible == false)) {
      _toast('這個圖層隱藏中，打開才能畫');
      return;
    }
    if (tools.mode == ToolMode.bucket) {
      _bucket(d);
      return;
    }
    if (tools.mode == ToolMode.move) {
      if (!doc.isMoving && !doc.startMove()) {
        _toast('這個圖層沒有東西可以移動', long: true);
        return;
      }
      _moveLast = d;
      _toolPointer = e.pointer;
      return;
    }
    if (tools.mode == ToolMode.liquify) {
      if (!doc.beginLiquify(PaintPoint(d.dx, d.dy, 0.5), tools)) {
        _toast('這個圖層沒有東西可以液化', long: true);
        return;
      }
      _toolPointer = e.pointer;
      return;
    }
    _toolPointer = e.pointer;
    _overlay.start(tools.mode, d);
  }

  void _moveTool(Offset d) {
    switch (widget.tools.mode) {
      case ToolMode.move:
        final t = doc.movePreview;
        if (t != null) {
          final delta = d - _moveLast;
          doc.updateMove(t.copyWith(dx: t.dx + delta.dx, dy: t.dy + delta.dy));
        }
        _moveLast = d;
      case ToolMode.liquify:
        doc.extendLiquify([PaintPoint(d.dx, d.dy, 0.5)]);
      default:
        _overlay.move(d);
    }
  }

  void _finishTool(Offset d) {
    final tools = widget.tools;
    final pts = [for (final o in _overlay.points) PaintPoint(o.dx, o.dy, 0)];
    switch (tools.mode) {
      case ToolMode.lasso:
        // 只點一下＝取消選取。
        doc.setSelection(_overlay.length < 8 ? null : pts);
      case ToolMode.lassoFill:
        if (!doc.lassoFill(pts, tools)) _toast('圈大一點');
      case ToolMode.lassoErase:
        if (!doc.lassoFill(pts, tools, erase: true)) _toast('圈大一點');
      case ToolMode.gradient:
        doc.gradientFill(_overlay.points.first, d, tools);
      case ToolMode.liquify:
        doc.endLiquify();
      case ToolMode.move:
      case ToolMode.bucket:
      case ToolMode.brush:
        break;
    }
  }

  Future<void> _bucket(Offset d) async {
    if (_bucketBusy) return;
    _bucketBusy = true;
    _overlay.busy.value = true;
    try {
      final err = await doc.bucketFill(d, widget.tools);
      if (err != null && mounted) _toast(err, long: true);
    } finally {
      _bucketBusy = false;
      _overlay.busy.value = false;
    }
  }

  // ---- 多指手勢 ----

  List<_Pointer> get _touches =>
      _pointers.values.where((p) => p.kind == PointerDeviceKind.touch).toList();

  void _beginGesture(Duration time, {bool keepTapState = false}) {
    final t = _touches;
    if (t.isEmpty) return;
    if (!keepTapState) {
      _gStart = time;
      _gMoved = false;
      _gMaxTouches = 0;
    }
    _gesturing = true;
    _gMaxTouches = math.max(_gMaxTouches, t.length);
    final v = widget.view;
    _g0Scale = v.scale;
    _g0Rotation = v.rotation;
    final focal = _focal(t);
    _g0Doc = v.toLocal(focal);
    if (t.length >= 2) {
      final d = t[1].position - t[0].position;
      _g0Dist = math.max(d.distance, 1);
      _g0Angle = d.direction;
    }
  }

  Offset _focal(List<_Pointer> t) {
    var sum = Offset.zero;
    for (final p in t) {
      sum += p.position;
    }
    return sum / t.length.toDouble();
  }

  void _updateGesture() {
    final t = _touches;
    if (t.isEmpty) return;
    _gMaxTouches = math.max(_gMaxTouches, t.length);
    for (final p in t) {
      if ((p.position - p.start).distance > 12) _gMoved = true;
    }
    final v = widget.view;
    var scale = _g0Scale;
    var rotation = _g0Rotation;
    if (t.length >= 2) {
      final d = t[1].position - t[0].position;
      scale = (_g0Scale * d.distance / _g0Dist).clamp(0.05, 40.0);
      rotation = _g0Rotation + (d.direction - _g0Angle);
      // 接近水平時吸附回 0 度。
      final snapped = (rotation / (math.pi / 2)).roundToDouble() * (math.pi / 2);
      if ((rotation - snapped).abs() < 0.06) rotation = snapped;
    }
    final focal = _focal(t);
    final c = math.cos(rotation), s = math.sin(rotation);
    final x = _g0Doc.dx * scale, y = _g0Doc.dy * scale;
    v.set(scale, rotation, focal - Offset(x * c - y * s, x * s + y * c));
  }

  void _endGesture(Duration time) {
    _gesturing = false;
    final quick = time - _gStart < const Duration(milliseconds: 300);
    if (quick && !_gMoved) {
      if (_gMaxTouches == 2) {
        doc.undo();
        _toast('復原');
      } else if (_gMaxTouches == 3) {
        doc.redo();
        _toast('重做');
      }
    }
  }

  void _onSignal(PointerSignalEvent e) {
    if (e is PointerScrollEvent) {
      widget.view.zoomAt(e.localPosition, math.pow(1.0015, -e.scrollDelta.dy).toDouble());
    }
  }

  Future<void> _pick(Offset screen) async {
    final c = await doc.pickColor(widget.view.toDoc(screen));
    widget.tools
      ..setColor(c)
      ..setEyedropper(false);
    widget.onColorPicked?.call(c);
  }

  void _toast(String text, {bool long = false}) {
    final m = ScaffoldMessenger.maybeOf(context);
    m
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        duration: Duration(milliseconds: long ? 2500 : 700),
        behavior: SnackBarBehavior.floating,
        width: long ? 320 : 160,
      ));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final size = constraints.biggest;
      if (_lastSize != size) {
        _lastSize = size;
        if (!widget.view.userMoved || widget.view.scale == 1) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              widget.view.fit(size, Size(doc.width.toDouble(), doc.height.toDouble()));
            }
          });
        }
      }
      return Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerMove: _onMove,
        onPointerUp: _onUp,
        onPointerCancel: _onUp,
        onPointerSignal: _onSignal,
        // 放大時畫布會超出範圍，要裁掉，不然會蓋到工具列。
        child: ClipRect(
          child: Stack(
            children: [
              RepaintBoundary(
                child: CustomPaint(
                  size: size,
                  isComplex: true,
                  willChange: true,
                  painter: _CanvasPainter(doc, widget.view),
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _OverlayPainter(doc, widget.view, _overlay, widget.tools)),
                ),
              ),
              ValueListenableBuilder<bool>(
                valueListenable: _overlay.busy,
                builder: (context, busy, _) => busy
                    ? const Center(child: CircularProgressIndicator())
                    : const SizedBox.shrink(),
              ),
            ],
          ),
        ),
      );
    });
  }
}

class _CanvasPainter extends CustomPainter {
  final PaintDocument doc;
  final CanvasView view;

  _CanvasPainter(this.doc, this.view)
      : super(repaint: Listenable.merge([doc, doc.strokeChanges, view]));

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF2A2A2E));
    canvas.save();
    canvas.transform(view.matrix.storage);
    // 紙張陰影：不用模糊（模糊每一格都要算，很貴），用一圈半透明的邊代替。
    final px = 1 / view.scale;
    canvas.drawRect(doc.rect.inflate(3 * px).shift(Offset(0, 2 * px)), Paint()..color = const Color(0x40000000));
    doc.paintFast(canvas, quality: view.scale < 1 ? FilterQuality.medium : FilterQuality.low);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_CanvasPainter old) => old.doc != doc || old.view != view;
}

/// 工具拖曳中的輔助線（套索的線、漸層的箭頭）。
class ToolOverlay extends ChangeNotifier {
  ToolMode? mode;
  final List<Offset> points = [];

  /// 油漆桶計算中。
  final busy = ValueNotifier(false);

  /// 套索走過的長度（太短當作只點一下）。
  double length = 0;

  void start(ToolMode m, Offset p) {
    mode = m;
    points
      ..clear()
      ..add(p);
    length = 0;
    notifyListeners();
  }

  void move(Offset p) {
    if (mode == null) return;
    if (mode == ToolMode.gradient) {
      if (points.length > 1) points.removeLast();
      points.add(p);
    } else {
      final d = (p - points.last).distance;
      if (d < 1.5) return;
      length += d;
      points.add(p);
    }
    notifyListeners();
  }

  void clear() {
    mode = null;
    points.clear();
    notifyListeners();
  }

  @override
  void dispose() {
    busy.dispose();
    super.dispose();
  }
}

class _OverlayPainter extends CustomPainter {
  final PaintDocument doc;
  final CanvasView view;
  final ToolOverlay overlay;
  final PaintTools tools;

  _OverlayPainter(this.doc, this.view, this.overlay, this.tools)
      : super(repaint: Listenable.merge([doc, view, overlay, tools]));

  void _dashed(Canvas canvas, Path path, double scale) {
    // 黑白兩層線，任何底色都看得到。
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5 / scale
        ..color = const Color(0xCCFFFFFF),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2 / scale
        ..color = const Color(0xFF1A73E8),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.transform(view.matrix.storage);
    final scale = view.scale;
    final sel = doc.selection;
    if (sel != null) {
      final path = polygonPath(sel.polygon);
      if (sel.invert) {
        canvas.drawPath(
          Path()
            ..fillType = PathFillType.evenOdd
            ..addRect(doc.rect)
            ..addPath(path, Offset.zero),
          Paint()..color = const Color(0x221A73E8),
        );
      } else {
        canvas.drawPath(path, Paint()..color = const Color(0x221A73E8));
      }
      _dashed(canvas, path, scale);
    }
    final pts = overlay.points;
    switch (overlay.mode) {
      case ToolMode.lasso:
      case ToolMode.lassoFill:
      case ToolMode.lassoErase:
        if (pts.length > 1) {
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final p in pts.skip(1)) {
            path.lineTo(p.dx, p.dy);
          }
          if (overlay.mode != ToolMode.lasso) {
            canvas.drawPath(
              Path.from(path)..close(),
              Paint()
                ..color = overlay.mode == ToolMode.lassoErase
                    ? const Color(0x55FFFFFF)
                    : const Color(0x551A73E8),
            );
          }
          _dashed(canvas, path, scale);
        }
      case ToolMode.gradient:
        if (pts.length == 2) {
          final paint = Paint()
            ..strokeWidth = 2 / scale
            ..color = const Color(0xFF1A73E8);
          canvas.drawLine(pts[0], pts[1], paint);
          canvas.drawCircle(pts[0], 6 / scale, paint);
          canvas.drawCircle(pts[1], 4 / scale, paint..style = PaintingStyle.stroke);
        }
      case ToolMode.bucket:
      case ToolMode.brush:
      case ToolMode.move:
      case ToolMode.liquify:
      case null:
        break;
    }
    // 對稱尺規的中線
    if (tools.symmetry) {
      final c = tools.symmetryCenter ?? Offset(doc.width / 2, doc.height / 2);
      final dir = Offset(math.cos(tools.symmetryAngle), math.sin(tools.symmetryAngle));
      final far = (doc.width + doc.height).toDouble();
      const purple = Color(0xFF7C4DFF);
      canvas.save();
      canvas.clipRect(doc.rect);
      canvas.drawLine(
        c - dir * far,
        c + dir * far,
        Paint()
          ..strokeWidth = 1.5 / scale
          ..color = const Color(0xAA7C4DFF),
      );
      canvas.restore();
      // 中心把手（拖曳移動）
      canvas.drawCircle(c, 11 / scale, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(c, 8 / scale, Paint()..color = purple);
      // 旋轉把手（拖曳旋轉）
      final knob = c - dir * (90 / scale);
      canvas.drawLine(c, knob, Paint()..strokeWidth = 2 / scale..color = purple);
      canvas.drawCircle(knob, 9 / scale, Paint()..color = const Color(0xFFFFFFFF));
      canvas.drawCircle(
        knob,
        9 / scale,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5 / scale
          ..color = purple,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_OverlayPainter old) => true;
}
