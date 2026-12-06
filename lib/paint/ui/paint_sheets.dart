// 畫布的彈出面板：筆刷、圖層、圖層設定、濾鏡。

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../brushes.dart';
import '../document.dart';
import '../model.dart';

Future<T?> _sheet<T>(BuildContext context, Widget child, {bool dimBackground = true}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: context.appColors.panel,
    barrierColor: dimBackground ? null : Colors.transparent,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (context) => child,
  );
}

/// 從上面往下展開的面板（圖層用）。[top] 是面板頂端的位置（通常是工具列下緣）。
Future<T?> showTopPanel<T>(
  BuildContext context, {
  required double top,
  required WidgetBuilder builder,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '關閉',
    barrierColor: Colors.black26,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (context, _, _) {
      final size = MediaQuery.sizeOf(context);
      final narrow = size.width < 600;
      return Stack(
        children: [
          Positioned(
            top: top,
            left: narrow ? 8 : null,
            right: 8,
            width: narrow ? null : 380,
            child: Material(
              color: context.appColors.panel,
              elevation: 8,
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxHeight: (size.height - top - 16).clamp(200, 900)),
                child: builder(context),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (context, anim, _, child) => FadeTransition(
      opacity: anim,
      child: SizeTransition(
        // 從上往下長出來。
        sizeFactor: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        axisAlignment: -1,
        child: child,
      ),
    ),
  );
}

Widget _title(String text, {Widget? trailing}) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
          ),
          ?trailing,
        ],
      ),
    );

// ---- 筆刷 ---------------------------------------------------------------------

