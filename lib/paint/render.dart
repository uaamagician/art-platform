// 把筆尖印子畫到畫布上，以及濾鏡。
//
// 一筆畫所有印子用一次 drawRawAtlas 畫完（GPU 一次處理幾千個），所以畫很長的線也順。

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'dabs.dart';
import 'model.dart';

/// 畫一筆需要的東西。
class StrokeRenderable {
  final DabList dabs;
  final ui.Image tip;
  final ui.Image? grain;
  final double grainScale;
  final Color color;
  final double opacity;
  final bool eraser;
  final bool alphaLock;

  const StrokeRenderable({
    required this.dabs,
    required this.tip,
    required this.grain,
    required this.grainScale,
    required this.color,
    required this.opacity,
    required this.eraser,
    required this.alphaLock,
  });
}

/// 把一整筆合成到 canvas 上（canvas 目前的內容就是那個圖層）。
///
/// 先把印子畫在一個暫存層（濃度疊到滿為止），再用整筆的透明度合成上去，
/// 所以同一筆重疊的地方不會越疊越深，跟繪圖軟體的「不透明度」一樣。
void drawStroke(Canvas canvas, StrokeRenderable s, Rect clip, {AtlasCache? cache}) {
  final b = cache != null ? cache.bounds(s.dabs) : s.dabs.bounds();
  if (b == null) return;
  final bounds = Rect.fromLTRB(b[0], b[1], b[2], b[3]).intersect(clip);
  if (bounds.isEmpty) return;

  // 一般的不透明筆畫（沒有紋理、不是橡皮擦）：直接畫上去，結果一樣，但不用開暫存圖，快很多。
  if (!s.eraser && !s.alphaLock && s.grain == null && s.opacity >= 1) {
    final color = s.color;
    if (cache != null) {
      cache.draw(canvas, s.dabs, s.tip, color);
    } else {
      drawDabs(canvas, s.dabs, s.tip, color);
    }
    return;
  }

  final BlendMode mode;
  if (s.eraser) {
    mode = BlendMode.dstOut;
  } else if (s.alphaLock) {
    mode = BlendMode.srcATop;
  } else {
    mode = BlendMode.srcOver;
  }

  canvas.saveLayer(
    bounds,
    Paint()
      ..blendMode = mode
      ..color = Color.fromRGBO(0, 0, 0, s.opacity.clamp(0.0, 1.0)),
  );
  final color = s.eraser ? const Color(0xFFFFFFFF) : s.color;
  if (cache != null) {
    cache.draw(canvas, s.dabs, s.tip, color);
  } else {
    drawDabs(canvas, s.dabs, s.tip, color);
  }
  final grain = s.grain;
  if (grain != null) {
    final scale = s.grainScale.clamp(0.1, 10.0);
    canvas.drawRect(
      bounds,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ImageShader(
          grain,
          TileMode.repeated,
          TileMode.repeated,
          Float64List.fromList([scale, 0, 0, 0, 0, scale, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
        ),
    );
  }
  canvas.restore();
}

/// 正在畫的筆畫用的快取：印子的位置、外框都只算新加的部分。
/// 畫一條長線時，每一格畫面要做的事不會越來越多。
class AtlasCache {
  Float32List _transforms = Float32List(0);
  Float32List _rects = Float32List(0);
  Int32List _colors = Int32List(0);
  int _count = 0;
  ui.Image? _tip;
  int _color = 0;
  double _l = double.infinity, _t = double.infinity;
  double _r = -double.infinity, _b = -double.infinity;
  int _boundsCount = 0;

  List<double>? bounds(DabList dabs) {
    for (var i = _boundsCount; i < dabs.length; i++) {
      final half = dabs.size(i) * 0.75;
      _l = math.min(_l, dabs.x(i) - half);
      _t = math.min(_t, dabs.y(i) - half);
      _r = math.max(_r, dabs.x(i) + half);
      _b = math.max(_b, dabs.y(i) + half);
    }
    _boundsCount = dabs.length;
    if (_boundsCount == 0) return null;
    return [_l, _t, _r, _b];
  }

  void draw(Canvas canvas, DabList dabs, ui.Image tip, Color color) {
    final argb = color.toARGB32();
    if (!identical(tip, _tip) || argb != _color) {
      _tip = tip;
      _color = argb;
      _count = 0;
    }
    final n = dabs.length;
    if (n == 0) return;
    if (_colors.length < n) {
      final cap = math.max(n, _colors.length * 2 + 64);
      _transforms = Float32List(cap * 4)..setRange(0, _count * 4, _transforms);
      _rects = Float32List(cap * 4)..setRange(0, _count * 4, _rects);
      _colors = Int32List(cap)..setRange(0, _count, _colors);
    }
    _fill(dabs, tip, color, _count, n, _transforms, _rects, _colors, 0);
    _count = n;
    canvas.drawRawAtlas(
      tip,
      Float32List.sublistView(_transforms, 0, n * 4),
      Float32List.sublistView(_rects, 0, n * 4),
      Int32List.sublistView(_colors, 0, n),
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }
}

/// 算第 [from] 到 [to] 個印子的位置，寫進陣列（從 [offset] 開始放）。
void _fill(
  DabList dabs,
  ui.Image tip,
  Color color,
  int from,
  int to,
  Float32List transforms,
  Float32List rects,
  Int32List colors,
  int offset,
) {
  final w = tip.width.toDouble(), h = tip.height.toDouble();
  final rgb = color.toARGB32() & 0x00FFFFFF;
  final baseAlpha = color.a;
  final longest = math.max(w, h);
  final cx = w / 2, cy = h / 2;
  for (var i = from; i < to; i++) {
    final k = i - offset;
    final scale = dabs.size(i) / longest;
    final angle = dabs.angle(i);
    final scos = math.cos(angle) * scale;
    final ssin = math.sin(angle) * scale;
    transforms[k * 4] = scos;
    transforms[k * 4 + 1] = ssin;
    transforms[k * 4 + 2] = dabs.x(i) - scos * cx + ssin * cy;
    transforms[k * 4 + 3] = dabs.y(i) - ssin * cx - scos * cy;
    rects[k * 4] = 0;
    rects[k * 4 + 1] = 0;
    rects[k * 4 + 2] = w;
    rects[k * 4 + 3] = h;
    final a = (dabs.alpha(i) * baseAlpha * 255).round().clamp(0, 255);
    colors[k] = ((a << 24) | rgb).toSigned(32);
  }
}

/// 一次畫完所有印子。顏色乘上筆尖（白色＋透明）就是有顏色的印子。
void drawDabs(Canvas canvas, DabList dabs, ui.Image tip, Color color, {int from = 0}) {
  final n = dabs.length - from;
  if (n <= 0) return;
  final transforms = Float32List(n * 4);
  final rects = Float32List(n * 4);
  final colors = Int32List(n);
  _fill(dabs, tip, color, from, dabs.length, transforms, rects, colors, from);
  canvas.drawRawAtlas(
    tip,
    transforms,
    rects,
    colors,
    BlendMode.modulate,
    null,
    Paint()..filterQuality = FilterQuality.medium,
  );
}

/// 濾鏡變成 Paint：模糊用 ImageFilter，其他用顏色矩陣。
Paint filterPaint(FilterSpec f) {
  final paint = Paint()..filterQuality = FilterQuality.medium;
  switch (f.kind) {
    case FilterKind.blur:
      final sigma = f.radius / 2;
      if (sigma > 0) {
        paint.imageFilter = ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma, tileMode: TileMode.decal);
      }
    case FilterKind.hsl:
      paint.colorFilter = ColorFilter.matrix(_mul(
        _lightness(f.lightness),
        _mul(_saturation(1 + f.saturation), _hue(f.hue)),
      ));
    case FilterKind.brightnessContrast:
      final c = 1 + f.contrast;
      final b = f.brightness * 255 * 0.6;
      final t = 128 * (1 - c) + b;
      paint.colorFilter = ColorFilter.matrix([
        c, 0, 0, 0, t, //
        0, c, 0, 0, t,
        0, 0, c, 0, t,
        0, 0, 0, 1, 0,
      ]);
    case FilterKind.invert:
      paint.colorFilter = const ColorFilter.matrix([
        -1, 0, 0, 0, 255, //
        0, -1, 0, 0, 255,
        0, 0, -1, 0, 255,
        0, 0, 0, 1, 0,
      ]);
    case FilterKind.grayscale:
      paint.colorFilter = ColorFilter.matrix(_saturation(0));
    case FilterKind.sepia:
      paint.colorFilter = const ColorFilter.matrix([
        0.393, 0.769, 0.189, 0, 0, //
        0.349, 0.686, 0.168, 0, 0,
        0.272, 0.534, 0.131, 0, 0,
        0, 0, 0, 1, 0,
      ]);
  }
  return paint;
}

List<double> _saturation(double s) {
  const lr = 0.2126, lg = 0.7152, lb = 0.0722;
  final sr = (1 - s) * lr, sg = (1 - s) * lg, sb = (1 - s) * lb;
  return [
    sr + s, sg, sb, 0, 0, //
    sr, sg + s, sb, 0, 0,
    sr, sg, sb + s, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

List<double> _hue(double degrees) {
  final a = degrees * math.pi / 180;
  final c = math.cos(a), s = math.sin(a);
  const lr = 0.213, lg = 0.715, lb = 0.072;
  return [
    lr + c * (1 - lr) + s * -lr, lg + c * -lg + s * -lg, lb + c * -lb + s * (1 - lb), 0, 0, //
    lr + c * -lr + s * 0.143, lg + c * (1 - lg) + s * 0.140, lb + c * -lb + s * -0.283, 0, 0,
    lr + c * -lr + s * -(1 - lr), lg + c * -lg + s * lg, lb + c * (1 - lb) + s * lb, 0, 0,
    0, 0, 0, 1, 0,
  ];
}

List<double> _lightness(double l) {
  // 正值往白色混，負值往黑色混。
  if (l >= 0) {
    final k = 1 - l;
    final t = 255 * l;
    return [k, 0, 0, 0, t, 0, k, 0, 0, t, 0, 0, k, 0, t, 0, 0, 0, 1, 0];
  }
  final k = 1 + l;
  return [k, 0, 0, 0, 0, 0, k, 0, 0, 0, 0, 0, k, 0, 0, 0, 0, 0, 1, 0];
}

/// 兩個 4x5 顏色矩陣相乘（先套 b 再套 a）。
List<double> _mul(List<double> a, List<double> b) {
  final out = List<double>.filled(20, 0);
  for (var r = 0; r < 4; r++) {
    for (var c = 0; c < 5; c++) {
      var v = c == 4 ? a[r * 5 + 4] : 0.0;
      for (var k = 0; k < 4; k++) {
        v += a[r * 5 + k] * b[k * 5 + c];
      }
      out[r * 5 + c] = v;
    }
  }
  return out;
}

extension LayerBlendMode on LayerBlend {
  BlendMode get blendMode => switch (this) {
        LayerBlend.normal => BlendMode.srcOver,
        LayerBlend.multiply => BlendMode.multiply,
        LayerBlend.screen => BlendMode.screen,
        LayerBlend.overlay => BlendMode.overlay,
        LayerBlend.darken => BlendMode.darken,
        LayerBlend.lighten => BlendMode.lighten,
        LayerBlend.colorDodge => BlendMode.colorDodge,
        LayerBlend.colorBurn => BlendMode.colorBurn,
        LayerBlend.hardLight => BlendMode.hardLight,
        LayerBlend.softLight => BlendMode.softLight,
        LayerBlend.difference => BlendMode.difference,
        LayerBlend.exclusion => BlendMode.exclusion,
        LayerBlend.plus => BlendMode.plus,
        LayerBlend.hue => BlendMode.hue,
        LayerBlend.saturation => BlendMode.saturation,
        LayerBlend.color => BlendMode.color,
        LayerBlend.luminosity => BlendMode.luminosity,
      };
}

// ---- 選取範圍、填色 -------------------------------------------------------------

Path polygonPath(List<PaintPoint> pts) {
  final path = Path();
  if (pts.isEmpty) return path;
  path.moveTo(pts.first.x, pts.first.y);
  for (final p in pts.skip(1)) {
    path.lineTo(p.x, p.y);
  }
  return path..close();
}

final _maskPaths = Expando<Path>();

Path _maskPath(MaskRegion m) => _maskPaths[m] ??= () {
      final path = Path();
      final r = m.rects;
      for (var i = 0; i + 3 < r.length; i += 4) {
        path.addRect(Rect.fromLTWH(
          r[i].toDouble(),
          r[i + 1].toDouble(),
          r[i + 2].toDouble(),
          r[i + 3].toDouble(),
        ));
      }
      return path;
    }();

/// 把畫布限制在選取範圍裡。記得之後要 canvas.restore()。
void clipToRegion(Canvas canvas, ClipRegion clip, Rect bounds) {
  final poly = polygonPath(clip.polygon);
  if (clip.invert) {
    canvas.clipPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(bounds.inflate(2))
        ..addPath(poly, Offset.zero),
    );
  } else {
    canvas.clipPath(poly);
  }
}

/// 畫一個填色操作（canvas 目前的內容就是那個圖層）。
void drawFill(Canvas canvas, FillOp op, Rect bounds) {
  canvas.save();
  final clip = op.clip;
  if (clip != null) clipToRegion(canvas, clip, bounds);
  switch (op.region) {
    case WholeLayer():
      break;
    case PolygonRegion(:final points):
      canvas.clipPath(polygonPath(points));
    case final MaskRegion m:
      canvas.clipPath(_maskPath(m), doAntiAlias: false);
  }
  final paint = Paint()
    ..blendMode = op.eraser
        ? BlendMode.dstOut
        : op.alphaLock
            ? BlendMode.srcATop
            : BlendMode.srcOver;
  final g = op.gradient;
  if (g != null && !op.eraser) {
    final c1 = Color(op.color), c2 = Color(g.color2);
    final from = Offset(g.x0, g.y0), to = Offset(g.x1, g.y1);
    paint
      ..shader = g.radial
          ? ui.Gradient.radial(from, math.max((to - from).distance, 1), [c1, c2])
          : ui.Gradient.linear(from, to, [c1, c2])
      ..color = Color.fromRGBO(0, 0, 0, op.opacity);
  } else {
    final c = Color(op.color);
    paint.color = c.withValues(alpha: c.a * op.opacity);
  }
  canvas.drawRect(bounds, paint);
  canvas.restore();
}

// ---- 移動變形 -----------------------------------------------------------------

Matrix4Storage transformMatrix(TransformSpec t) {
  final c = math.cos(t.rotation), s = math.sin(t.rotation);
  final sx = t.scale * (t.flipX ? -1 : 1), sy = t.scale;
  // 先移到中心、縮放翻轉、旋轉，再移回去並位移。
  final a = c * sx, b = s * sx, cc = -s * sy, d = c * sy;
  final tx = t.cx + t.dx - (a * t.cx + cc * t.cy);
  final ty = t.cy + t.dy - (b * t.cx + d * t.cy);
  return Float64List.fromList([
    a, b, 0, 0, //
    cc, d, 0, 0,
    0, 0, 1, 0,
    tx, ty, 0, 1,
  ]);
}

typedef Matrix4Storage = Float64List;

/// 把圖層圖片照 [t] 變形畫出來。有 [clip] 時只移動範圍裡的部分，範圍外留在原地。
void drawTransformed(Canvas canvas, ui.Image image, TransformSpec t, ClipRegion? clip, Rect bounds,
    {Paint? paint}) {
  final p = paint ?? (Paint()..filterQuality = FilterQuality.medium);
  if (clip != null) {
    canvas.save();
    clipToRegion(canvas, ClipRegion(clip.polygon, invert: !clip.invert), bounds);
    canvas.drawImage(image, Offset.zero, p);
    canvas.restore();
  }
  canvas.save();
  canvas.transform(transformMatrix(t));
  if (clip != null) clipToRegion(canvas, clip, bounds);
  canvas.drawImage(image, Offset.zero, p);
  canvas.restore();
}

// ---- 液化 ---------------------------------------------------------------------

/// 液化用的網格：每個頂點記原本的位置（貼圖座標）和現在被推到哪裡。
/// 用 GPU 把圖片貼在變形後的網格上，所以很快；同樣的筆跡在每支手機算出來一樣。
class LiquifyMesh {
  static const step = 24.0;
  final int cols, rows;
  final Float32List pos;
  final Float32List tex;
  final Uint16List indices;

  LiquifyMesh._(this.cols, this.rows, this.pos, this.tex, this.indices);

  factory LiquifyMesh(int width, int height) {
    final cols = (width / step).ceil(), rows = (height / step).ceil();
    // 頂點數要小於 65536（索引用 16 位元）。
    assert((cols + 1) * (rows + 1) < 65536);
    final n = (cols + 1) * (rows + 1);
    final pos = Float32List(n * 2), tex = Float32List(n * 2);
    for (var r = 0; r <= rows; r++) {
      for (var c = 0; c <= cols; c++) {
        final i = (r * (cols + 1) + c) * 2;
        final x = math.min(c * step, width.toDouble()), y = math.min(r * step, height.toDouble());
        pos[i] = tex[i] = x;
        pos[i + 1] = tex[i + 1] = y;
      }
    }
    final idx = Uint16List(cols * rows * 6);
    var k = 0;
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final a = r * (cols + 1) + c, b = a + 1, d = a + cols + 1, e = d + 1;
        idx[k++] = a;
        idx[k++] = b;
        idx[k++] = d;
        idx[k++] = b;
        idx[k++] = e;
        idx[k++] = d;
      }
    }
    return LiquifyMesh._(cols, rows, pos, tex, idx);
  }

  /// 套用一段筆跡。[from] 是從第幾個點開始（拖曳時一點一點加，結果跟一次套用全部一樣）。
  void apply(List<PaintPoint> pts, double radius, double strength, LiquifyMode mode, {int from = 0}) {
    final r = math.max(radius, 2.0);
    final margin = r * 2;
    for (var i = math.max(from, mode == LiquifyMode.push ? 1 : 0); i < pts.length; i++) {
      final p = pts[i];
      final c0 = ((p.x - margin) / step).floor().clamp(0, cols);
      final c1 = ((p.x + margin) / step).ceil().clamp(0, cols);
      final r0 = ((p.y - margin) / step).floor().clamp(0, rows);
      final r1 = ((p.y + margin) / step).ceil().clamp(0, rows);
      final ddx = mode == LiquifyMode.push ? p.x - pts[i - 1].x : 0.0;
      final ddy = mode == LiquifyMode.push ? p.y - pts[i - 1].y : 0.0;
      for (var row = r0; row <= r1; row++) {
        for (var col = c0; col <= c1; col++) {
          final k = (row * (cols + 1) + col) * 2;
          final vx = pos[k] - p.x, vy = pos[k + 1] - p.y;
          final dist = math.sqrt(vx * vx + vy * vy);
          if (dist >= r) continue;
          final f = 1 - dist / r;
          final w = f * f * strength;
          switch (mode) {
            case LiquifyMode.push:
              pos[k] += ddx * w;
              pos[k + 1] += ddy * w;
            case LiquifyMode.expand:
              pos[k] += vx * w * 0.06;
              pos[k + 1] += vy * w * 0.06;
            case LiquifyMode.pinch:
              pos[k] -= vx * w * 0.06;
              pos[k + 1] -= vy * w * 0.06;
          }
        }
      }
    }
  }

  void draw(Canvas canvas, ui.Image image, {Paint? paint}) {
    final p = (paint ?? Paint())
      ..shader = ImageShader(
        image,
        TileMode.decal,
        TileMode.decal,
        Float64List.fromList([1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1]),
      );
    canvas.drawVertices(
      ui.Vertices.raw(VertexMode.triangles, pos, textureCoordinates: tex, indices: indices),
      BlendMode.srcOver,
      p,
    );
  }
}
