// 內建筆刷與筆尖圖。
//
// 筆尖圖是白色＋透明度，畫的時候再乘上顏色。內建的筆尖用固定種子畫出來，
// 每支手機產生的圖一樣，所以不用存在資料庫。

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'dabs.dart';
import 'model.dart';

/// 筆刷分類（跟 Clip Studio 的「輔助工具」分組差不多）。
enum BrushCategory {
  pencil('鉛筆'),
  pen('沾水筆'),
  ink('毛筆'),
  airbrush('噴槍'),
  watercolor('水彩'),
  oil('油彩厚塗'),
  marker('麥克筆'),
  texture('特殊'),
  eraser('橡皮擦');

  final String label;
  const BrushCategory(this.label);
}

class BrushPreset {
  final String id;
  final String name;
  final BrushCategory category;
  final BrushParams params;
  final double defaultSize;
  final double defaultOpacity;

  /// 預設的手抖修正。
  final double streamline;
  final bool eraser;

  const BrushPreset({
    required this.id,
    required this.name,
    required this.category,
    required this.params,
    this.defaultSize = 12,
    this.defaultOpacity = 1,
    this.streamline = 0.35,
    this.eraser = false,
  });
}

// id 不能改：大家的工具設定記憶用 id 對應。內建筆刷的參數會存進每一筆，改了也不影響舊的畫。
const builtinBrushes = <BrushPreset>[
  // ---- 鉛筆 ----
  BrushPreset(
    id: 'mech-pencil',
    name: '自動鉛筆',
    category: BrushCategory.pencil,
    defaultSize: 3,
    streamline: 0.2,
    params: BrushParams(
      tip: 'builtin:hardsoft',
      grain: 'builtin:paper',
      grainScale: 0.4,
      spacing: 0.08,
      sizePressure: 0.2,
      opacityPressure: 0.7,
      minSize: 0.6,
      flow: 0.85,
    ),
  ),
  BrushPreset(
    id: 'pencil',
    name: '鉛筆',
    category: BrushCategory.pencil,
    defaultSize: 6,
    streamline: 0.15,
    params: BrushParams(
      tip: 'builtin:pencil',
      grain: 'builtin:paper',
      grainScale: 0.6,
      spacing: 0.12,
      sizePressure: 0.35,
      opacityPressure: 0.8,
      minSize: 0.4,
      flow: 0.75,
      rotationJitter: 1,
    ),
  ),
  BrushPreset(
    id: 'soft-pencil',
    name: '軟鉛筆 2B',
    category: BrushCategory.pencil,
    defaultSize: 12,
    defaultOpacity: 0.85,
    streamline: 0.15,
    params: BrushParams(
      tip: 'builtin:pencil',
      grain: 'builtin:paper',
      grainScale: 1,
      spacing: 0.1,
      sizePressure: 0.5,
      opacityPressure: 1,
      minSize: 0.35,
      flow: 0.6,
      rotationJitter: 1,
    ),
  ),
  BrushPreset(
    id: 'color-pencil',
    name: '色鉛筆',
    category: BrushCategory.pencil,
    defaultSize: 10,
    streamline: 0.15,
    params: BrushParams(
      tip: 'builtin:chalk',
      grain: 'builtin:paper',
      grainScale: 0.5,
      spacing: 0.1,
      sizePressure: 0.25,
      opacityPressure: 0.9,
      minSize: 0.6,
      flow: 0.55,
      rotationJitter: 1,
    ),
  ),
  // ---- 沾水筆 ----
  BrushPreset(
    id: 'ink',
    name: 'G 筆',
    category: BrushCategory.pen,
    defaultSize: 10,
    streamline: 0.45,
    params: BrushParams(tip: 'builtin:round', spacing: 0.05, sizePressure: 1, minSize: 0.02),
  ),
  BrushPreset(
    id: 'maru-pen',
    name: '圓筆',
    category: BrushCategory.pen,
    defaultSize: 4,
    streamline: 0.55,
    params: BrushParams(tip: 'builtin:round', spacing: 0.05, sizePressure: 1, minSize: 0.1),
  ),
  BrushPreset(
    id: 'mono',
    name: '代針筆',
    category: BrushCategory.pen,
    defaultSize: 5,
    streamline: 0.5,
    params: BrushParams(tip: 'builtin:round', spacing: 0.05, sizePressure: 0.15, minSize: 0.8),
  ),
  BrushPreset(
    id: 'turnip-pen',
    name: '粗線筆',
    category: BrushCategory.pen,
    defaultSize: 16,
    streamline: 0.45,
    params: BrushParams(tip: 'builtin:round', spacing: 0.04, sizePressure: 0.6, minSize: 0.35),
  ),
  // ---- 毛筆 ----
  BrushPreset(
    id: 'brushpen',
    name: '毛筆',
    category: BrushCategory.ink,
    defaultSize: 28,
    streamline: 0.4,
    params: BrushParams(
      tip: 'builtin:flat',
      spacing: 0.03,
      sizePressure: 1,
      minSize: 0.05,
      angle: 35,
      followDirection: false,
    ),
  ),
  BrushPreset(
    id: 'sumi',
    name: '墨筆',
    category: BrushCategory.ink,
    defaultSize: 24,
    streamline: 0.35,
    params: BrushParams(
      tip: 'builtin:hardsoft',
      spacing: 0.03,
      sizePressure: 1,
      opacityPressure: 0.4,
      minSize: 0.08,
      flow: 0.9,
    ),
  ),
  BrushPreset(
    id: 'dry-brush',
    name: '乾筆',
    category: BrushCategory.ink,
    defaultSize: 36,
    streamline: 0.3,
    params: BrushParams(
      tip: 'builtin:bristle',
      spacing: 0.04,
      sizePressure: 0.7,
      opacityPressure: 0.5,
      minSize: 0.3,
      flow: 0.7,
      followDirection: true,
      angle: 90,
    ),
  ),
  // ---- 噴槍 ----
  BrushPreset(
    id: 'airbrush',
    name: '柔和噴槍',
    category: BrushCategory.airbrush,
    defaultSize: 120,
    defaultOpacity: 0.6,
    streamline: 0.2,
    params: BrushParams(
      tip: 'builtin:soft',
      spacing: 0.08,
      sizePressure: 0,
      opacityPressure: 1,
      flow: 0.12,
    ),
  ),
  BrushPreset(
    id: 'hard-airbrush',
    name: '硬噴槍',
    category: BrushCategory.airbrush,
    defaultSize: 60,
    defaultOpacity: 0.8,
    streamline: 0.2,
    params: BrushParams(
      tip: 'builtin:hardsoft',
      spacing: 0.06,
      sizePressure: 0,
      opacityPressure: 1,
      flow: 0.18,
    ),
  ),
  BrushPreset(
    id: 'spray',
    name: '噴霧',
    category: BrushCategory.airbrush,
    defaultSize: 80,
    streamline: 0.1,
    params: BrushParams(
      tip: 'builtin:spray',
      spacing: 0.15,
      sizePressure: 0.3,
      opacityPressure: 0.8,
      minSize: 0.5,
      flow: 0.5,
      rotationJitter: 1,
      sizeJitter: 0.3,
    ),
  ),
  BrushPreset(
    id: 'splatter',
    name: '飛沫',
    category: BrushCategory.airbrush,
    defaultSize: 14,
    streamline: 0.1,
    params: BrushParams(
      tip: 'builtin:round',
      spacing: 0.9,
      sizePressure: 0.4,
      minSize: 0.3,
      scatter: 2.5,
      sizeJitter: 0.85,
    ),
  ),
  // ---- 水彩 ----
  BrushPreset(
    id: 'watercolor',
    name: '水彩',
    category: BrushCategory.watercolor,
    defaultSize: 60,
    defaultOpacity: 0.7,
    streamline: 0.3,
    params: BrushParams(
      tip: 'builtin:wet',
      spacing: 0.04,
      sizePressure: 0.5,
      opacityPressure: 0.6,
      minSize: 0.3,
      flow: 0.12,
      scatter: 0.08,
      sizeJitter: 0.15,
      rotationJitter: 1,
    ),
  ),
  BrushPreset(
    id: 'clear-water',
    name: '透明水彩',
    category: BrushCategory.watercolor,
    defaultSize: 80,
    defaultOpacity: 0.5,
    streamline: 0.3,
    params: BrushParams(
      tip: 'builtin:soft',
      spacing: 0.05,
      sizePressure: 0.4,
      opacityPressure: 0.8,
      minSize: 0.4,
      flow: 0.08,
    ),
  ),
  BrushPreset(
    id: 'wet-blot',
    name: '暈染',
    category: BrushCategory.watercolor,
    defaultSize: 90,
    defaultOpacity: 0.6,
    streamline: 0.25,
    params: BrushParams(
      tip: 'builtin:wet',
      spacing: 0.1,
      sizePressure: 0.3,
      opacityPressure: 0.5,
      minSize: 0.5,
      flow: 0.1,
      scatter: 0.3,
      sizeJitter: 0.4,
      rotationJitter: 1,
    ),
  ),
  // ---- 油彩厚塗 ----
  BrushPreset(
    id: 'oil',
    name: '油彩',
    category: BrushCategory.oil,
    defaultSize: 40,
    streamline: 0.3,
    params: BrushParams(
      tip: 'builtin:bristle',
      spacing: 0.03,
      sizePressure: 0.5,
      opacityPressure: 0.3,
      minSize: 0.5,
      flow: 0.95,
      followDirection: true,
      angle: 90,
    ),
  ),
  BrushPreset(
    id: 'impasto',
    name: '厚塗平筆',
    category: BrushCategory.oil,
    defaultSize: 36,
    streamline: 0.3,
    params: BrushParams(
      tip: 'builtin:chisel',
      spacing: 0.04,
      sizePressure: 0.4,
      opacityPressure: 0.6,
      minSize: 0.5,
      flow: 0.85,
      followDirection: true,
      angle: 90,
    ),
  ),
  BrushPreset(
    id: 'gouache',
    name: '不透明水彩',
    category: BrushCategory.oil,
    defaultSize: 30,
    streamline: 0.3,
    params: BrushParams(
      tip: 'builtin:hardsoft',
      grain: 'builtin:paper',
      grainScale: 1.5,
      spacing: 0.04,
      sizePressure: 0.5,
      opacityPressure: 0.6,
      minSize: 0.4,
      flow: 0.6,
    ),
  ),
  // ---- 麥克筆 ----
  BrushPreset(
    id: 'marker',
    name: '麥克筆',
    category: BrushCategory.marker,
    defaultSize: 24,
    defaultOpacity: 0.55,
    streamline: 0.3,
    params: BrushParams(tip: 'builtin:chisel', spacing: 0.05, sizePressure: 0, angle: 30),
  ),
  BrushPreset(
    id: 'fine-marker',
    name: '細麥克筆',
    category: BrushCategory.marker,
    defaultSize: 8,
    defaultOpacity: 0.7,
    streamline: 0.35,
    params: BrushParams(tip: 'builtin:round', spacing: 0.05, sizePressure: 0),
  ),
  BrushPreset(
    id: 'highlighter',
    name: '螢光筆',
    category: BrushCategory.marker,
    defaultSize: 30,
    defaultOpacity: 0.35,
    streamline: 0.4,
    params: BrushParams(tip: 'builtin:chisel', spacing: 0.05, sizePressure: 0, angle: 0),
  ),
  // ---- 特殊 ----
  BrushPreset(
    id: 'crayon',
    name: '粉蠟筆',
    category: BrushCategory.texture,
    defaultSize: 22,
    streamline: 0.15,
    params: BrushParams(
      tip: 'builtin:chalk',
      grain: 'builtin:paper',
      grainScale: 1,
      spacing: 0.15,
      sizePressure: 0.4,
      opacityPressure: 0.5,
      minSize: 0.5,
      flow: 0.9,
      rotationJitter: 1,
      scatter: 0.05,
    ),
  ),
  BrushPreset(
    id: 'charcoal',
    name: '炭筆',
    category: BrushCategory.texture,
    defaultSize: 28,
    streamline: 0.15,
    params: BrushParams(
      tip: 'builtin:chalk',
      grain: 'builtin:paper',
      grainScale: 2,
      spacing: 0.08,
      sizePressure: 0.5,
      opacityPressure: 0.9,
      minSize: 0.4,
      flow: 0.7,
      rotationJitter: 1,
    ),
  ),
  BrushPreset(
    id: 'stipple',
    name: '點描',
    category: BrushCategory.texture,
    defaultSize: 6,
    streamline: 0.1,
    params: BrushParams(
      tip: 'builtin:round',
      spacing: 1.4,
      sizePressure: 0.5,
      minSize: 0.4,
      scatter: 1.2,
      sizeJitter: 0.5,
    ),
  ),
  // ---- 橡皮擦 ----
  BrushPreset(
    id: 'eraser',
    name: '硬橡皮擦',
    category: BrushCategory.eraser,
    defaultSize: 30,
    streamline: 0.2,
    eraser: true,
    params: BrushParams(tip: 'builtin:round', spacing: 0.05, sizePressure: 0.3, minSize: 0.5),
  ),
  BrushPreset(
    id: 'eraser-soft',
    name: '軟橡皮擦',
    category: BrushCategory.eraser,
    defaultSize: 90,
    streamline: 0.2,
    eraser: true,
    params: BrushParams(tip: 'builtin:soft', spacing: 0.08, sizePressure: 0, flow: 0.2),
  ),
  BrushPreset(
    id: 'eraser-grain',
    name: '顆粒橡皮擦',
    category: BrushCategory.eraser,
    defaultSize: 24,
    streamline: 0.2,
    eraser: true,
    params: BrushParams(
      tip: 'builtin:pencil',
      grain: 'builtin:paper',
      spacing: 0.1,
      sizePressure: 0.3,
      opacityPressure: 0.6,
      minSize: 0.5,
      flow: 0.7,
      rotationJitter: 1,
    ),
  ),
];

