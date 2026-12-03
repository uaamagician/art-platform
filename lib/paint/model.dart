// 茶繪（群組共享畫布）的資料格式。
//
// 整張圖是一串「操作」(PaintOp) 依序重播出來的結果：筆畫、填色（套索、漸層、油漆桶）、濾鏡、清空圖層。
// 每支手機用同樣的操作、同樣的順序、同樣的亂數種子重播，畫面就會一模一樣。
// 這個檔案只放純資料，不碰畫圖，方便單元測試。

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';

/// 畫布預設大小（像素）：橫式 16:9。群組畫布可以選其他大小（board.dart）。
const kCanvasWidth = 3072;
const kCanvasHeight = 1728;

/// 一筆畫最多幾個點，超過會自動接成下一筆（避免文件太大）。
const kMaxStrokePoints = 3000;

/// 筆畫上的一個點。x、y 是畫布像素，p 是壓力 0..1。
class PaintPoint {
  final double x;
  final double y;
  final double p;

  const PaintPoint(this.x, this.y, this.p);

  /// 量化成 1/4 像素與千分之一壓力。本機畫的點也先量化，跟別人收到的完全一致。
  PaintPoint quantized() => PaintPoint(
        (x * 4).roundToDouble().clamp(0, 65535) / 4,
        (y * 4).roundToDouble().clamp(0, 65535) / 4,
        (p * 1000).roundToDouble().clamp(0, 1000) / 1000,
      );

  @override
  bool operator ==(Object other) =>
      other is PaintPoint && other.x == x && other.y == y && other.p == p;

  @override
  int get hashCode => Object.hash(x, y, p);

  @override
  String toString() => 'PaintPoint($x, $y, $p)';
}

/// 點列壓成位元組：每點 6 bytes（x、y 各 uint16 的 1/4 像素，壓力 uint16 千分比）。
/// 存成 Firestore 的 Blob，不會被建索引，比數字陣列省很多。
Uint8List encodePoints(List<PaintPoint> points) {
  final data = ByteData(points.length * 6);
  for (var i = 0; i < points.length; i++) {
    final q = points[i];
    data.setUint16(i * 6, (q.x * 4).round().clamp(0, 65535), Endian.little);
    data.setUint16(i * 6 + 2, (q.y * 4).round().clamp(0, 65535), Endian.little);
    data.setUint16(i * 6 + 4, (q.p * 1000).round().clamp(0, 1000), Endian.little);
  }
  return data.buffer.asUint8List();
}

List<PaintPoint> decodePoints(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  return [
    for (var i = 0; i + 6 <= bytes.length; i += 6)
      PaintPoint(
        data.getUint16(i, Endian.little) / 4,
        data.getUint16(i + 2, Endian.little) / 4,
        data.getUint16(i + 4, Endian.little) / 1000,
      ),
  ];
}

double _d(Object? v, double fallback) => v is num ? v.toDouble() : fallback;
int _i(Object? v, int fallback) => v is num ? v.toInt() : fallback;
String _s(Object? v, String fallback) => v is String ? v : fallback;
bool _b(Object? v, bool fallback) => v is bool ? v : fallback;

/// 筆刷的動態參數。筆畫裡會存一份，之後改了內建筆刷，舊的筆畫也不會變樣。
class BrushParams {
  /// 筆尖圖：`builtin:xxx` 是內建，`g:<id>` 是群組匯入的筆刷。
  final String tip;

  /// 紋理（顆粒）圖，可以沒有。
  final String? grain;
  final double grainScale;

  /// 筆尖間距，筆尖大小的倍數。
  final double spacing;

  /// 壓力影響大小、透明度的程度 0..1。
  final double sizePressure;
  final double opacityPressure;

  /// 最細時是原本大小的幾倍。
  final double minSize;

  /// 每個筆尖印子的濃度。
  final double flow;

