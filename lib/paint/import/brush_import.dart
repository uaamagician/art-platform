// 匯入外部筆刷。
//
// - Procreate：.brush（單支）、.brushset（一組）。其實是 zip，裡面有
//   Brush.archive（參數，二進位 plist）、Shape.png（筆尖）、Grain.png（紋理）。
//   參數名稱不是官方公開的格式，這裡對應的是常見的幾個，所以是「近似」效果。
// - Clip Studio：.sut 是 SQLite 資料庫，筆尖圖以 PNG 存在裡面。目前只取出筆尖圖，
//   大小、間距等參數先用預設值（要完整讀參數得解析 SQLite，之後再做）。
// - 一般圖片：.png / .jpg 直接當筆尖。

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:archive/archive.dart';

import '../model.dart';
import 'bplist.dart';

class ImportedBrush {
  final String name;
  final BrushParams params;
  final double defaultSize;
  final Uint8List tipPng;
  final Uint8List? grainPng;

  const ImportedBrush({
    required this.name,
    required this.params,
    required this.defaultSize,
    required this.tipPng,
    this.grainPng,
  });
}

class BrushImportResult {
  final List<ImportedBrush> brushes;
  final List<String> notes;

  const BrushImportResult(this.brushes, this.notes);
}

const supportedBrushExtensions = ['brush', 'brushset', 'sut', 'png', 'jpg', 'jpeg'];

/// 依副檔名匯入。不支援或讀不到筆刷時丟 FormatException（訊息可以直接給使用者看）。
Future<BrushImportResult> importBrushFile(String fileName, Uint8List bytes) async {
  final dot = fileName.lastIndexOf('.');
  final ext = dot < 0 ? '' : fileName.substring(dot + 1).toLowerCase();
  final base = dot < 0 ? fileName : fileName.substring(0, dot);
  switch (ext) {
    case 'brush':
    case 'brushset':
    case 'zip':
      return _importProcreate(base, bytes);
    case 'sut':
      return _importClipStudio(base, bytes);
    case 'png':
    case 'jpg':
    case 'jpeg':
      return BrushImportResult([
        ImportedBrush(
          name: base,
          params: const BrushParams(spacing: 0.15, sizePressure: 0.7, minSize: 0.2),
          defaultSize: 40,
          tipPng: await toMaskPng(bytes, maxSize: 256, mode: MaskMode.auto),
        ),
      ], const []);
    case 'abr':
      throw const FormatException('Photoshop 的 .abr 筆刷目前還不支援');
  }
  throw FormatException('不支援 .$ext 檔，可以匯入 .brush、.brushset、.sut 或圖片');
}

// ---- Procreate ----------------------------------------------------------------

Future<BrushImportResult> _importProcreate(String fallbackName, Uint8List bytes) async {
  final Archive zip;
  try {
    zip = ZipDecoder().decodeBytes(bytes);
  } catch (_) {
    throw const FormatException('這個檔案打不開，可能不是 Procreate 筆刷');
  }
  final files = {for (final f in zip.files) if (f.isFile) f.name: f};
  final archives = files.keys.where((n) => _baseName(n).toLowerCase() == 'brush.archive').toList();
  if (archives.isEmpty) throw const FormatException('檔案裡找不到 Procreate 筆刷');

  final brushes = <ImportedBrush>[];
  final notes = <String>[];
  for (final path in archives) {
    final folder = _dirName(path);
    ArchiveFile? find(String prefix) {
      for (final e in files.entries) {
        final name = _baseName(e.key).toLowerCase();
        if (_dirName(e.key) == folder && name.startsWith(prefix) && name.endsWith('.png')) {
          return e.value;
        }
      }
      return null;
    }

    var props = <String, Object?>{};
    try {
      props = unarchiveRoot(parseBinaryPlist(files[path]!.content));
    } catch (_) {
      notes.add('有一支筆刷的參數讀不到，用預設值');
    }

    final shape = find('shape');
    final grain = find('grain');
    final name = (props['name'] is String && (props['name'] as String).trim().isNotEmpty)
        ? (props['name'] as String).trim()
        : (archives.length == 1 ? fallbackName : '$fallbackName ${brushes.length + 1}');

    try {
      final tipPng = shape != null
          ? await toMaskPng(shape.content,
              maxSize: 256, mode: MaskMode.luminance, invert: props['shapeInverted'] == true)
          : await _defaultRoundTip();
      final grainPng = grain != null
          ? await toMaskPng(grain.content,
              maxSize: 256, mode: MaskMode.luminance, invert: props['textureInverted'] == true)
          : null;
      final mapped = mapProcreateParams(props);
      brushes.add(ImportedBrush(
        name: name,
        params: mapped.params,
        defaultSize: mapped.size,
        tipPng: tipPng,
        grainPng: grainPng,
      ));
    } catch (_) {
      notes.add('「$name」的圖片讀不到，略過');
    }
  }
  if (brushes.isEmpty) throw const FormatException('沒有可以匯入的筆刷');
  notes.add('Procreate 的參數是近似對應，效果可能跟原本不完全一樣');
  return BrushImportResult(brushes, notes);
}

