import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:art_platform/paint/document.dart';
import 'package:art_platform/paint/import/brush_import.dart';
import 'package:art_platform/paint/model.dart';
import 'package:art_platform/paint/sync.dart';
import 'package:art_platform/paint/ui/paint_canvas.dart';
import 'package:art_platform/paint/ui/paint_studio.dart';
import 'package:art_platform/theme/app_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

const _plistB64 =
    'YnBsaXN0MDDUAQIDBAUGHB9ZJGFyY2hpdmVyWCRvYmplY3RzVCR0b3BYJHZlcnNpb25fEA9OU0tleWVkQXJjaGl2ZXKkBwgVFlUkbnVsbNYJCgsMDQ4PEBESExRWJGNsYXNzXxAUZHluYW1pY3NQcmVzc3VyZVNpemVUbmFtZVlwYWludFNpemVbcGxvdFNwYWNpbmdec2hhcGVSYW5kb21pc2WAAyM/7MzMzMzMzYACIz/JmZmZmZmaIz/QAAAAAAAACVhUZXN0IElua9IXGBkaWCRjbGFzc2VzWiRjbGFzc25hbWWiGhtbU2lsaWNhQnJ1c2hYTlNPYmplY3TRHR5Ucm9vdIABEgABhqAACAARABsAJAApADIARABJAE8AXABjAHoAfwCJAJUApACmAK8AsQC6AMMAxADNANIA2wDmAOkA9QD+AQEBBgEIAAAAAAAAAgEAAAAAAAAAIAAAAAAAAAAAAAAAAAAAAQ0=';
const _pngB64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAQAAAAECAYAAACp8Z5+AAAAFklEQVR4nGNgYGD4j4YZ/sMAbgFkDACiyxvlPRTPyQAAAABJRU5ErkJggg==';