  /// 隨機散佈（筆尖大小的倍數）、大小抖動、旋轉抖動（0..1 = 0..360 度）。
  final double scatter;
  final double sizeJitter;
  final double rotationJitter;

  /// 筆尖角度（度），以及要不要跟著筆畫方向轉。
  final double angle;
  final bool followDirection;

  const BrushParams({
    this.tip = 'builtin:round',
    this.grain,
    this.grainScale = 1,
    this.spacing = 0.1,
    this.sizePressure = 0.8,
    this.opacityPressure = 0,
    this.minSize = 0.05,
    this.flow = 1,
    this.scatter = 0,
    this.sizeJitter = 0,
    this.rotationJitter = 0,
    this.angle = 0,
    this.followDirection = false,
  });

  BrushParams copyWith({
    String? tip,
    String? grain,
    bool clearGrain = false,
    double? grainScale,
    double? spacing,
    double? sizePressure,
    double? opacityPressure,
    double? minSize,
    double? flow,
    double? scatter,
    double? sizeJitter,
    double? rotationJitter,
    double? angle,
    bool? followDirection,
  }) =>
      BrushParams(
        tip: tip ?? this.tip,
        grain: clearGrain ? null : (grain ?? this.grain),
        grainScale: grainScale ?? this.grainScale,
        spacing: spacing ?? this.spacing,
        sizePressure: sizePressure ?? this.sizePressure,
        opacityPressure: opacityPressure ?? this.opacityPressure,
        minSize: minSize ?? this.minSize,
        flow: flow ?? this.flow,
        scatter: scatter ?? this.scatter,
        sizeJitter: sizeJitter ?? this.sizeJitter,
        rotationJitter: rotationJitter ?? this.rotationJitter,
        angle: angle ?? this.angle,
        followDirection: followDirection ?? this.followDirection,
      );

  Map<String, Object?> toMap() => {
        'tip': tip,
        if (grain != null) 'grain': grain,
        'grainScale': grainScale,
        'spacing': spacing,
        'sizeP': sizePressure,
        'opacityP': opacityPressure,
        'minSize': minSize,
        'flow': flow,
        'scatter': scatter,
        'sizeJit': sizeJitter,
        'rotJit': rotationJitter,
        'angle': angle,
        'follow': followDirection,
      };

  factory BrushParams.fromMap(Map<String, Object?> m) => BrushParams(
        tip: _s(m['tip'], 'builtin:round'),
        grain: m['grain'] as String?,
        grainScale: _d(m['grainScale'], 1),
        spacing: _d(m['spacing'], 0.1).clamp(0.02, 3),
        sizePressure: _d(m['sizeP'], 0.8).clamp(0, 1),
        opacityPressure: _d(m['opacityP'], 0).clamp(0, 1),
        minSize: _d(m['minSize'], 0.05).clamp(0, 1),
        flow: _d(m['flow'], 1).clamp(0, 1),
        scatter: _d(m['scatter'], 0).clamp(0, 5),
        sizeJitter: _d(m['sizeJit'], 0).clamp(0, 1),
        rotationJitter: _d(m['rotJit'], 0).clamp(0, 1),
        angle: _d(m['angle'], 0),
        followDirection: _b(m['follow'], false),
      );
}

/// 畫布上的一個操作。
sealed class PaintOp {
  final String id;
  final String userId;
  final String layerId;

  /// 建立時的手機時間（毫秒）。所有人都用 (clientTs, id) 排序，所以順序一致。
  final int clientTs;

  const PaintOp({
    required this.id,
    required this.userId,
    required this.layerId,
    required this.clientTs,
  });

  String get type;

  Map<String, Object?> toMap();

  PaintOp withClientTs(int ts);

  static int compare(PaintOp a, PaintOp b) {
    final c = a.clientTs.compareTo(b.clientTs);
    return c != 0 ? c : a.id.compareTo(b.id);
  }