/// Procreate 參數 → 我們的參數。數值大多是 0..1。
({BrushParams params, double size}) mapProcreateParams(Map<String, Object?> p) {
  double val(String key, double fallback) {
    final v = p[key];
    return v is num ? v.toDouble() : fallback;
  }

  final rotationRandom = p['shapeRandomise'] == true;
  final spacing = val('plotSpacing', 0.1);
  final paintSize = val('paintSize', 0.15).clamp(0.0, 1.0);
  return (
    params: BrushParams(
      spacing: spacing.clamp(0.02, 2.0),
      scatter: val('plotJitter', 0).clamp(0.0, 2.0),
      sizePressure: val('dynamicsPressureSize', 0.6).clamp(0.0, 1.0),
      opacityPressure: val('dynamicsPressureOpacity', 0).clamp(0.0, 1.0),
      minSize: val('minSize', 0.05).clamp(0.0, 1.0),
      flow: val('paintOpacity', 1).clamp(0.05, 1.0),
      sizeJitter: val('dynamicsJitterSize', 0).clamp(0.0, 1.0),
      rotationJitter: rotationRandom ? 1 : val('dynamicsJitterRotation', 0).clamp(0.0, 1.0),
      followDirection: val('shapeRotation', 0) > 0.5,
      grainScale: 0.3 + val('textureScale', 0.5).clamp(0.0, 1.0) * 2,
    ),
    size: 4 + paintSize * 150,
  );
}

// ---- Clip Studio -------------------------------------------------------------

Future<BrushImportResult> _importClipStudio(String name, Uint8List bytes) async {
  if (bytes.length < 16 || String.fromCharCodes(bytes.sublist(0, 15)) != 'SQLite format 3') {
    throw const FormatException('這個 .sut 檔打不開，可能不是 Clip Studio 筆刷');
  }
  final pngs = extractEmbeddedPngs(bytes);
  Uint8List? tip;
  // 通常最大那張是筆尖素材（小的是圖示）。
  pngs.sort((a, b) => b.length.compareTo(a.length));
  for (final png in pngs) {
    try {
      tip = await toMaskPng(png, maxSize: 256, mode: MaskMode.auto);
      break;
    } catch (_) {
      continue;
    }
  }
  final notes = <String>['Clip Studio 筆刷目前只匯入筆尖形狀，大小、間距等用預設值'];
  if (tip == null) notes.add('檔案裡沒有筆尖圖，用圓形筆尖');
  return BrushImportResult([
    ImportedBrush(
      name: name,
      params: const BrushParams(spacing: 0.1, sizePressure: 0.8, minSize: 0.1),
      defaultSize: 20,
      tipPng: tip ?? await _defaultRoundTip(),
    ),
  ], notes);
}

/// 找出檔案裡所有完整的 PNG（從 PNG 檔頭到 IEND）。
List<Uint8List> extractEmbeddedPngs(Uint8List bytes) {
  const sig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  final out = <Uint8List>[];
  var i = 0;
  while (i + 8 < bytes.length) {
    var match = true;
    for (var k = 0; k < 8; k++) {
      if (bytes[i + k] != sig[k]) {
        match = false;
        break;
      }
    }
    if (!match) {
      i++;
      continue;
    }
    // 依 chunk 長度往下走，直到 IEND。
    var p = i + 8;
    var ok = false;
    while (p + 12 <= bytes.length) {
      final len = (bytes[p] << 24) | (bytes[p + 1] << 16) | (bytes[p + 2] << 8) | bytes[p + 3];
      final type = String.fromCharCodes(bytes.sublist(p + 4, p + 8));
      if (len < 0 || p + 12 + len > bytes.length) break;
      p += 12 + len;
      if (type == 'IEND') {
        ok = true;
        break;
      }
    }
    if (ok) {
      out.add(Uint8List.sublistView(bytes, i, p));
      i = p;
    } else {
      i += 8;
    }
  }
  return out;
}

// ---- 圖片處理 ------------------------------------------------------------------

