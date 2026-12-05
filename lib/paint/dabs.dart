// 筆刷引擎的數學部分：把點列變成一個個筆尖印子（dab）。
//
// 整個過程是「決定性」的：同樣的點、參數、亂數種子，在每支手機上算出來的印子都一樣。
// 這就是別人看到的畫面跟你一模一樣的原因。純 Dart，不碰畫圖，可以單元測試。

import 'dart:math' as math;
import 'dart:typed_data';

import 'model.dart';

/// 固定種子的亂數（xorshift32）。不用 dart:math 的 Random，因為各平台實作不保證一樣。
class SeededRandom {
  int _state;

  SeededRandom(int seed) : _state = (seed & 0x7fffffff) == 0 ? 0x2545F491 : seed & 0xffffffff;

  /// 0（含）到 1（不含）。
  double next() {
    var x = _state;
    x ^= (x << 13) & 0xffffffff;
    x ^= x >> 17;
    x ^= (x << 5) & 0xffffffff;
    _state = x & 0xffffffff;
    return _state / 4294967296.0;
  }
}

/// 一串筆尖印子。每個 5 個數字：x, y, size, angle(弧度), alpha。
class DabList {
  final List<double> _data = [];

  int get length => _data.length ~/ 5;
  double x(int i) => _data[i * 5];
  double y(int i) => _data[i * 5 + 1];
  double size(int i) => _data[i * 5 + 2];
  double angle(int i) => _data[i * 5 + 3];
  double alpha(int i) => _data[i * 5 + 4];

  void add(double x, double y, double size, double angle, double alpha) {
    _data
      ..add(x)
      ..add(y)
      ..add(size)
      ..add(angle)
      ..add(alpha);
  }

  /// 外框（含筆尖大小），沒有印子時回傳 null。格式 [left, top, right, bottom]。
  List<double>? bounds() {
    if (length == 0) return null;
    var l = double.infinity, t = double.infinity;
    var r = -double.infinity, b = -double.infinity;
    for (var i = 0; i < length; i++) {
      // 旋轉過的筆尖最遠到半徑 * √2。
      final half = size(i) * 0.75;
      l = math.min(l, x(i) - half);
      t = math.min(t, y(i) - half);
      r = math.max(r, x(i) + half);
      b = math.max(b, y(i) + half);
    }
    return [l, t, r, b];
  }

  Float64List toList() => Float64List.fromList(_data);
}

/// 一邊收點一邊產生印子。畫的人和看的人都用它，所以兩邊結果相同。
///
/// 路徑用「中點二次曲線」：點 i 當控制點，從 (i-1,i) 中點連到 (i,i+1) 中點，線條會很順。
class DabGenerator {
  final BrushParams params;
  final double baseSize;
  final SeededRandom _rng;
  final DabList dabs = DabList();
  final List<PaintPoint> points = [];

  /// 離下一個印子還要走多遠。0 表示馬上印（筆畫的第一個印子）。
  double _toNext = 0;

  DabGenerator({required this.params, required this.baseSize, required int seed})
      : _rng = SeededRandom(seed);

  bool _finished = false;
  bool get finished => _finished;

  void addAll(Iterable<PaintPoint> pts) {
    for (final p in pts) {
      add(p);
    }
  }

  void add(PaintPoint p) {
    if (_finished) return;
    points.add(p);
    final n = points.length;
    if (n == 2) {
      _line(points[0], _mid(points[0], points[1]));
    } else if (n > 2) {
      _quad(_mid(points[n - 3], points[n - 2]), points[n - 2], _mid(points[n - 2], points[n - 1]));
    }
  }

  /// 收尾：補上最後半段。只有一個點時印一個點。
  void finish() {
    if (_finished) return;
    _finished = true;
    final n = points.length;
    if (n == 0) return;
    if (n == 1) {
      _emit(points[0].x, points[0].y, points[0].p, 0);
      return;
    }
    _line(_mid(points[n - 2], points[n - 1]), points[n - 1]);
  }

  static PaintPoint _mid(PaintPoint a, PaintPoint b) =>
      PaintPoint((a.x + b.x) / 2, (a.y + b.y) / 2, (a.p + b.p) / 2);

  void _quad(PaintPoint a, PaintPoint c, PaintPoint b) {
    final approx = _dist(a, c) + _dist(c, b);
    final steps = (approx / 2).ceil().clamp(1, 64);
    var prev = a;
    for (var s = 1; s <= steps; s++) {
      final t = s / steps;
      final u = 1 - t;
      final next = PaintPoint(
        u * u * a.x + 2 * u * t * c.x + t * t * b.x,
        u * u * a.y + 2 * u * t * c.y + t * t * b.y,
        u * u * a.p + 2 * u * t * c.p + t * t * b.p,
      );
      _line(prev, next);
      prev = next;
    }
  }

  static double _dist(PaintPoint a, PaintPoint b) {
    final dx = b.x - a.x, dy = b.y - a.y;
    return math.sqrt(dx * dx + dy * dy);
  }