  /// 解析失敗（格式錯誤、未知類型）回傳 null，直接略過那一筆。
  static PaintOp? fromMap(String id, Map<String, Object?> m) {
    try {
      final userId = _s(m['userId'], '');
      final layerId = _s(m['layerId'], '');
      final ts = _i(m['clientTs'], 0);
      switch (m['type']) {
        case 'stroke':
          final raw = m['points'];
          final points = raw is Uint8List ? decodePoints(raw) : const <PaintPoint>[];
          if (points.isEmpty) return null;
          return StrokeOp(
            id: id,
            userId: userId,
            layerId: layerId,
            clientTs: ts,
            brush: BrushParams.fromMap(Map<String, Object?>.from(m['brush'] as Map? ?? {})),
            color: _i(m['color'], 0xFF000000),
            size: _d(m['size'], 8).clamp(0.1, 1000),
            opacity: _d(m['opacity'], 1).clamp(0, 1),
            eraser: _b(m['eraser'], false),
            alphaLock: _b(m['alphaLock'], false),
            seed: _i(m['seed'], 1),
            points: points,
            clip: ClipRegion.fromMap(m),
          );
        case 'filter':
          return FilterOp(
            id: id,
            userId: userId,
            layerId: layerId,
            clientTs: ts,
            filter: FilterSpec.fromMap(Map<String, Object?>.from(m['filter'] as Map? ?? {})),
          );
        case 'clear':
          return ClearOp(id: id, userId: userId, layerId: layerId, clientTs: ts);
        case 'fill':
          return FillOp.fromMap(id, userId, layerId, ts, m);
        case 'transform':
          return TransformOp(
            id: id,
            userId: userId,
            layerId: layerId,
            clientTs: ts,
            spec: TransformSpec.fromMap(Map<String, Object?>.from(m['transform'] as Map? ?? {})),
            clip: ClipRegion.fromMap(m),
          );
        case 'liquify':
          final raw = m['points'];
          final pts = raw is Uint8List ? decodePoints(raw) : const <PaintPoint>[];
          if (pts.isEmpty) return null;
          return LiquifyOp(
            id: id,
            userId: userId,
            layerId: layerId,
            clientTs: ts,
            points: pts,
            radius: _d(m['radius'], 60).clamp(2, 1000),
            strength: _d(m['strength'], 0.5).clamp(0, 1),
            mode: LiquifyMode.values.firstWhere((v) => v.name == m['mode'],
                orElse: () => LiquifyMode.push),
          );
        case 'image':
          final url = _s(m['url'], '');
          if (url.isEmpty) return null;
          return ImageOp(
            id: id,
            userId: userId,
            layerId: layerId,
            clientTs: ts,
            url: url,
            x: _d(m['x'], 0),
            y: _d(m['y'], 0),
            w: _d(m['w'], 1).clamp(1, 20000),
            h: _d(m['h'], 1).clamp(1, 20000),
          );
      }
    } catch (_) {
      // 壞掉的資料不要讓整張圖掛掉。
    }
    return null;
  }

  Map<String, Object?> baseMap() =>
      {'type': type, 'userId': userId, 'layerId': layerId, 'clientTs': clientTs};
}

class StrokeOp extends PaintOp {
  final BrushParams brush;
  final int color;
  final double size;
  final double opacity;
  final bool eraser;

  /// 鎖定透明度：只畫在圖層已經有顏色的地方。
  final bool alphaLock;
  final int seed;
  final List<PaintPoint> points;

  /// 選取範圍：只畫在範圍裡（沒有選取時是 null）。
  final ClipRegion? clip;

  const StrokeOp({
    required super.id,
    required super.userId,
    required super.layerId,
    required super.clientTs,
    required this.brush,
    required this.color,
    required this.size,
    required this.opacity,
    required this.eraser,
    required this.alphaLock,
    required this.seed,
    required this.points,
    this.clip,
  });

  @override
  String get type => 'stroke';