enum MaskMode {
  /// 白色＝有顏色（Procreate 的做法）。
  luminance,

  /// 有透明度就用透明度；沒有的話看邊框：背景亮就是「黑色＝有顏色」，反之亦然。
  auto,
}

/// 轉成「白色＋透明度」的筆尖圖，縮到最長邊不超過 [maxSize]。
Future<Uint8List> toMaskPng(Uint8List src,
    {required int maxSize, required MaskMode mode, bool invert = false}) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(src);
  final descriptor = await ui.ImageDescriptor.encoded(buffer);
  final w0 = descriptor.width, h0 = descriptor.height;
  if (w0 <= 0 || h0 <= 0) throw const FormatException('bad image');
  final scale = (maxSize / (w0 > h0 ? w0 : h0)).clamp(0.0, 1.0);
  final w = (w0 * scale).round().clamp(1, maxSize), h = (h0 * scale).round().clamp(1, maxSize);
  final codec = await descriptor.instantiateCodec(targetWidth: w, targetHeight: h);
  final frame = await codec.getNextFrame();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  final image = frame.image;
  final data = (await image.toByteData(format: ui.ImageByteFormat.rawStraightRgba))!;
  image.dispose();
  final px = data.buffer.asUint8List();

  final alphaOut = computeMask(px, w, h, mode: mode, invert: invert);
  final rgba = Uint8List(w * h * 4);
  for (var i = 0; i < w * h; i++) {
    rgba[i * 4] = 255;
    rgba[i * 4 + 1] = 255;
    rgba[i * 4 + 2] = 255;
    rgba[i * 4 + 3] = alphaOut[i];
  }
  final out = await _imageFromPixels(rgba, w, h);
  final png = (await out.toByteData(format: ui.ImageByteFormat.png))!;
  out.dispose();
  return png.buffer.asUint8List();
}

/// 從 RGBA 算出每個像素的濃度（0..255）。分出來方便測試。
Uint8List computeMask(Uint8List px, int w, int h, {required MaskMode mode, bool invert = false}) {
  final n = w * h;
  int lum(int i) => ((px[i * 4] * 54 + px[i * 4 + 1] * 183 + px[i * 4 + 2] * 19) >> 8);

  var useAlpha = false;
  var darkIsInk = false;
  if (mode == MaskMode.auto) {
    var translucent = 0;
    for (var i = 0; i < n; i++) {
      if (px[i * 4 + 3] < 250) translucent++;
    }
    useAlpha = translucent > n * 0.02;
    if (!useAlpha) {
      var sum = 0, count = 0;
      for (var x = 0; x < w; x++) {
        sum += lum(x) + lum((h - 1) * w + x);
        count += 2;
      }
      for (var y = 0; y < h; y++) {
        sum += lum(y * w) + lum(y * w + w - 1);
        count += 2;
      }
      darkIsInk = sum / count > 127;
    }
  }

  final out = Uint8List(n);
  for (var i = 0; i < n; i++) {
    final a = px[i * 4 + 3];
    int v;
    if (useAlpha) {
      v = a;
    } else {
      final l = lum(i);
      v = ((darkIsInk ? 255 - l : l) * a) ~/ 255;
    }
    out[i] = invert ? 255 - v : v;
  }
  return out;
}

Future<ui.Image> _imageFromPixels(Uint8List rgba, int w, int h) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(buffer,
      width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  final frame = await codec.getNextFrame();
  codec.dispose();
  descriptor.dispose();
  buffer.dispose();
  return frame.image;
}

Future<Uint8List> _defaultRoundTip() async {
  const s = 64;
  final rgba = Uint8List(s * s * 4);
  for (var y = 0; y < s; y++) {
    for (var x = 0; x < s; x++) {
      final dx = x + 0.5 - s / 2, dy = y + 0.5 - s / 2;
      final d = (dx * dx + dy * dy);
      final r = s / 2 - 1;
      final i = (y * s + x) * 4;
      rgba[i] = rgba[i + 1] = rgba[i + 2] = 255;
      rgba[i + 3] = d <= r * r ? 255 : 0;
    }
  }
  final img = await _imageFromPixels(rgba, s, s);
  final png = (await img.toByteData(format: ui.ImageByteFormat.png))!;
  img.dispose();
  return png.buffer.asUint8List();
}

String _baseName(String path) {
  final i = path.lastIndexOf('/');
  return i < 0 ? path : path.substring(i + 1);
}

String _dirName(String path) {
  final i = path.lastIndexOf('/');
  return i < 0 ? '' : path.substring(0, i);
}