/// 預設筆刷（G 筆）。
BrushPreset get defaultBrush => builtinBrushes.firstWhere((b) => b.id == 'ink');

const _tipSize = 128;

/// 產生內建筆尖或紋理。找不到的 id 回傳 null。
ui.Image? buildBuiltinTexture(String id) {
  switch (id) {
    case 'builtin:round':
      return _draw(_tipSize, (c, s) {
        c.drawCircle(Offset(s / 2, s / 2), s / 2 - 1, Paint()..color = const Color(0xFFFFFFFF));
      });
    case 'builtin:soft':
      return _draw(_tipSize, (c, s) {
        c.drawCircle(
          Offset(s / 2, s / 2),
          s / 2,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(s / 2, s / 2),
              s / 2,
              const [Color(0xFFFFFFFF), Color(0x80FFFFFF), Color(0x00FFFFFF)],
              const [0, 0.45, 1],
            ),
        );
      });
    case 'builtin:hardsoft':
      // 邊緣稍微柔一點的圓（不會鋸齒，又不像噴槍那麼散）。
      return _draw(_tipSize, (c, s) {
        c.drawCircle(
          Offset(s / 2, s / 2),
          s / 2,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(s / 2, s / 2),
              s / 2,
              const [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0x00FFFFFF)],
              const [0, 0.78, 1],
            ),
        );
      });
    case 'builtin:spray':
      // 一團細點，噴漆的感覺。
      return _draw(_tipSize, (c, s) {
        final rng = SeededRandom(31);
        final paint = Paint();
        for (var i = 0; i < 180; i++) {
          final a = rng.next() * math.pi * 2;
          final r = math.sqrt(rng.next()) * (s / 2 - 3);
          paint.color = Color.fromARGB((120 + rng.next() * 135).round(), 255, 255, 255);
          c.drawCircle(Offset(s / 2 + math.cos(a) * r, s / 2 + math.sin(a) * r), 0.8 + rng.next() * 1.6, paint);
        }
      });
    case 'builtin:bristle':
      // 一排刷毛：橫向一條條線，跟著筆畫方向轉就有刷痕。
      return _draw(_tipSize, (c, s) {
        final rng = SeededRandom(47);
        final paint = Paint()..strokeCap = StrokeCap.round;
        for (var i = 0; i < 38; i++) {
          final x = 6 + rng.next() * (s - 12);
          final len = s * (0.12 + rng.next() * 0.2);
          paint
            ..color = Color.fromARGB((110 + rng.next() * 145).round(), 255, 255, 255)
            ..strokeWidth = 2 + rng.next() * 3.5;
          c.drawLine(Offset(x, s / 2 - len), Offset(x, s / 2 + len), paint);
        }
      });
    case 'builtin:wet':
      // 水彩：中間淡、邊緣深一點，疊起來有水痕。
      return _draw(_tipSize, (c, s) {
        c.drawCircle(
          Offset(s / 2, s / 2),
          s / 2,
          Paint()
            ..shader = ui.Gradient.radial(
              Offset(s / 2, s / 2),
              s / 2,
              const [Color(0x50FFFFFF), Color(0x90FFFFFF), Color(0x00FFFFFF)],
              const [0, 0.82, 1],
            ),
        );
      });
    case 'builtin:flat':
      // 扁圓筆尖，有角度，像毛筆或沾水筆。
      return _draw(_tipSize, (c, s) {
        c.drawOval(
          Rect.fromCenter(center: Offset(s / 2, s / 2), width: s - 2, height: s * 0.32),
          Paint()..color = const Color(0xFFFFFFFF),
        );
      });
    case 'builtin:chisel':
      return _draw(_tipSize, (c, s) {
        c.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(s / 2, s / 2), width: s - 4, height: s * 0.45),
            Radius.circular(s * 0.08),
          ),
          Paint()..color = const Color(0xFFFFFFFF),
        );
      });
    case 'builtin:pencil':
      return _draw(_tipSize, (c, s) {
        final rng = SeededRandom(7);
        final paint = Paint();
        for (var i = 0; i < 1400; i++) {
          final a = rng.next() * math.pi * 2;
          final r = math.sqrt(rng.next()) * (s / 2 - 4);
          paint.color = Color.fromARGB((60 + rng.next() * 195).round(), 255, 255, 255);
          c.drawCircle(
            Offset(s / 2 + math.cos(a) * r, s / 2 + math.sin(a) * r),
            1.5 + rng.next() * 2.5,
            paint,
          );
        }
      });
    case 'builtin:chalk':
      return _draw(_tipSize, (c, s) {
        final rng = SeededRandom(11);
        final paint = Paint();
        for (var i = 0; i < 260; i++) {
          final a = rng.next() * math.pi * 2;
          final r = math.pow(rng.next(), 0.7) * (s / 2 - 8);
          paint.color = Color.fromARGB((90 + rng.next() * 165).round(), 255, 255, 255);
          c.drawCircle(
            Offset(s / 2 + math.cos(a) * r, s / 2 + math.sin(a) * r),
            3 + rng.next() * 7,
            paint,
          );
        }
      });
    case 'builtin:paper':
      // 紙張紋理（256，會重複鋪滿）。
      return _draw(256, (c, s) {
        c.drawRect(Rect.fromLTWH(0, 0, s, s), Paint()..color = const Color(0x99FFFFFF));
        final rng = SeededRandom(23);
        final paint = Paint();
        for (var i = 0; i < 2600; i++) {
          final x = rng.next() * s, y = rng.next() * s;
          final big = rng.next() < 0.5;
          paint
            ..color = Color.fromARGB((rng.next() * 255).round(), 255, 255, 255)
            ..blendMode = big ? BlendMode.srcOver : BlendMode.dstOut;
          final r = big ? 1.5 + rng.next() * 3 : 1 + rng.next() * 2;
          // 鋪滿時四邊要接得起來，靠邊的點在對面再畫一次。
          for (final dx in const [-1, 0, 1]) {
            for (final dy in const [-1, 0, 1]) {
              c.drawCircle(Offset(x + dx * s, y + dy * s), r, paint);
            }
          }
        }
      });
  }
  return null;
}

ui.Image _draw(int size, void Function(Canvas canvas, double size) paint) {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble()));
  paint(canvas, size.toDouble());
  final picture = recorder.endRecording();
  final image = picture.toImageSync(size, size);
  picture.dispose();
  return image;
}