  StrokeOp withPoints(List<PaintPoint> points) => StrokeOp(
        id: id,
        userId: userId,
        layerId: layerId,
        clientTs: clientTs,
        brush: brush,
        color: color,
        size: size,
        opacity: opacity,
        eraser: eraser,
        alphaLock: alphaLock,
        seed: seed,
        points: points,
        clip: clip,
      );

  @override
  StrokeOp withClientTs(int ts) => StrokeOp(
        id: id,
        userId: userId,
        layerId: layerId,
        clientTs: ts,
        brush: brush,
        color: color,
        size: size,
        opacity: opacity,
        eraser: eraser,
        alphaLock: alphaLock,
        seed: seed,
        points: points,
        clip: clip,
      );

  @override
  Map<String, Object?> toMap() => {
        ...baseMap(),
        'brush': brush.toMap(),
        'color': color,
        'size': size,
        'opacity': opacity,
        'eraser': eraser,
        'alphaLock': alphaLock,
        'seed': seed,
        'points': encodePoints(points),
        ...?clip?.toMap(),
      };
}

class FilterOp extends PaintOp {
  final FilterSpec filter;

  const FilterOp({
    required super.id,
    required super.userId,
    required super.layerId,
    required super.clientTs,
    required this.filter,
  });

  @override
  String get type => 'filter';

  @override
  FilterOp withClientTs(int ts) =>
      FilterOp(id: id, userId: userId, layerId: layerId, clientTs: ts, filter: filter);

  @override
  Map<String, Object?> toMap() => {...baseMap(), 'filter': filter.toMap()};
}

class ClearOp extends PaintOp {
  const ClearOp({
    required super.id,
    required super.userId,
    required super.layerId,
    required super.clientTs,
  });

  @override
  String get type => 'clear';

  @override
  ClearOp withClientTs(int ts) =>
      ClearOp(id: id, userId: userId, layerId: layerId, clientTs: ts);

  @override
  Map<String, Object?> toMap() => baseMap();
}

enum FilterKind {
  blur('高斯模糊'),
  hsl('色相／飽和度'),
  brightnessContrast('亮度／對比'),
  invert('負片'),
  grayscale('灰階'),
  sepia('復古褐色');

  final String label;
  const FilterKind(this.label);
}

/// 濾鏡設定。數值範圍：radius 0..80（像素）；其他 -1..1（hue 是 -180..180 度）。
class FilterSpec {
  final FilterKind kind;
  final double radius;
  final double hue;
  final double saturation;
  final double lightness;
  final double brightness;
  final double contrast;

  const FilterSpec(
    this.kind, {
    this.radius = 8,
    this.hue = 0,
    this.saturation = 0,
    this.lightness = 0,
    this.brightness = 0,
    this.contrast = 0,
  });

  FilterSpec copyWith({
    double? radius,
    double? hue,
    double? saturation,
    double? lightness,
    double? brightness,
    double? contrast,
  }) =>
      FilterSpec(
        kind,
        radius: radius ?? this.radius,
        hue: hue ?? this.hue,
        saturation: saturation ?? this.saturation,
        lightness: lightness ?? this.lightness,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
      );

  Map<String, Object?> toMap() => {
        'kind': kind.name,
        'radius': radius,
        'hue': hue,
        'sat': saturation,
        'light': lightness,
        'bright': brightness,
        'contrast': contrast,
      };

  factory FilterSpec.fromMap(Map<String, Object?> m) => FilterSpec(
        FilterKind.values.firstWhere((k) => k.name == m['kind'],
            orElse: () => throw const FormatException('unknown filter')),
        radius: _d(m['radius'], 8).clamp(0, 80),
        hue: _d(m['hue'], 0).clamp(-180, 180),
        saturation: _d(m['sat'], 0).clamp(-1, 1),
        lightness: _d(m['light'], 0).clamp(-1, 1),
        brightness: _d(m['bright'], 0).clamp(-1, 1),
        contrast: _d(m['contrast'], 0).clamp(-1, 1),
      );
}