void main() {
  testWidgets('A 畫的東西按儲存才送出；復原後再儲存，B 也消失', (tester) async {
    final hub = LoopbackPaintHub();
    final syncA = hub.client('a');
    final a = PaintDocument(sync: syncA, width: 300, height: 400)..attach();
    final b = PaintDocument(sync: hub.client('b'), width: 300, height: 400)..attach();
    final tools = PaintTools();

    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(Brightness.light),
      home: Scaffold(body: PaintStudio(doc: a, tools: tools, view: CanvasView())),
    ));
    await tester.pumpAndSettle();
    expect(a.layers.map((l) => l.name), ['圖層 1']);
    expect(b.layers.length, 1, reason: '圖層馬上同步');

    // 用觸控筆畫兩筆。
    final canvas = find.byType(PaintCanvas);
    final center = tester.getCenter(canvas);
    for (var k = 0; k < 2; k++) {
      final g = await tester.startGesture(center + Offset(0, k * 30.0), kind: PointerDeviceKind.stylus);
      for (var i = 1; i <= 20; i++) {
        await g.moveBy(const Offset(6, 3));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await g.up();
      await tester.pumpAndSettle();
    }
    expect(a.appliedOpCount, 2, reason: '自己看得到');
    expect(b.appliedOpCount, 0, reason: '還沒儲存，別人看不到');
    expect(a.unsavedCount, 2);
    expect(syncA.writes, 0, reason: '畫的時候完全不寫資料庫');

    // 還沒儲存就復原：直接消失，不用寫資料庫。
    a.undo();
    await tester.pump();
    expect(a.unsavedCount, 1);

    await tester.tap(find.text('儲存 1'));
    await tester.pumpAndSettle();
    expect(b.appliedOpCount, 1);
    expect(b.layerImage('base'), isNotNull);
    expect(a.hasUnsaved, isFalse);
    expect(syncA.writes, 1);

    // 儲存過的再復原：自己先消失，儲存後別人才消失。
    a.undo();
    await tester.pump();
    expect(a.appliedOpCount, 0);
    expect(b.appliedOpCount, 1);
    await a.save();
    await tester.pumpAndSettle();
    expect(b.appliedOpCount, 0);
    expect(b.layerImage('base'), isNull);

    a.redo();
    await a.save();
    await tester.pumpAndSettle();
    expect(b.appliedOpCount, 1);

    a.dispose();
    b.dispose();
    tools.dispose();
  });

  testWidgets('對稱尺規一次畫兩筆，復原一次就全部收回', (tester) async {
    final hub = LoopbackPaintHub();
    final a = PaintDocument(sync: hub.client('a'), width: 200, height: 200)..attach();
    await tester.pump();
    await tester.pump();
    final tools = PaintTools()..setSymmetry(true);
    a.beginStroke(const PaintPoint(20, 50, 0.5), tools);
    a.extendStroke(const [PaintPoint(40, 60, 0.5), PaintPoint(60, 70, 0.5)]);
    a.endStroke();
    expect(a.appliedOpCount, 2);
    a.undo();
    expect(a.appliedOpCount, 0);

    // 尺規移到 (50, 100)、改成水平線：點對稱到上下另一邊。
    tools.setSymmetryAxis(center: const Offset(50, 100), angle: 0);
    a.beginStroke(const PaintPoint(30, 80, 0.5), tools);
    a.endStroke();
    a.redo();
    await a.save();
    a.dispose();
  });

  test('對稱尺規：任意位置、角度都對稱到另一邊', () {
    final tools = PaintTools()..setSymmetryAxis(center: const Offset(50, 100), angle: 0);
    expect(tools.symmetryCenter, const Offset(50, 100));
    // 水平軸 y = 100：(30, 80) 的對稱點是 (30, 120)。
    final a = math.cos(tools.symmetryAngle), b = math.sin(tools.symmetryAngle);
    const p = Offset(30, 80), c = Offset(50, 100);
    final v = p - c;
    final dot = v.dx * a + v.dy * b;
    final m = c + Offset(2 * dot * a, 2 * dot * b) - v;
    expect(m.dx, closeTo(30, 1e-9));
    expect(m.dy, closeTo(120, 1e-9));
    tools.dispose();
  });

  testWidgets('圖層、剪裁、濾鏡、清空、填色都會同步', (tester) async {
    final hub = LoopbackPaintHub();
    final a = PaintDocument(sync: hub.client('a'), width: 100, height: 100)..attach();
    final b = PaintDocument(sync: hub.client('b'), width: 100, height: 100)..attach();
    final tools = PaintTools();
    await tester.pump();
    await tester.pump();

    a.addLayer();
    await tester.pump();
    expect(b.layers.length, 2);
    final top = a.currentLayerId!;

    a.updateLayer(a.layers.last.copyWith(clip: true));
    await tester.pump();
    expect(b.layers.last.clip, isTrue);

    a.moveLayer(top, 0);
    await tester.pump();
    expect(b.layers.first.id, top);

    a.updateLayer(a.layers.first.copyWith(blend: LayerBlend.multiply, opacity: 0.5));
    await tester.pump();
    expect(b.layers.first.blend, LayerBlend.multiply);
    expect(b.layers.first.opacity, 0.5);

    a.selectLayer(top);
    a.setSelection(const [PaintPoint(10, 10, 0), PaintPoint(90, 10, 0), PaintPoint(50, 90, 0)]);
    expect(a.fillSelection(tools), isTrue);
    expect(a.lassoFill(const [PaintPoint(0, 0, 0), PaintPoint(30, 0, 0), PaintPoint(0, 30, 0)], tools,
        erase: true), isTrue);
    expect(a.gradientFill(const Offset(0, 0), const Offset(100, 100), tools), isTrue);
    a.applyFilter(top, const FilterSpec(FilterKind.blur, radius: 4));
    a.clearLayer(top);
    await a.save();
    await tester.pump();
    expect(b.appliedOpCount, 5);

    a.dispose();
    b.dispose();
    tools.dispose();
  });

  testWidgets('匯入圖片、移動、液化，儲存後別人也看得到', (tester) async {
    final hub = LoopbackPaintHub();
    final a = PaintDocument(sync: hub.client('a'), width: 200, height: 120)..attach();
    final b = PaintDocument(sync: hub.client('b'), width: 200, height: 120)..attach();
    final tools = PaintTools();
    await tester.pump();
    await tester.pump();

    await tester.runAsync(() async {
      final err = await a.importImage(base64Decode(_pngB64));
      expect(err, isNull);
    });
    await tester.pump();
    expect(a.layers.map((l) => l.name), contains('圖片'));
    expect(a.layerImage(a.currentLayerId!), isNotNull);

    expect(a.startMove(), isTrue);
    a.updateMove(a.movePreview!.copyWith(dx: 20, scale: 2));
    a.commitMove();
    expect(a.isMoving, isFalse);

    expect(a.beginLiquify(const PaintPoint(100, 60, 0.5), tools), isTrue);
    a.extendLiquify(const [PaintPoint(120, 60, 0.5), PaintPoint(140, 62, 0.5)]);
    a.endLiquify();
    expect(a.unsavedCount, 3);

    await a.save();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
    await tester.pump();
    expect(b.appliedOpCount, 3);
    expect(b.layerImage(a.currentLayerId!), isNotNull, reason: 'B 下載到圖片並畫出來');

    a.dispose();
    b.dispose();
    tools.dispose();
  });

  testWidgets('匯入 Procreate .brush 並分享給群組', (tester) async {
    final hub = LoopbackPaintHub();
    final a = PaintDocument(sync: hub.client('a'), width: 100, height: 100)..attach();
    final b = PaintDocument(sync: hub.client('b'), width: 100, height: 100)..attach();

    final zip = Archive()
      ..addFile(ArchiveFile.bytes('ABC-123/Brush.archive', base64Decode(_plistB64)))
      ..addFile(ArchiveFile.bytes('ABC-123/Shape.png', base64Decode(_pngB64)))
      ..addFile(ArchiveFile.bytes('ABC-123/Grain.png', base64Decode(_pngB64)));
    final bytes = Uint8List.fromList(ZipEncoder().encode(zip));

    await tester.runAsync(() async {
      final result = await importBrushFile('my.brush', bytes);
      expect(result.brushes.single.name, 'Test Ink');
      expect(result.brushes.single.grainPng, isNotNull);
      expect(result.brushes.single.params.spacing, 0.25);
      final r = result.brushes.single;
      await a.addBrush(BrushDoc(
        id: 'br1',
        name: r.name,
        userId: 'a',
        params: r.params,
        defaultSize: r.defaultSize,
        tipPng: r.tipPng,
        grainPng: r.grainPng,
      ));
      // 給 B 時間解碼圖片。
      await Future<void>.delayed(const Duration(milliseconds: 200));
    });
    await tester.pump();
    expect(b.groupBrushes.single.name, 'Test Ink');
    final brush = ActiveBrush.group(b.groupBrushes.single);
    expect(brush.params.tip, 'g:br1');
    expect(brush.params.grain, 'g:br1:grain');

    a.dispose();
    b.dispose();
  });

  testWidgets('圖層面板的剪裁遮罩圖示：最底層不能按，上面的圖層按了會剪裁，也會同步', (tester) async {
    final hub = LoopbackPaintHub();
    final a = PaintDocument(sync: hub.client('a'), width: 300, height: 200)..attach();
    final b = PaintDocument(sync: hub.client('b'), width: 300, height: 200)..attach();
    await tester.pumpWidget(MaterialApp(
      theme: buildAppTheme(Brightness.light),
      home: Scaffold(body: PaintStudio(doc: a, tools: PaintTools(), view: CanvasView())),
    ));
    await tester.pumpAndSettle();
    a.addLayer();
    await tester.pump();
    await tester.tap(find.byTooltip('圖層'));
    await tester.pumpAndSettle();

    final clipButtons = find.widgetWithIcon(IconButton, Icons.subdirectory_arrow_right);
    expect(clipButtons, findsNWidgets(2));
    // 清單最上面是最上層；最後一個是最底層，不能按。
    expect(tester.widget<IconButton>(clipButtons.last).onPressed, isNull);

    await tester.tap(clipButtons.first);
    await tester.pumpAndSettle();
    expect(a.layers.last.clip, isTrue);
    expect(b.layers.last.clip, isTrue, reason: '圖層設定馬上同步');

    await tester.tap(find.widgetWithIcon(IconButton, Icons.subdirectory_arrow_right).first);
    await tester.pumpAndSettle();
    expect(a.layers.last.clip, isFalse);

    a.dispose();
    b.dispose();
  });
}