  void _line(PaintPoint a, PaintPoint b) {
    final len = _dist(a, b);
    if (len <= 0) {
      if (dabs.length == 0) _emit(a.x, a.y, a.p, 0);
      return;
    }
    final dir = math.atan2(b.y - a.y, b.x - a.x);
    var s = _toNext;
    while (s <= len) {
      final t = s / len;
      final size = _emit(
        a.x + (b.x - a.x) * t,
        a.y + (b.y - a.y) * t,
        a.p + (b.p - a.p) * t,
        dir,
      );
      s += math.max(0.35, params.spacing * size);
    }
    _toNext = s - len;
  }

  /// 印一個筆尖，回傳實際大小（決定下一個間距）。
  double _emit(double x, double y, double p, double dir) {
    // 不管參數如何，每個印子固定抽 4 次亂數，保持順序穩定。
    final r1 = _rng.next(), r2 = _rng.next(), r3 = _rng.next(), r4 = _rng.next();
    final pr = p.clamp(0.0, 1.0);

    var size = baseSize * (1 - params.sizePressure * (1 - pr));
    size = math.max(size, baseSize * params.minSize);
    size *= 1 - params.sizeJitter * r1;

    var alpha = params.flow * (1 - params.opacityPressure * (1 - pr));

    // 太細的筆尖用淡一點代替（不然會斷斷續續）。
    if (size < 1) {
      alpha *= math.max(size, 0.05);
      size = 1;
    }

    var px = x, py = y;
    if (params.scatter > 0) {
      final a = r2 * math.pi * 2;
      final d = r3 * params.scatter * size;
      px += math.cos(a) * d;
      py += math.sin(a) * d;
    }

    var angle = params.angle * math.pi / 180;
    if (params.followDirection) angle += dir;
    angle += (r4 - 0.5) * params.rotationJitter * math.pi * 2;

    dabs.add(px, py, size, angle, alpha.clamp(0.0, 1.0));
    return size;
  }
}

/// 手抖修正（Procreate 的 StreamLine）：輸出位置慢慢追上手指，線條比較穩。
///
/// 輸出的點已經量化，所以本機看到的和送出去的一樣。
class StrokeSmoother {
  /// 0 = 不修正，1 = 最強。
  final double streamline;

  /// 兩點之間至少要差多少像素才收（點太密只會浪費頻寬）。
  final double minDistance;

  double? _x, _y, _p;
  PaintPoint? _lastOut;

  StrokeSmoother({required this.streamline, this.minDistance = 0.75});

  List<PaintPoint> add(double x, double y, double p) {
    if (_x == null) {
      _x = x;
      _y = y;
      _p = p;
      return _out(force: true);
    }
    // 修正越強，線越跟不上筆。最強也保留 30% 跟上，畫快的時候才不會覺得延遲。
    final k = 1 - streamline.clamp(0.0, 1.0) * 0.7;
    _x = _x! + (x - _x!) * k;
    _y = _y! + (y - _y!) * k;
    _p = _p! + (p - _p!) * math.max(k, 0.35);
    return _out();
  }

  /// 收筆時把落後的位置補到筆真正停的地方，避免線尾縮短。
  List<PaintPoint> finish(double x, double y, double p) {
    if (_x == null) return const [];
    final result = <PaintPoint>[];
    final dx = x - _x!, dy = y - _y!;
    final dist = math.sqrt(dx * dx + dy * dy);
    final steps = (dist / 4).ceil().clamp(0, 8);
    final sx = _x!, sy = _y!;
    for (var i = 1; i <= steps; i++) {
      _x = sx + dx * i / steps;
      _y = sy + dy * i / steps;
      result.addAll(_out());
    }
    return result;
  }

  List<PaintPoint> _out({bool force = false}) {
    final q = PaintPoint(_x!, _y!, _p!).quantized();
    final last = _lastOut;
    if (!force && last != null) {
      final dx = q.x - last.x, dy = q.y - last.y;
      if (dx * dx + dy * dy < minDistance * minDistance) return const [];
    }
    _lastOut = q;
    return [q];
  }
}

/// 手指和滑鼠沒有壓力，用速度模擬：畫得快比較細，起筆有一點收尖。
class PressureSimulator {
  double _value = 0.35;
  double? _lastX, _lastY;
  int? _lastTime;

  double update(double screenX, double screenY, int timeMicros) {
    if (_lastX != null) {
      final dt = math.max(1, timeMicros - _lastTime!) / 1000.0;
      final dx = screenX - _lastX!, dy = screenY - _lastY!;
      final speed = math.sqrt(dx * dx + dy * dy) / dt; // 螢幕像素／毫秒
      final target = (1.1 - speed * 0.22).clamp(0.3, 1.0);
      _value += (target - _value) * 0.2;
    }
    _lastX = screenX;
    _lastY = screenY;
    _lastTime = timeMicros;
    return _value;
  }
}
