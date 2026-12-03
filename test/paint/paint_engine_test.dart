import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:art_platform/paint/brushes.dart';
import 'package:art_platform/paint/dabs.dart';
import 'package:art_platform/paint/flood.dart';
import 'package:art_platform/paint/import/bplist.dart';
import 'package:art_platform/paint/import/brush_import.dart';
import 'package:art_platform/paint/model.dart';
import 'package:art_platform/paint/render.dart';
import 'package:flutter_test/flutter_test.dart';

// 用 Python plistlib 產生的 NSKeyedArchiver 檔（跟 Procreate 的 Brush.archive 同格式）。
const _plistB64 =
    'YnBsaXN0MDDUAQIDBAUGHB9ZJGFyY2hpdmVyWCRvYmplY3RzVCR0b3BYJHZlcnNpb25fEA9OU0tleWVkQXJjaGl2ZXKkBwgVFlUkbnVsbNYJCgsMDQ4PEBESExRWJGNsYXNzXxAUZHluYW1pY3NQcmVzc3VyZVNpemVUbmFtZVlwYWludFNpemVbcGxvdFNwYWNpbmdec2hhcGVSYW5kb21pc2WAAyM/7MzMzMzMzYACIz/JmZmZmZmaIz/QAAAAAAAACVhUZXN0IElua9IXGBkaWCRjbGFzc2VzWiRjbGFzc25hbWWiGhtbU2lsaWNhQnJ1c2hYTlNPYmplY3TRHR5Ucm9vdIABEgABhqAACAARABsAJAApADIARABJAE8AXABjAHoAfwCJAJUApACmAK8AsQC6AMMAxADNANIA2wDmAOkA9QD+AQEBBgEIAAAAAAAAAgEAAAAAAAAAIAAAAAAAAAAAAAAAAAAAAQ0=';

// 4x4，中間 2x2 白、外圈黑。
const _pngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAYAAACp8Z5+AAAAFklEQVR4nGNgYGD4j4YZ/sMAbgFkDACiyxvlPRTPyQAAAABJRU5ErkJggg==';

List<PaintPoint> _line(int n) => [
      for (var i = 0; i < n; i++) PaintPoint(100 + i * 7.3, 200 + i * 2.1, (i % 10) / 10).quantized(),
    ];

