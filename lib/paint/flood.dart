// 油漆桶：從點的位置往外找顏色相近、連在一起的範圍。
//
// 只有按油漆桶的那個人算一次，算出來的範圍（MaskRegion）存進操作裡，
// 其他人直接照範圍填色，不用重算，所以大家結果一樣。純 Dart，可以丟到背景執行。

import 'dart:typed_data';

import 'model.dart';

class FloodRequest {
  /// 畫面的 RGBA（未預乘），width * height * 4。
  final Uint8List rgba;
  final int width;
  final int height;
  final int x;
  final int y;

  /// 顏色容許差異 0..1。
  final double tolerance;

  /// 範圍往外擴幾個像素（蓋到線稿底下，才不會留白邊）。
  final int expand;

  const FloodRequest({
    required this.rgba,
    required this.width,
    required this.height,
    required this.x,
    required this.y,
    this.tolerance = 0.1,
    this.expand = 2,
  });
}

/// 算不出範圍（點在畫布外）回傳 null。
MaskRegion? floodFill(FloodRequest r) {
  final w = r.width, h = r.height, px = r.rgba;
  if (r.x < 0 || r.y < 0 || r.x >= w || r.y >= h) return null;
  final start = (r.y * w + r.x) * 4;
  final tr = px[start], tg = px[start + 1], tb = px[start + 2], ta = px[start + 3];
  final tol = (r.tolerance.clamp(0.0, 1.0) * 255).round();

  bool match(int i) {
    final o = i * 4;
    return (px[o] - tr).abs() <= tol &&
        (px[o + 1] - tg).abs() <= tol &&
        (px[o + 2] - tb).abs() <= tol &&
        (px[o + 3] - ta).abs() <= tol;
  }

  var mask = Uint8List(w * h);
  // 掃描線填充：一次處理一整段，比一格一格快很多。
  final stack = <int>[r.y * w + r.x];
  var minY = r.y, maxY = r.y;
  while (stack.isNotEmpty) {
    final i = stack.removeLast();
    if (mask[i] != 0) continue;
    final y = i ~/ w;
    var l = i - y * w, rr = l;
    while (l > 0 && mask[y * w + l - 1] == 0 && match(y * w + l - 1)) {
      l--;
    }
    while (rr < w - 1 && mask[y * w + rr + 1] == 0 && match(y * w + rr + 1)) {
      rr++;
    }
    if (y < minY) minY = y;
    if (y > maxY) maxY = y;
    for (var x = l; x <= rr; x++) {
      mask[y * w + x] = 1;
    }
    for (final ny in [y - 1, y + 1]) {
      if (ny < 0 || ny >= h) continue;
      var inRun = false;
      for (var x = l; x <= rr; x++) {
        final j = ny * w + x;
        final ok = mask[j] == 0 && match(j);
        if (ok && !inRun) stack.add(j);
        inRun = ok;
      }
    }
  }

  final k = r.expand.clamp(0, 8);
  if (k > 0) {
    mask = _dilate(mask, w, h, k, minY, maxY);
    minY = (minY - k).clamp(0, h - 1);
    maxY = (maxY + k).clamp(0, h - 1);
  }

  final rows = <List<int>>[];
  for (var y = minY; y <= maxY; y++) {
    final row = <int>[];
    var x = 0;
    final base = y * w;
    while (x < w) {
      if (mask[base + x] == 0) {
        x++;
        continue;
      }
      final s = x;
      while (x < w && mask[base + x] != 0) {
        x++;
      }
      row
        ..add(s)
        ..add(x);
    }
    rows.add(row);
  }
  return MaskRegion.fromRows(minY, rows);
}

/// 正方形擴張：先橫向、再直向，各用滑動視窗。
Uint8List _dilate(Uint8List m, int w, int h, int k, int minY, int maxY) {
  final tmp = Uint8List(w * h);
  for (var y = minY; y <= maxY; y++) {
    final base = y * w;
    var count = 0;
    // 視窗 [x-k, x+k]
    for (var x = 0; x < k && x < w; x++) {
      count += m[base + x];
    }
    for (var x = 0; x < w; x++) {
      if (x + k < w) count += m[base + x + k];
      if (x - k - 1 >= 0) count -= m[base + x - k - 1];
      if (count > 0) tmp[base + x] = 1;
    }
  }
  final out = Uint8List(w * h);
  final y0 = (minY - k).clamp(0, h - 1), y1 = (maxY + k).clamp(0, h - 1);
  for (var x = 0; x < w; x++) {
    var count = 0;
    for (var y = y0; y < y0 + k && y < h; y++) {
      count += tmp[y * w + x];
    }
    for (var y = y0; y <= y1; y++) {
      if (y + k < h) count += tmp[(y + k) * w + x];
      if (y - k - 1 >= 0) count -= tmp[(y - k - 1) * w + x];
      if (count > 0) out[y * w + x] = 1;
    }
  }
  return out;
}