enum LayerBlend {
  normal('正常'),
  multiply('色彩增值'),
  screen('濾色'),
  overlay('覆蓋'),
  darken('變暗'),
  lighten('變亮'),
  colorDodge('加亮顏色'),
  colorBurn('加深顏色'),
  hardLight('實光'),
  softLight('柔光'),
  difference('差異化'),
  exclusion('排除'),
  plus('相加'),
  hue('色相'),
  saturation('飽和度'),
  color('顏色'),
  luminosity('明度');

  final String label;
  const LayerBlend(this.label);

  static LayerBlend parse(Object? name) =>
      LayerBlend.values.firstWhere((b) => b.name == name, orElse: () => LayerBlend.normal);
}

class LayerInfo {
  final String id;
  final String name;

  /// 由下往上的排序值（可以是小數，插在兩層中間就不用改其他圖層）。
  final double order;
  final double opacity;
  final LayerBlend blend;
  final bool visible;
  final String createdBy;

  /// 下一圖層剪裁：只顯示在下面那個圖層有顏色的地方。
  final bool clip;

  const LayerInfo({
    required this.id,
    required this.name,
    required this.order,
    this.opacity = 1,
    this.blend = LayerBlend.normal,
    this.visible = true,
    this.createdBy = '',
    this.clip = false,
  });

  LayerInfo copyWith({
    String? name,
    double? order,
    double? opacity,
    LayerBlend? blend,
    bool? visible,
    bool? clip,
  }) =>
      LayerInfo(
        id: id,
        name: name ?? this.name,
        order: order ?? this.order,
        opacity: opacity ?? this.opacity,
        blend: blend ?? this.blend,
        visible: visible ?? this.visible,
        createdBy: createdBy,
        clip: clip ?? this.clip,
      );

  Map<String, Object?> toMap() => {
        'name': name,
        'order': order,
        'opacity': opacity,
        'blend': blend.name,
        'visible': visible,
        'createdBy': createdBy,
        'clip': clip,
      };

  factory LayerInfo.fromMap(String id, Map<String, Object?> m) => LayerInfo(
        id: id,
        name: _s(m['name'], '圖層'),
        order: _d(m['order'], 0),
        opacity: _d(m['opacity'], 1).clamp(0, 1),
        blend: LayerBlend.parse(m['blend']),
        visible: _b(m['visible'], true),
        createdBy: _s(m['createdBy'], ''),
        clip: _b(m['clip'], false),
      );
}

/// 群組共用的匯入筆刷。筆尖與紋理是處理過的 PNG（白色＋透明度），最大 128／256 像素。
class BrushDoc {
  final String id;
  final String name;
  final String userId;
  final BrushParams params;
  final double defaultSize;
  final Uint8List tipPng;
  final Uint8List? grainPng;

  const BrushDoc({
    required this.id,
    required this.name,
    required this.userId,
    required this.params,
    required this.defaultSize,
    required this.tipPng,
    this.grainPng,
  });

  String get tipId => 'g:$id';
  String get grainId => 'g:$id:grain';

  Map<String, Object?> toMap() => {
        'name': name,
        'userId': userId,
        'params': params.toMap(),
        'defaultSize': defaultSize,
        'tip': tipPng,
        if (grainPng != null) 'grain': grainPng,
      };

  static BrushDoc? fromMap(String id, Map<String, Object?> m) {
    final tip = m['tip'];
    if (tip is! Uint8List) return null;
    final grain = m['grain'];
    return BrushDoc(
      id: id,
      name: _s(m['name'], '匯入筆刷'),
      userId: _s(m['userId'], ''),
      params: BrushParams.fromMap(Map<String, Object?>.from(m['params'] as Map? ?? {})),
      defaultSize: _d(m['defaultSize'], 20).clamp(1, 500),
      tipPng: tip,
      grainPng: grain is Uint8List ? grain : null,
    );
  }
}