void main() {
  group('資料格式', () {
    test('點列壓縮後再解開完全一樣', () {
      final pts = _line(50);
      expect(decodePoints(encodePoints(pts)), pts);
    });

    test('筆畫 toMap / fromMap 來回一樣', () {
      final op = StrokeOp(
        id: 'abc',
        userId: 'u1',
        layerId: 'base',
        clientTs: 123,
        brush: const BrushParams(tip: 'builtin:pencil', grain: 'builtin:paper', scatter: 0.3),
        color: 0xFF112233,
        size: 12.5,
        opacity: 0.7,
        eraser: false,
        alphaLock: true,
        seed: 99,
        points: _line(20),
      );
      final back = PaintOp.fromMap('abc', op.toMap()) as StrokeOp;
      expect(back.points, op.points);
      expect(back.brush.toMap(), op.brush.toMap());
      expect(back.color, op.color);
      expect(back.alphaLock, isTrue);
      expect(back.seed, 99);
    });

    test('濾鏡、清空也能還原；壞資料回傳 null', () {
      const f = FilterOp(
        id: 'f',
        userId: 'u',
        layerId: 'l',
        clientTs: 1,
        filter: FilterSpec(FilterKind.hsl, hue: 40, saturation: -0.5),
      );
      final back = PaintOp.fromMap('f', f.toMap()) as FilterOp;
      expect(back.filter.kind, FilterKind.hsl);
      expect(back.filter.hue, 40);
      expect(PaintOp.fromMap('c', const ClearOp(id: 'c', userId: 'u', layerId: 'l', clientTs: 2).toMap()),
          isA<ClearOp>());
      expect(PaintOp.fromMap('x', {'type': 'stroke', 'points': 'garbage'}), isNull);
      expect(PaintOp.fromMap('x', {'type': 'filter', 'filter': {'kind': 'nope'}}), isNull);
    });

    test('排序：先比時間，同時間比 id（每支手機順序一樣）', () {
      const a = ClearOp(id: 'b', userId: '', layerId: '', clientTs: 5);
      const b = ClearOp(id: 'a', userId: '', layerId: '', clientTs: 5);
      const c = ClearOp(id: 'z', userId: '', layerId: '', clientTs: 1);
      final list = [a, b, c]..sort(PaintOp.compare);
      expect(list.map((o) => o.id), ['z', 'a', 'b']);
    });
  });

  group('筆刷引擎', () {
    DabGenerator gen(int seed) =>
        DabGenerator(params: const BrushParams(scatter: 0.5, sizeJitter: 0.3, rotationJitter: 1), baseSize: 20, seed: seed);

    test('同樣的點與種子，產生的印子完全一樣（別人看到的跟我一樣）', () {
      final a = gen(7)
        ..addAll(_line(60))
        ..finish();
      // 模擬即時同步：點分好幾批到。
      final b = gen(7);
      final pts = _line(60);
      for (var i = 0; i < pts.length; i += 13) {
        b.addAll(pts.skip(i).take(13));
      }
      b.finish();
      expect(b.dabs.toList(), a.dabs.toList());

      final c = gen(8)
        ..addAll(_line(60))
        ..finish();
      expect(c.dabs.toList(), isNot(a.dabs.toList()));
    });

    test('間距：100px 的線、10px 筆、間距 0.1 → 大約 100 個印子', () {
      final g = DabGenerator(
        params: const BrushParams(spacing: 0.1, sizePressure: 0),
        baseSize: 10,
        seed: 1,
      )
        ..addAll([const PaintPoint(0, 0, 1), const PaintPoint(50, 0, 1), const PaintPoint(100, 0, 1)])
        ..finish();
      expect(g.dabs.length, inInclusiveRange(95, 105));
    });

    test('只點一下也會有一個印子', () {
      final g = DabGenerator(params: const BrushParams(), baseSize: 10, seed: 1)
        ..add(const PaintPoint(5, 5, 1))
        ..finish();
      expect(g.dabs.length, 1);
    });

    test('壓力影響大小', () {
      final g = DabGenerator(
        params: const BrushParams(sizePressure: 1, minSize: 0),
        baseSize: 40,
        seed: 1,
      )
        ..addAll([const PaintPoint(0, 0, 0.1), const PaintPoint(200, 0, 1)])
        ..finish();
      expect(g.dabs.size(0), lessThan(g.dabs.size(g.dabs.length - 1) / 2));
    });

    test('手抖修正輸出的點已量化，而且會補到筆停下的位置', () {
      final s = StrokeSmoother(streamline: 0.8);
      final out = <PaintPoint>[];
      for (var i = 0; i <= 20; i++) {
        out.addAll(s.add(i * 10.0 + 0.13, 0, 1));
      }
      out.addAll(s.finish(200.13, 0, 1));
      expect(out.every((p) => p == p.quantized()), isTrue);
      expect(out.last.x, closeTo(200.13, 0.2));
    });
  });

  group('筆刷匯入', () {
    test('讀二進位 plist（NSKeyedArchiver）', () {
      final root = unarchiveRoot(parseBinaryPlist(base64Decode(_plistB64)));
      expect(root['name'], 'Test Ink');
      expect(root['plotSpacing'], 0.25);
      expect(root['shapeRandomise'], isTrue);
    });

    test('不是 plist 會丟 FormatException', () {
      expect(() => parseBinaryPlist(Uint8List.fromList(List.filled(64, 1))), throwsFormatException);
    });

    test('Procreate 參數對應', () {
      final m = mapProcreateParams({'plotSpacing': 0.25, 'dynamicsPressureSize': 0.9, 'shapeRandomise': true});
      expect(m.params.spacing, 0.25);
      expect(m.params.sizePressure, 0.9);
      expect(m.params.rotationJitter, 1);
    });

    test('從檔案裡挖出內嵌的 PNG（Clip Studio .sut 用）', () {
      final png = base64Decode(_pngB64);
      final blob = Uint8List.fromList([...List.filled(100, 7), ...png, ...List.filled(50, 3), ...png, 1, 2]);
      final found = extractEmbeddedPngs(blob);
      expect(found.length, 2);
      expect(found.first, png);
    });

    test('筆尖遮罩：黑底白筆尖 → 白色那裡有顏色；白底黑筆尖 → 黑色那裡有顏色', () {
      Uint8List img(int bg, int fg) {
        final px = Uint8List(4 * 4 * 4);
        for (var y = 0; y < 4; y++) {
          for (var x = 0; x < 4; x++) {
            final v = (x >= 1 && x <= 2 && y >= 1 && y <= 2) ? fg : bg;
            px.setAll((y * 4 + x) * 4, [v, v, v, 255]);
          }
        }
        return px;
      }

      final a = computeMask(img(0, 255), 4, 4, mode: MaskMode.auto);
      expect(a[5], 255);
      expect(a[0], 0);
      final b = computeMask(img(255, 0), 4, 4, mode: MaskMode.auto);
      expect(b[5], 255);
      expect(b[0], 0);
    });

    test('不支援的格式給中文錯誤訊息', () async {
      await expectLater(importBrushFile('x.abr', Uint8List(4)), throwsFormatException);
      await expectLater(importBrushFile('x.txt', Uint8List(4)), throwsFormatException);
      await expectLater(importBrushFile('x.brush', Uint8List.fromList(utf8.encode('not zip'))),
          throwsFormatException);
    });

    test('zip 裡沒有 Brush.archive 會說找不到', () async {
      final zip = Archive()..addFile(ArchiveFile.bytes('readme.txt', utf8.encode('hi')));
      final bytes = Uint8List.fromList(ZipEncoder().encode(zip));
      await expectLater(importBrushFile('x.brushset', bytes), throwsFormatException);
    });
  });

  group('填色、選取', () {
    test('填色操作 toMap / fromMap 來回一樣（套索、漸層、選取範圍）', () {
      const clip = ClipRegion([PaintPoint(1, 1, 0), PaintPoint(50, 1, 0), PaintPoint(20, 40, 0)], invert: true);
      const op = FillOp(
        id: 'f1',
        userId: 'u',
        layerId: 'L',
        clientTs: 5,
        region: PolygonRegion([PaintPoint(0, 0, 0), PaintPoint(10, 0, 0), PaintPoint(5, 8, 0)]),
        color: 0xFF112233,
        opacity: 0.5,
        gradient: GradientSpec(0, 0, 10, 10, color2: 0x00112233, radial: true),
        clip: clip,
      );
      final back = PaintOp.fromMap('f1', op.toMap()) as FillOp;
      expect((back.region as PolygonRegion).points, (op.region as PolygonRegion).points);
      expect(back.gradient!.radial, isTrue);
      expect(back.clip!.invert, isTrue);
      expect(back.clip!.polygon.length, 3);
      expect(back.opacity, 0.5);
    });

    test('油漆桶：只填滿封閉範圍，而且會往外擴一點', () {
      // 20x20 白底，中間一個黑框（5..14），點框內。
      const w = 20, h = 20;
      final px = Uint8List(w * h * 4)..fillRange(0, w * h * 4, 255);
      for (var i = 5; i <= 14; i++) {
        for (final (x, y) in [(i, 5), (i, 14), (5, i), (14, i)]) {
          final o = (y * w + x) * 4;
          px[o] = px[o + 1] = px[o + 2] = 0;
        }
      }
      final inside = floodFill(FloodRequest(rgba: px, width: w, height: h, x: 10, y: 10, expand: 0))!;
      var area = 0;
      for (var i = 0; i < inside.rects.length; i += 4) {
        area += inside.rects[i + 2] * inside.rects[i + 3];
      }
      expect(area, 8 * 8, reason: '框內 6..13');

      final grown = floodFill(FloodRequest(rgba: px, width: w, height: h, x: 10, y: 10, expand: 1))!;
      var area2 = 0;
      for (var i = 0; i < grown.rects.length; i += 4) {
        area2 += grown.rects[i + 2] * grown.rects[i + 3];
      }
      expect(area2, 10 * 10, reason: '擴 1px 蓋到框線');

      // 壓縮後再解開一樣。
      expect(MaskRegion.decode(grown.encode()).rects, grown.rects);
    });

    test('內建筆刷 id 不重複、每個分類都有筆', () {
      final ids = builtinBrushes.map((b) => b.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final c in BrushCategory.values) {
        expect(builtinBrushes.where((b) => b.category == c), isNotEmpty, reason: c.label);
      }
    });
  });

  group('移動、液化、圖片', () {
    test('移動、液化、圖片操作 toMap / fromMap 來回一樣', () {
      const t = TransformOp(
        id: 't',
        userId: 'u',
        layerId: 'L',
        clientTs: 1,
        spec: TransformSpec(dx: 10, dy: -5, scale: 1.5, rotation: 0.3, cx: 100, cy: 50, flipX: true),
      );
      final t2 = PaintOp.fromMap('t', t.toMap()) as TransformOp;
      expect(t2.spec.scale, 1.5);
      expect(t2.spec.flipX, isTrue);
      expect(t2.spec.apply(const PaintPoint(100, 50, 0)).x, 110, reason: '中心點只會位移');

      const l = LiquifyOp(
        id: 'l',
        userId: 'u',
        layerId: 'L',
        clientTs: 2,
        points: [PaintPoint(10, 10, 0.5), PaintPoint(30, 10, 0.5)],
        radius: 40,
        strength: 0.7,
        mode: LiquifyMode.expand,
      );
      final l2 = PaintOp.fromMap('l', l.toMap()) as LiquifyOp;
      expect(l2.mode, LiquifyMode.expand);
      expect(l2.points.length, 2);

      const i = ImageOp(id: 'i', userId: 'u', layerId: 'L', clientTs: 3, url: 'mem:x', x: 1, y: 2, w: 30, h: 40);
      final i2 = PaintOp.fromMap('i', i.toMap()) as ImageOp;
      expect((i2.url, i2.w, i2.h), ('mem:x', 30.0, 40.0));
    });

    test('液化：一點一點套用和一次套用全部結果一樣（每支手機一樣）', () {
      final pts = [for (var k = 0; k < 20; k++) PaintPoint(100.0 + k * 5, 80.0 + k * 2, 0.5)];
      final a = LiquifyMesh(400, 300)..apply(pts, 50, 0.6, LiquifyMode.push);
      final b = LiquifyMesh(400, 300);
      for (var k = 1; k <= pts.length; k++) {
        b.apply(pts.sublist(0, k), 50, 0.6, LiquifyMode.push, from: k - 1);
      }
      expect(b.pos, a.pos);
      expect(a.pos, isNot(equals(a.tex)), reason: '有推動到');
    });
  });
}