Future<void> showBrushSheet(
  BuildContext context, {
  required PaintDocument doc,
  required PaintTools tools,
  required VoidCallback onImport,
}) {
  var category = tools.brush.category;
  return _sheet(
    context,
    DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.66,
      maxChildSize: 0.92,
      builder: (context, scroll) => StatefulBuilder(
        builder: (context, setState) => ListenableBuilder(
          listenable: Listenable.merge([doc, tools]),
          builder: (context, _) {
            final all = [
              for (final p in builtinBrushes) ActiveBrush.preset(p),
              for (final b in doc.groupBrushes) ActiveBrush.group(b),
            ];
            final categories = [
              for (final c in BrushCategory.values) c.label,
              if (doc.groupBrushes.isNotEmpty) '匯入',
            ];
            if (!categories.contains(category)) category = categories.first;
            final brushes = all.where((b) => b.category == category).toList();
            return ListView(
              controller: scroll,
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                _title('筆刷',
                    trailing: TextButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        onImport();
                      },
                      icon: const Icon(Icons.file_download_outlined, size: 20),
                      label: const Text('匯入'),
                    )),
                SizedBox(
                  height: 44,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    children: [
                      for (final c in categories)
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(c),
                            selected: c == category,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => category = c),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                for (final b in brushes)
                  _BrushTile(
                    brush: b,
                    doc: doc,
                    selected: tools.mode == ToolMode.brush && tools.brush.key == b.key,
                    group: b.key.startsWith('g:'),
                    onTap: () {
                      tools.selectBrush(b);
                      Navigator.pop(context);
                    },
                  ),
                Divider(height: 28, indent: 20, endIndent: 20, color: context.appColors.line),
                _sliderRow(context, '手抖修正', tools.streamline, 0, 1, tools.setStreamline,
                    label: '${(tools.streamline * 100).round()}%'),
                _sliderRow(context, '壓力曲線', 2 - tools.pressureGamma, 0.4, 1.6,
                    (v) => tools.setPressureGamma(2 - v),
                    label: tools.pressureGamma < 0.95
                        ? '輕'
                        : tools.pressureGamma > 1.05
                            ? '重'
                            : '標準'),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                  child: Text(
                    '匯入的筆刷會分享給群組裡的人，大家才看得到你用它畫的線。\n'
                    '支援 Procreate（.brush、.brushset）、Clip Studio（.sut）、PNG 圖片。',
                    style: TextStyle(fontSize: 12, color: context.appColors.faint, height: 1.5),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    ),
  );
}

Widget _sliderRow(BuildContext context, String name, double value, double min, double max, ValueChanged<double> onChanged,
    {required String label}) {
  return Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20),
    child: Row(
      children: [
        SizedBox(width: 72, child: Text(name, style: TextStyle(color: context.appColors.sub))),
        Expanded(child: Slider(value: value.clamp(min, max), min: min, max: max, onChanged: onChanged)),
        SizedBox(
          width: 44,
          child: Text(label, textAlign: TextAlign.end, style: TextStyle(color: context.appColors.sub)),
        ),
      ],
    ),
  );
}

class _BrushTile extends StatelessWidget {
  final ActiveBrush brush;
  final PaintDocument doc;
  final bool selected;
  final bool group;
  final VoidCallback onTap;

  const _BrushTile({
    required this.brush,
    required this.doc,
    required this.selected,
    required this.group,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
        decoration: BoxDecoration(
          color: selected ? context.appColors.cyanBg : null,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? context.appColors.primary : Colors.transparent),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 92,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(brush.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  if (group)
                    Text('群組筆刷', style: TextStyle(fontSize: 11, color: context.appColors.faint)),
                  if (brush.eraser)
                    Text('橡皮擦', style: TextStyle(fontSize: 11, color: context.appColors.faint)),
                ],
              ),
            ),
            Expanded(
              child: Container(
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: CustomPaint(
                  painter: _BrushPreviewPainter(doc, brush),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BrushPreviewPainter extends CustomPainter {
  final PaintDocument doc;
  final ActiveBrush brush;

  _BrushPreviewPainter(this.doc, this.brush);

  @override
  void paint(Canvas canvas, Size size) {
    final area = (Offset.zero & size).deflate(4);
    canvas.clipRect(Offset.zero & size);
    doc.paintBrushPreview(
      canvas,
      area,
      brush,
      brush.eraser ? const Color(0xFFB0B0B8) : const Color(0xFF1B1B1F),
    );
  }

  @override
  bool shouldRepaint(_BrushPreviewPainter old) => old.brush.key != brush.key;
}

// ---- 圖層 ---------------------------------------------------------------------

/// 圖層面板：從工具列下面往下展開，清單最上面是最上層的圖層（跟 Clip Studio 一樣）。
Future<void> showLayersPanel(
  BuildContext context, {
  required PaintDocument doc,
  required double top,
  required void Function(String layerId) onFilter,
}) {
  return showTopPanel(
    context,
    top: top,
    builder: (context) => ListenableBuilder(
      listenable: doc,
      builder: (context, _) {
        // 清單由上到下 = 圖層由上到下。
        final list = doc.layers.reversed.toList();
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _title('圖層',
                trailing: IconButton(
                  tooltip: '新增圖層',
                  onPressed: doc.canAddLayer ? doc.addLayer : null,
                  icon: const Icon(Icons.add),
                )),
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                buildDefaultDragHandles: false,
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: list.length,
                onReorderItem: (oldIndex, newIndex) {
                  // 轉回「由下往上」的位置。
                  final id = list[oldIndex].id;
                  doc.moveLayer(id, list.length - 1 - newIndex);
                },
                itemBuilder: (context, i) {
                  final layer = list[i];
                  return _LayerRow(
                    key: ValueKey(layer.id),
                    index: i,
                    layer: layer,
                    doc: doc,
                    onOptions: () => _showLayerOptions(context, doc, layer.id, top, onFilter),
                  );
                },
              ),
            ),
          ],
        );
      },
    ),
  );
}

class _LayerRow extends StatelessWidget {
  final int index;
  final LayerInfo layer;
  final PaintDocument doc;
  final VoidCallback onOptions;

  const _LayerRow({
    super.key,
    required this.index,
    required this.layer,
    required this.doc,
    required this.onOptions,
  });

  @override
  Widget build(BuildContext context) {
    final selected = doc.currentLayerId == layer.id;
    final image = doc.layerImage(layer.id);
    final ratio = doc.width / doc.height;
    return Container(
      // 剪裁圖層往右縮一點，左邊有個箭頭，看得出來是貼在下面那層上。
      margin: EdgeInsets.fromLTRB(layer.clip ? 30 : 12, 3, 12, 3),
      decoration: BoxDecoration(
        color: selected ? context.appColors.cyanBg : context.appColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: selected ? context.appColors.primary : context.appColors.line),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => selected ? onOptions() : doc.selectLayer(layer.id),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
          child: Row(
            children: [
              if (layer.clip)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.subdirectory_arrow_right, size: 18, color: context.appColors.primary),
                ),
              Container(
                height: 56,
                width: 56 * ratio,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: context.appColors.fillLine),
                ),
                clipBehavior: Clip.antiAlias,
                child: image == null ? null : RawImage(image: image, fit: BoxFit.contain),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(layer.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (layer.blend != LayerBlend.normal) layer.blend.label,
                        if (layer.opacity < 1) '${(layer.opacity * 100).round()}%',
                        if (layer.clip) '剪裁',
                        if (doc.alphaLocked.contains(layer.id)) '鎖定透明',
                        if (selected) '點一下開設定',
                      ].join(' · '),
                      style: TextStyle(fontSize: 12, color: context.appColors.faint),
                    ),
                  ],
                ),
              ),
              // 剪裁遮罩：只畫在下面那層有顏色的地方。最底層沒有東西可以貼，所以不能按。
              IconButton(
                tooltip: layer.clip ? '取消剪裁遮罩' : '剪裁遮罩（貼在下一圖層）',
                isSelected: layer.clip,
                onPressed: doc.layers.isNotEmpty && doc.layers.first.id == layer.id
                    ? null
                    : () => doc.updateLayer(layer.copyWith(clip: !layer.clip)),
                style: IconButton.styleFrom(
                  backgroundColor: layer.clip ? context.appColors.primary.withValues(alpha: 0.15) : null,
                ),
                icon: Icon(Icons.subdirectory_arrow_right, color: context.appColors.faint),
                selectedIcon: Icon(Icons.subdirectory_arrow_right, color: context.appColors.primary),
              ),
              IconButton(
                tooltip: layer.visible ? '隱藏' : '顯示',
                onPressed: () => doc.updateLayer(layer.copyWith(visible: !layer.visible)),
                icon: Icon(
                  layer.visible ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  color: layer.visible ? context.appColors.sub : context.appColors.faint,
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: EdgeInsets.all(8),
                  child: Icon(Icons.drag_handle, color: context.appColors.faint),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> _showLayerOptions(
  BuildContext context,
  PaintDocument doc,
  String layerId,
  double top,
  void Function(String layerId) onFilter,
) {
  return showTopPanel(
    context,
    top: top,
    builder: (context) => ListenableBuilder(
      listenable: doc,
      builder: (context, _) {
        final layer = doc.layers.where((l) => l.id == layerId).firstOrNull;
        if (layer == null) return const SizedBox(height: 120);
        return SingleChildScrollView(
          padding: const EdgeInsets.only(bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _title(layer.name,
                  trailing: TextButton(
                    onPressed: () async {
                      final name = await _rename(context, layer.name);
                      if (name != null && name.trim().isNotEmpty) {
                        doc.updateLayer(layer.copyWith(name: name.trim()));
                      }
                    },
                    child: const Text('重新命名'),
                  )),
              _sliderRow(context, '不透明度', layer.opacity, 0, 1,
                  (v) => doc.updateLayer(layer.copyWith(opacity: v)),
                  label: '${(layer.opacity * 100).round()}%'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                child: Row(
                  children: [
                    SizedBox(width: 72, child: Text('混合模式', style: TextStyle(color: context.appColors.sub))),
                    Expanded(
                      child: DropdownButton<LayerBlend>(
                        value: layer.blend,
                        isExpanded: true,
                        dropdownColor: context.appColors.card,
                        items: [
                          for (final b in LayerBlend.values)
                            DropdownMenuItem(value: b, child: Text(b.label)),
                        ],
                        onChanged: (b) {
                          if (b != null) doc.updateLayer(layer.copyWith(blend: b));
                        },
                      ),
                    ),
                  ],
                ),
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: const Text('下一圖層剪裁'),
                subtitle: const Text('只顯示在下面那個圖層有顏色的地方（上色、陰影常用）',
                    style: TextStyle(fontSize: 12)),
                value: layer.clip,
                onChanged: (v) => doc.updateLayer(layer.copyWith(clip: v)),
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: const Text('鎖定透明度'),
                subtitle: const Text('只畫在已經有顏色的地方', style: TextStyle(fontSize: 12)),
                value: doc.alphaLocked.contains(layer.id),
                onChanged: (v) => doc.setAlphaLock(layer.id, v),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: const Icon(Icons.auto_fix_high_outlined),
                title: const Text('濾鏡'),
                onTap: () {
                  Navigator.of(context)
                    ..pop()
                    ..pop();
                  onFilter(layer.id);
                },
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                leading: const Icon(Icons.layers_clear_outlined),
                title: const Text('清空這個圖層'),
                onTap: () {
                  doc.clearLayer(layer.id);
                  Navigator.pop(context);
                },
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                enabled: doc.layers.length > 1,
                leading: Icon(Icons.delete_outline, color: context.appColors.danger),
                title: Text('刪除圖層', style: TextStyle(color: context.appColors.danger)),
                subtitle: doc.layers.length > 1 ? null : const Text('至少要留一個圖層'),
                onTap: () {
                  doc.deleteLayer(layer.id);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<String?> _rename(BuildContext context, String current) {
  final controller = TextEditingController(text: current);
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('圖層名稱'),
      content: TextField(controller: controller, autofocus: true, maxLength: 20),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
        TextButton(onPressed: () => Navigator.pop(context, controller.text), child: const Text('確定')),
      ],
    ),
  );
}

// ---- 濾鏡 ---------------------------------------------------------------------

/// 濾鏡面板：調整時畫布即時預覽，按「套用」才真的寫進去（大家都會看到）。
Future<void> showFilterSheet(BuildContext context, {required PaintDocument doc, required String layerId}) async {
  await _sheet(context, _FilterPanel(doc: doc, layerId: layerId), dimBackground: false);
  if (doc.preview != null) doc.setPreview(null);
}

class _FilterPanel extends StatefulWidget {
  final PaintDocument doc;
  final String layerId;

  const _FilterPanel({required this.doc, required this.layerId});

  @override
  State<_FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<_FilterPanel> {
  FilterSpec _spec = const FilterSpec(FilterKind.blur);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _update(_spec));
  }

  void _update(FilterSpec s) {
    setState(() => _spec = s);
    widget.doc.setPreview(FilterPreview(widget.layerId, s));
  }

  @override
  Widget build(BuildContext context) {
    final layer = widget.doc.layers.where((l) => l.id == widget.layerId).firstOrNull;
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _title('濾鏡：${layer?.name ?? ''}'),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final k in FilterKind.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(k.label),
                      selected: _spec.kind == k,
                      showCheckmark: false,
                      onSelected: (_) => _update(FilterSpec(k)),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          ..._controls(),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('取消'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      widget.doc.applyFilter(widget.layerId, _spec);
                      Navigator.pop(context);
                    },
                    child: const Text('套用'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _controls() {
    String pct(double v) => '${v >= 0 ? '+' : ''}${(v * 100).round()}';
    switch (_spec.kind) {
      case FilterKind.blur:
        return [
          _sliderRow(context, '強度', _spec.radius, 0, 80, (v) => _update(_spec.copyWith(radius: v)),
              label: '${_spec.radius.round()}px'),
        ];
      case FilterKind.hsl:
        return [
          _sliderRow(context, '色相', _spec.hue, -180, 180, (v) => _update(_spec.copyWith(hue: v)),
              label: '${_spec.hue.round()}°'),
          _sliderRow(context, '飽和度', _spec.saturation, -1, 1,
              (v) => _update(_spec.copyWith(saturation: v)),
              label: pct(_spec.saturation)),
          _sliderRow(context, '明度', _spec.lightness, -1, 1, (v) => _update(_spec.copyWith(lightness: v)),
              label: pct(_spec.lightness)),
        ];
      case FilterKind.brightnessContrast:
        return [
          _sliderRow(context, '亮度', _spec.brightness, -1, 1,
              (v) => _update(_spec.copyWith(brightness: v)),
              label: pct(_spec.brightness)),
          _sliderRow(context, '對比', _spec.contrast, -1, 1, (v) => _update(_spec.copyWith(contrast: v)),
              label: pct(_spec.contrast)),
        ];
      case FilterKind.invert:
      case FilterKind.grayscale:
      case FilterKind.sepia:
        return [
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            child: Text('沒有可以調的設定，直接套用', style: TextStyle(color: context.appColors.faint)),
          ),
        ];
    }
  }
}