// ---- 選取範圍、填色 -------------------------------------------------------------

/// 選取範圍（套索圈出來的多邊形）。[invert] 是「反轉選取」：範圍以外才算。
class ClipRegion {
  final List<PaintPoint> polygon;
  final bool invert;

  const ClipRegion(this.polygon, {this.invert = false});

  Map<String, Object?> toMap() => {'clip': encodePoints(polygon), 'clipInv': invert};

  static ClipRegion? fromMap(Map<String, Object?> m) {
    final raw = m['clip'];
    if (raw is! Uint8List) return null;
    final pts = decodePoints(raw);
    if (pts.length < 3) return null;
    return ClipRegion(pts, invert: _b(m['clipInv'], false));
  }
}

/// 填色範圍：整個圖層、一個多邊形（套索）、或一塊點陣範圍（油漆桶）。
sealed class FillRegion {
  const FillRegion();
}

class WholeLayer extends FillRegion {
  const WholeLayer();
}

class PolygonRegion extends FillRegion {
  final List<PaintPoint> points;
  const PolygonRegion(this.points);
}

/// 油漆桶算出來的範圍：一列一列的「從 x 開始、長度 n」，壓縮後存起來。
class MaskRegion extends FillRegion {
  /// 每個矩形 4 個數字：left, top, width, height（上下相同的列已經合併）。
  final List<int> rects;
  const MaskRegion(this.rects);

  int get rectCount => rects.length ~/ 4;

  /// 從每一列的區段建立。[rows] 的第 y 個是那一列的 [start, end) 區段（成對）。
  factory MaskRegion.fromRows(int top, List<List<int>> rows) {
    final out = <int>[];
    // 還在往下延伸的矩形：key 是 (start,end)，value 是 out 裡的索引。
    var open = <(int, int), int>{};
    for (var r = 0; r < rows.length; r++) {
      final y = top + r;
      final next = <(int, int), int>{};
      final row = rows[r];
      for (var i = 0; i + 1 < row.length; i += 2) {
        final key = (row[i], row[i + 1]);
        final idx = open[key];
        if (idx != null) {
          out[idx + 3]++;
          next[key] = idx;
        } else {
          next[key] = out.length;
          out.addAll([row[i], y, row[i + 1] - row[i], 1]);
        }
      }
      open = next;
    }
    return MaskRegion(out);
  }

  Uint8List encode() {
    final b = BytesBuilder();
    void v(int n) {
      // 無號 varint
      while (n >= 0x80) {
        b.addByte((n & 0x7f) | 0x80);
        n >>= 7;
      }
      b.addByte(n);
    }

    v(rectCount);
    for (final n in rects) {
      v(n);
    }
    return Uint8List.fromList(const ZLibEncoder().encodeBytes(b.takeBytes()));
  }

  static MaskRegion decode(Uint8List bytes) {
    final raw = const ZLibDecoder().decodeBytes(bytes);
    var pos = 0;
    int v() {
      var n = 0, shift = 0;
      while (true) {
        final byte = raw[pos++];
        n |= (byte & 0x7f) << shift;
        if (byte < 0x80) return n;
        shift += 7;
      }
    }

    final count = v();
    if (count > 2000000) throw const FormatException('mask too big');
    return MaskRegion([for (var i = 0; i < count * 4; i++) v()]);
  }
}

/// 漸層：從 (x0,y0) 的 [color] 漸變到 (x1,y1) 的 [color2]。
class GradientSpec {
  final double x0, y0, x1, y1;
  final int color2;
  final bool radial;

  const GradientSpec(this.x0, this.y0, this.x1, this.y1, {required this.color2, this.radial = false});

  Map<String, Object?> toMap() =>
      {'x0': x0, 'y0': y0, 'x1': x1, 'y1': y1, 'color2': color2, 'radial': radial};

  factory GradientSpec.fromMap(Map<String, Object?> m) => GradientSpec(
        _d(m['x0'], 0),
        _d(m['y0'], 0),
        _d(m['x1'], 1),
        _d(m['y1'], 1),
        color2: _i(m['color2'], 0),
        radial: _b(m['radial'], false),
      );
}

/// 填色操作：套索填色／擦除、填滿選取範圍、漸層、油漆桶。
class FillOp extends PaintOp {
  final FillRegion region;
  final int color;
  final double opacity;
  final bool eraser;
  final bool alphaLock;

  /// 有的話用漸層，沒有就是單色。
  final GradientSpec? gradient;
  final ClipRegion? clip;

  const FillOp({
    required super.id,
    required super.userId,
    required super.layerId,
    required super.clientTs,
    required this.region,
    required this.color,
    this.opacity = 1,
    this.eraser = false,
    this.alphaLock = false,
    this.gradient,
    this.clip,
  });

  @override
  String get type => 'fill';

  @override
  FillOp withClientTs(int ts) => FillOp(
        id: id,
        userId: userId,
        layerId: layerId,
        clientTs: ts,
        region: region,
        color: color,
        opacity: opacity,
        eraser: eraser,
        alphaLock: alphaLock,
        gradient: gradient,
        clip: clip,
      );

  @override
  Map<String, Object?> toMap() => {
        ...baseMap(),
        ...switch (region) {
          WholeLayer() => {'region': 'all'},
          PolygonRegion(:final points) => {'region': 'polygon', 'shape': encodePoints(points)},
          final MaskRegion m => {'region': 'mask', 'shape': m.encode()},
        },
        'color': color,
        'opacity': opacity,
        'eraser': eraser,
        'alphaLock': alphaLock,
        if (gradient != null) 'gradient': gradient!.toMap(),
        ...?clip?.toMap(),
      };

  static FillOp? fromMap(String id, String userId, String layerId, int ts, Map<String, Object?> m) {
    final shape = m['shape'];
    final FillRegion region;
    switch (m['region']) {
      case 'all':
        region = const WholeLayer();
      case 'polygon':
        if (shape is! Uint8List) return null;
        final pts = decodePoints(shape);
        if (pts.length < 3) return null;
        region = PolygonRegion(pts);
      case 'mask':
        if (shape is! Uint8List) return null;
        region = MaskRegion.decode(shape);
      default:
        return null;
    }
    final g = m['gradient'];
    return FillOp(
      id: id,
      userId: userId,
      layerId: layerId,
      clientTs: ts,
      region: region,
      color: _i(m['color'], 0xFF000000),
      opacity: _d(m['opacity'], 1).clamp(0, 1),
      eraser: _b(m['eraser'], false),
      alphaLock: _b(m['alphaLock'], false),
      gradient: g is Map ? GradientSpec.fromMap(Map<String, Object?>.from(g)) : null,
      clip: ClipRegion.fromMap(m),
    );
  }
}

// ---- 移動變形、液化、圖片 -------------------------------------------------------

/// 移動目前圖層（或選取範圍）的內容：以 (cx, cy) 為中心縮放、旋轉、翻轉，再位移 (dx, dy)。
class TransformSpec {
  final double dx, dy, scale, rotation, cx, cy;
  final bool flipX;

  const TransformSpec({
    this.dx = 0,
    this.dy = 0,
    this.scale = 1,
    this.rotation = 0,
    required this.cx,
    required this.cy,
    this.flipX = false,
  });

  bool get isIdentity => dx == 0 && dy == 0 && scale == 1 && rotation == 0 && !flipX;

  TransformSpec copyWith({double? dx, double? dy, double? scale, double? rotation, bool? flipX}) =>
      TransformSpec(
        dx: dx ?? this.dx,
        dy: dy ?? this.dy,
        scale: scale ?? this.scale,
        rotation: rotation ?? this.rotation,
        cx: cx,
        cy: cy,
        flipX: flipX ?? this.flipX,
      );

  Map<String, Object?> toMap() => {
        'dx': dx,
        'dy': dy,
        'scale': scale,
        'rot': rotation,
        'cx': cx,
        'cy': cy,
        'flipX': flipX,
      };

  factory TransformSpec.fromMap(Map<String, Object?> m) => TransformSpec(
        dx: _d(m['dx'], 0),
        dy: _d(m['dy'], 0),
        scale: _d(m['scale'], 1).clamp(0.01, 50),
        rotation: _d(m['rot'], 0),
        cx: _d(m['cx'], 0),
        cy: _d(m['cy'], 0),
        flipX: _b(m['flipX'], false),
      );

  /// 把一個點照這個變形移過去（選取範圍跟著移動用）。
  PaintPoint apply(PaintPoint p) {
    var x = (p.x - cx) * scale * (flipX ? -1 : 1);
    var y = (p.y - cy) * scale;
    final c = _cos(rotation), s = _sin(rotation);
    return PaintPoint(x * c - y * s + cx + dx, x * s + y * c + cy + dy, p.p);
  }
}

double _cos(double a) => math.cos(a);
double _sin(double a) => math.sin(a);

class TransformOp extends PaintOp {
  final TransformSpec spec;

  /// 只移動選取範圍裡的東西（沒有選取時整個圖層一起動）。
  final ClipRegion? clip;

  const TransformOp({
    required super.id,
    required super.userId,
    required super.layerId,
    required super.clientTs,
    required this.spec,
    this.clip,
  });

  @override
  String get type => 'transform';

  @override
  TransformOp withClientTs(int ts) =>
      TransformOp(id: id, userId: userId, layerId: layerId, clientTs: ts, spec: spec, clip: clip);

  @override
  Map<String, Object?> toMap() => {...baseMap(), 'transform': spec.toMap(), ...?clip?.toMap()};
}

enum LiquifyMode {
  push('推'),
  expand('膨脹'),
  pinch('收縮');

  final String label;
  const LiquifyMode(this.label);
}

/// 液化：用筆刷把圖層的內容推動、膨脹、收縮（跟 Clip Studio 的液化一樣）。
class LiquifyOp extends PaintOp {
  final List<PaintPoint> points;
  final double radius;
  final double strength;
  final LiquifyMode mode;

  const LiquifyOp({
    required super.id,
    required super.userId,
    required super.layerId,
    required super.clientTs,
    required this.points,
    required this.radius,
    required this.strength,
    required this.mode,
  });

  @override
  String get type => 'liquify';

  @override
  LiquifyOp withClientTs(int ts) => LiquifyOp(
        id: id,
        userId: userId,
        layerId: layerId,
        clientTs: ts,
        points: points,
        radius: radius,
        strength: strength,
        mode: mode,
      );

  @override
  Map<String, Object?> toMap() => {
        ...baseMap(),
        'points': encodePoints(points),
        'radius': radius,
        'strength': strength,
        'mode': mode.name,
      };
}

/// 匯入的圖片，貼在 (x, y)，大小 w × h。圖片本身存在 Storage，這裡只記網址。
class ImageOp extends PaintOp {
  final String url;
  final double x, y, w, h;

  const ImageOp({
    required super.id,
    required super.userId,
    required super.layerId,
    required super.clientTs,
    required this.url,
    required this.x,
    required this.y,
    required this.w,
    required this.h,
  });

  @override
  String get type => 'image';

  @override
  ImageOp withClientTs(int ts) => ImageOp(
        id: id,
        userId: userId,
        layerId: layerId,
        clientTs: ts,
        url: url,
        x: x,
        y: y,
        w: w,
        h: h,
      );

  @override
  Map<String, Object?> toMap() => {...baseMap(), 'url': url, 'x': x, 'y': y, 'w': w, 'h': h};
}
