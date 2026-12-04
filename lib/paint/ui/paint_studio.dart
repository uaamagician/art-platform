// 茶繪工作室：工具列＋畫布＋側邊滑桿。手機直式為主，平板一樣可用。
//
// 畫的東西只在自己這邊，按工具列的「儲存」才會給群組的人看到。

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';

import '../../theme/app_theme.dart';
import '../document.dart';
import '../import/brush_import.dart';
import '../model.dart';
import 'color_picker.dart';
import 'paint_canvas.dart';
import 'paint_sheets.dart';

class PaintStudio extends StatefulWidget {
  final PaintDocument doc;
  final PaintTools tools;
  final CanvasView view;

  /// 有給才顯示「發布為作品」。
  final ValueChanged<Uint8List>? onPublish;

  /// 有給才顯示全螢幕切換按鈕。
  final VoidCallback? onToggleFullscreen;
  final bool fullscreen;

  /// 有給才顯示「發布到群組（原畫質）」。
  final ValueChanged<Uint8List>? onPostToGroup;

  /// 隱藏群組白板專用的「儲存」按鈕。
  final bool showSaveButton;

  /// 不能畫畫時顯示的原因（例如「你被禁止畫畫」）。
  final String? readOnlyReason;


  const PaintStudio({
    super.key,
    required this.doc,
    required this.tools,
    required this.view,
    this.onPublish,
    this.onToggleFullscreen,
    this.fullscreen = false,
    this.onPostToGroup,
    this.showSaveButton = true,
    this.readOnlyReason,
  });

  @override
  State<PaintStudio> createState() => _PaintStudioState();
}

class _PaintStudioState extends State<PaintStudio> {
  PaintDocument get doc => widget.doc;
  PaintTools get tools => widget.tools;
  final _toolbarKey = GlobalKey();
  bool _posting = false;

  /// 效能檢查：用 --dart-define=PAINT_PERF=1 打包時，每秒印出畫面的處理時間。
  static const _perf = bool.fromEnvironment('PAINT_PERF');
  final List<FrameTiming> _timings = [];
  final _perfText = ValueNotifier('');
  DateTime _perfAt = DateTime.now();

  void _onTimings(List<FrameTiming> list) {
    _timings.addAll(list);
    final now = DateTime.now();
    if (now.difference(_perfAt).inMilliseconds < 1000 || _timings.isEmpty) return;
    _perfAt = now;
    double avg(Duration Function(FrameTiming) f) =>
        _timings.map((t) => f(t).inMicroseconds).reduce((a, b) => a + b) / _timings.length / 1000;
    int maxOf(Duration Function(FrameTiming) f) =>
        _timings.map((t) => f(t).inMilliseconds).reduce((a, b) => a > b ? a : b);
    _perfText.value = ('PAINT_PERF frames=${_timings.length} '
        'build=${avg((t) => t.buildDuration).toStringAsFixed(1)}ms(max ${maxOf((t) => t.buildDuration)}) '
        'raster=${avg((t) => t.rasterDuration).toStringAsFixed(1)}ms(max ${maxOf((t) => t.rasterDuration)}) '
        'total=${avg((t) => t.totalSpan).toStringAsFixed(1)}ms');
    _timings.clear();
  }

  @override
  void initState() {
    super.initState();
    tools.addListener(_onTools);
    if (_perf) {
      _perfText.value = 'PAINT_PERF on';
      SchedulerBinding.instance.addTimingsCallback(_onTimings);
    }
  }

  @override
  void dispose() {
    tools.removeListener(_onTools);
    if (_perf) SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _perfText.dispose();
    super.dispose();
  }

  /// 換工具時，移動變形還沒按確定的就直接確定（跟 Clip Studio 一樣）。
  void _onTools() {
    if (tools.mode != ToolMode.move && doc.isMoving) doc.commitMove();
  }

  Future<void> _importImage() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.image);
      if (files.isEmpty) return;
      final bytes = await files.first.readAsBytes();
      if (bytes.length > 30 * 1024 * 1024) {
        _msg('圖片太大（超過 30MB）');
        return;
      }
      _msg('匯入中…');
      final err = await doc.importImage(bytes);
      if (!mounted) return;
      if (err != null) {
        _msg(err);
      } else {
        tools.setMode(ToolMode.move);
        _msg('已放在新圖層「圖片」，可以拖曳調整位置，再按確定');
      }
    } catch (e) {
      _msg('匯入失敗：$e');
    }
  }

  Future<void> _postToGroup() async {
    if (_posting) return;
    setState(() => _posting = true);
    _msg('正在輸出原畫質圖片…');
    try {
      final png = await doc.exportPng();
      widget.onPostToGroup?.call(png);
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  /// 工具列下緣在螢幕上的位置（圖層面板從這裡往下展開）。
  double get _panelTop {
    final box = _toolbarKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return 60;
    return box.localToGlobal(Offset(0, box.size.height)).dy + 6;
  }

  Future<void> _save() async {
    final ok = await doc.save();
    if (!mounted) return;
    _msg(ok ? '已儲存，群組的人看得到了' : '儲存失敗，請檢查網路後再按一次');
  }

  void _layers() => showLayersPanel(context, doc: doc, top: _panelTop, onFilter: _filters);

  void _msg(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _import() async {
    try {
      final files = await FilePicker.pickFiles();
      if (files.isEmpty) return;
      final file = files.first;
      final bytes = await file.readAsBytes();
      if (bytes.length > 30 * 1024 * 1024) {
        _msg('檔案太大（超過 30MB）');
        return;
      }
      final result = await importBrushFile(file.name, bytes);
      ActiveBrush? first;
      for (final b in result.brushes.take(30)) {
        final saved = await doc.addBrush(
          BrushDoc(
            id: PaintDocument.newId(),
            name: b.name,
            userId: doc.sync.userId,
            params: b.params,
            defaultSize: b.defaultSize,
            tipPng: b.tipPng,
            grainPng: b.grainPng,
          ),
        );
        first ??= ActiveBrush.group(saved);
      }
      if (first != null) tools.selectBrush(first);
      if (!mounted) return;
      _msg(['匯入了 ${result.brushes.length} 支筆刷', ...result.notes].join('\n'));
    } on FormatException catch (e) {
      _msg(e.message);
    } catch (e) {
      _msg('匯入失敗：$e');
    }
  }

  void _filters([String? layerId]) {
    final id = layerId ?? doc.currentLayerId;
    if (id == null) return;
    showFilterSheet(context, doc: doc, layerId: id);
  }

  Future<void> _publish() async {
    final png = await doc.exportPng();
    widget.onPublish?.call(png);
  }

  void _color() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.appColors.panel,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (context) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: HsvColorPicker(
          color: tools.color,
          recent: List.of(tools.recentColors),
          onChanged: (c) => tools.setColor(c, remember: false),
        ),
      ),
    ).then((_) => tools.setColor(tools.color));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([doc, tools]),
      builder: (context, _) => Column(
        children: [
          _toolbar(),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child: PaintCanvas(doc: doc, tools: tools, view: widget.view),
                ),
                if (doc.loadError != null)
                  Center(
                    child: Container(
                      margin: const EdgeInsets.all(32),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: context.appColors.panel,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: context.appColors.line),
                      ),
                      child: Text(doc.loadError!, textAlign: TextAlign.center),
                    ),
                  )
                else if (!doc.layersLoaded || !doc.opsLoaded)
                  const Center(child: CircularProgressIndicator()),
                Positioned(left: 6, top: 12, bottom: 12, child: _sideSliders()),
                Positioned(top: 10, left: 64, right: 12, child: _status()),
                Positioned(left: 64, right: 12, bottom: 12, child: _bottomBar()),
                if (_perf)
                  Positioned(
                    right: 8,
                    bottom: 60,
                    child: IgnorePointer(
                      child: ValueListenableBuilder<String>(
                        valueListenable: _perfText,
                        builder: (context, t, _) => Container(
                          color: const Color(0xCC000000),
                          padding: const EdgeInsets.all(6),
                          child: Text(t, style: const TextStyle(color: Colors.white, fontSize: 13)),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _status() {
    final chips = <Widget>[];
    if (!doc.canDraw) {
      chips.add(_Chip(icon: Icons.lock_outline, text: widget.readOnlyReason ?? '白板鎖定中，現在不能畫'));
    }
    if (tools.eyedropper) {
      chips.add(const _Chip(icon: Icons.colorize, text: '點畫布吸取顏色'));
    }
    final hint = switch (tools.mode) {
      ToolMode.lasso => '圈出範圍；點一下取消選取',
      ToolMode.lassoFill => '圈起來的地方填滿顏色',
      ToolMode.lassoErase => '圈起來的地方擦掉',
      ToolMode.gradient => '拉一條線：起點是顏色，終點變透明',
      ToolMode.bucket => '點一下填滿封閉的範圍',
      ToolMode.move => '拖曳移動目前圖層（有選取範圍就只移動範圍裡的）',
      ToolMode.liquify => '在圖上拖曳推動、膨脹或收縮；左邊滑桿是範圍大小',
      ToolMode.brush => null,
    };
    if (hint != null && !tools.eyedropper) {
      chips.add(_Chip(icon: _modeIcon(tools.mode), text: hint));
    }
    if (tools.symmetry) chips.add(const _Chip(icon: Icons.flip, text: '對稱尺規'));
    if (widget.view.flipped) chips.add(const _Chip(icon: Icons.swap_horiz, text: '畫面左右翻轉中'));
    final layer = doc.currentLayer;
    if (layer != null && !layer.visible) {
      chips.add(const _Chip(icon: Icons.visibility_off_outlined, text: '目前圖層隱藏中'));
    }
    return IgnorePointer(
      child: Wrap(alignment: WrapAlignment.end, spacing: 6, runSpacing: 6, children: chips),
    );
  }

  Widget _toolbar() => LayoutBuilder(
        key: _toolbarKey,
        builder: (context, c) => _toolbarRow(c.maxWidth < 520),
      );

  static IconData _modeIcon(ToolMode m) => switch (m) {
        ToolMode.brush => Icons.brush_outlined,
        ToolMode.lasso => Icons.gesture,
        ToolMode.lassoFill => Icons.format_color_fill,
        ToolMode.lassoErase => Icons.highlight_off,
        ToolMode.gradient => Icons.gradient,
        ToolMode.bucket => Icons.format_paint_outlined,
        ToolMode.move => Icons.open_with,
        ToolMode.liquify => Icons.waves,
      };

  /// 下面的浮動列：有選取範圍時的動作、油漆桶和漸層的設定。
  Widget _bottomBar() {
    final rows = <Widget>[];
    if (tools.mode == ToolMode.bucket) {
      rows.add(_Bar(children: [
        const Text('容許差異', style: TextStyle(fontSize: 12)),
        Expanded(
          child: Slider(
            value: tools.bucketTolerance,
            max: 0.6,
            onChanged: (v) => tools.setBucket(tolerance: v),
          ),
        ),
        Text('${(tools.bucketTolerance * 100).round()}', style: const TextStyle(fontSize: 12)),
        const SizedBox(width: 8),
        FilterChip(
          label: const Text('參照所有圖層'),
          selected: tools.bucketAllLayers,
          showCheckmark: false,
          onSelected: (v) => tools.setBucket(allLayers: v),
        ),
      ]));
    }
    if (tools.mode == ToolMode.gradient) {
      rows.add(_Bar(children: [
        ChoiceChip(
          label: const Text('直線'),
          selected: !tools.gradientRadial,
          showCheckmark: false,
          onSelected: (_) => tools.setGradientRadial(false),
        ),
        const SizedBox(width: 8),
        ChoiceChip(
          label: const Text('圓形'),
          selected: tools.gradientRadial,
          showCheckmark: false,
          onSelected: (_) => tools.setGradientRadial(true),
        ),
      ]));
    }
    final move = doc.movePreview;
    if (tools.mode == ToolMode.move && move != null) {
      rows.add(_Bar(children: [
        const Text('縮放', style: TextStyle(fontSize: 12)),
        Expanded(
          child: Slider(
            value: move.scale.clamp(0.1, 4.0),
            min: 0.1,
            max: 4,
            onChanged: (v) => doc.updateMove(move.copyWith(scale: v)),
          ),
        ),
        Text('${(move.scale * 100).round()}%', style: const TextStyle(fontSize: 12)),
      ]));
      rows.add(_Bar(children: [
        const Text('旋轉', style: TextStyle(fontSize: 12)),
        Expanded(
          child: Slider(
            value: (move.rotation * 180 / math.pi).clamp(-180.0, 180.0),
            min: -180,
            max: 180,
            onChanged: (v) => doc.updateMove(move.copyWith(rotation: v * math.pi / 180)),
          ),
        ),
        Text('${(move.rotation * 180 / math.pi).round()}°', style: const TextStyle(fontSize: 12)),
      ]));
      rows.add(_Bar(children: [
        TextButton.icon(
          onPressed: () => doc.updateMove(move.copyWith(flipX: !move.flipX)),
          icon: const Icon(Icons.flip, size: 18),
          label: const Text('左右翻轉'),
        ),
        const Spacer(),
        TextButton(onPressed: doc.cancelMove, child: const Text('取消')),
        const SizedBox(width: 4),
        FilledButton(onPressed: doc.commitMove, child: const Text('確定')),
      ]));
    }
    if (tools.mode == ToolMode.liquify) {
      rows.add(_Bar(children: [
        for (final m in LiquifyMode.values)
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: ChoiceChip(
              label: Text(m.label),
              selected: tools.liquifyMode == m,
              showCheckmark: false,
              onSelected: (_) => tools.setLiquify(mode: m),
            ),
          ),
        const SizedBox(width: 6),
        const Text('強度', style: TextStyle(fontSize: 12)),
        Expanded(
          child: Slider(
            value: tools.liquifyStrength,
            min: 0.05,
            max: 1,
            onChanged: (v) => tools.setLiquify(strength: v),
          ),
        ),
      ]));
    }
    if (doc.selection != null) {
      rows.add(_Bar(children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                TextButton.icon(
                  onPressed: () => doc.fillSelection(tools),
                  icon: const Icon(Icons.format_color_fill, size: 18),
                  label: const Text('填滿'),
                ),
                TextButton.icon(
                  onPressed: () => doc.eraseSelection(tools),
                  icon: const Icon(Icons.highlight_off, size: 18),
                  label: const Text('清除'),
                ),
                TextButton.icon(
                  onPressed: doc.invertSelection,
                  icon: const Icon(Icons.flip_to_back, size: 18),
                  label: const Text('反轉'),
                ),
                TextButton.icon(
                  onPressed: () => doc.setSelection(null),
                  icon: const Icon(Icons.deselect, size: 18),
                  label: const Text('取消選取'),
                ),
              ],
            ),
          ),
        ),
      ]));
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final r in rows) Padding(padding: const EdgeInsets.only(top: 6), child: r),
      ],
    );
  }

  Widget _toolMenu(bool narrow) {
    final m = tools.mode;
    return PopupMenuButton<ToolMode>(
      tooltip: '選取、填色工具',
      color: context.appColors.card,
      onSelected: tools.setMode,
      itemBuilder: (context) => [
        for (final t in ToolMode.values.where((t) => t != ToolMode.brush))
          PopupMenuItem(
            value: t,
            child: Row(
              children: [
                Icon(_modeIcon(t), size: 20, color: t == m ? context.appColors.primary : null),
                const SizedBox(width: 12),
                Text(t.label),
              ],
            ),
          ),
      ],
      child: Padding(
        padding: EdgeInsets.all(narrow ? 6 : 8),
        child: Icon(
          m == ToolMode.brush ? Icons.gesture : _modeIcon(m),
          color: m == ToolMode.brush ? null : context.appColors.primary,
        ),
      ),
    );
  }

  Widget _saveButton(bool narrow) {
    final n = doc.unsavedCount;
    final saving = doc.isSaving;
    final label = saving ? '儲存中' : (n > 0 ? '儲存 $n' : '已儲存');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: n > 0 && !saving
          ? FilledButton(
              onPressed: _save,
              style: FilledButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: narrow ? 10 : 14),
                minimumSize: const Size(0, 36),
                visualDensity: VisualDensity.compact,
              ),
              child: Text(narrow ? '儲存' : label),
            )
          : OutlinedButton(
              onPressed: null,
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.symmetric(horizontal: narrow ? 8 : 12),
                minimumSize: const Size(0, 36),
                visualDensity: VisualDensity.compact,
              ),
              child: saving
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(Icons.cloud_done_outlined, size: 18, color: context.appColors.sub),
            ),
    );
  }

  Widget _toolbarRow(bool narrow) {
    final c = tools.color;
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: context.appColors.panel,
        border: Border(bottom: BorderSide(color: context.appColors.line)),
      ),
      // 手機上按鈕排緊一點，筆刷只顯示圖示。
      child: IconButtonTheme(
        data: IconButtonThemeData(
          style: IconButton.styleFrom(
            visualDensity: narrow ? VisualDensity.compact : VisualDensity.standard,
            padding: EdgeInsets.all(narrow ? 6 : 8),
          ),
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: '復原（兩指點一下）',
              onPressed: doc.canUndo ? doc.undo : null,
              icon: const Icon(Icons.undo),
            ),
            IconButton(
              tooltip: '重做（三指點一下）',
              onPressed: doc.canRedo ? doc.redo : null,
              icon: const Icon(Icons.redo),
            ),
            const SizedBox(width: 4),
            // 筆刷名稱（點開筆刷庫）
            if (narrow)
              IconButton(
                tooltip: '筆刷：${tools.brush.name}',
                isSelected: !tools.erasing && tools.mode == ToolMode.brush,
                selectedIcon: Icon(Icons.brush, color: context.appColors.primary),
                onPressed: () => showBrushSheet(context, doc: doc, tools: tools, onImport: _import),
                icon: const Icon(Icons.brush_outlined),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 150),
                child: TextButton(
                  onPressed: () =>
                      showBrushSheet(context, doc: doc, tools: tools, onImport: _import),
                  style: TextButton.styleFrom(
                    foregroundColor: tools.erasing || tools.mode != ToolMode.brush
                        ? context.appColors.sub
                        : context.appColors.text,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.brush_outlined, size: 20),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          tools.erasing || tools.mode != ToolMode.brush ? '筆刷' : tools.brush.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            IconButton(
              tooltip: '橡皮擦',
              isSelected: tools.erasing && tools.mode == ToolMode.brush,
              selectedIcon: Icon(Icons.auto_fix_normal, color: context.appColors.primary),
              onPressed: tools.toggleEraser,
              icon: const Icon(Icons.auto_fix_normal_outlined),
            ),
            _toolMenu(narrow),
            if (!narrow)
              IconButton(
                tooltip: '吸管',
                isSelected: tools.eyedropper,
                selectedIcon: Icon(Icons.colorize, color: context.appColors.primary),
                onPressed: () => tools.setEyedropper(!tools.eyedropper),
                icon: const Icon(Icons.colorize_outlined),
              ),
            // 左邊是畫畫工具，右邊是圖層、顏色、儲存。
            const Spacer(),
            IconButton(
              tooltip: '圖層',
              onPressed: _layers,
              icon: const Icon(Icons.layers_outlined),
            ),
            GestureDetector(
              onTap: _color,
              child: Container(
                width: 30,
                height: 30,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                decoration: BoxDecoration(
                  color: c,
                  shape: BoxShape.circle,
                  border: Border.all(color: context.appColors.text, width: 2),
                ),
              ),
            ),
            if (widget.showSaveButton) _saveButton(narrow),
            PopupMenuButton<String>(
              tooltip: '更多',
              color: context.appColors.card,
              onSelected: (v) {
                switch (v) {
                  case 'eyedropper':
                    tools.setEyedropper(true);
                  case 'symmetry':
                    tools.setSymmetry(!tools.symmetry);
                  case 'flip':
                    widget.view.toggleFlip();
                  case 'filter':
                    _filters();
                  case 'import':
                    _import();
                  case 'image':
                    _importImage();
                  case 'post':
                    _postToGroup();
                  case 'fit':
                    final box = context.findRenderObject() as RenderBox?;
                    if (box != null) {
                      widget.view.fit(
                        Size(box.size.width, box.size.height - 52),
                        Size(doc.width.toDouble(), doc.height.toDouble()),
                      );
                    }
                  case 'publish':
                    _publish();
                  case 'fullscreen':
                    widget.onToggleFullscreen?.call();
                }
              },
              itemBuilder: (context) => [
                if (narrow) const PopupMenuItem(value: 'eyedropper', child: Text('吸管')),
                CheckedPopupMenuItem(
                  value: 'symmetry',
                  checked: tools.symmetry,
                  child: const Text('對稱尺規'),
                ),
                CheckedPopupMenuItem(
                  value: 'flip',
                  checked: widget.view.flipped,
                  child: const Text('左右翻轉畫面'),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem(value: 'filter', child: Text('濾鏡（目前圖層）')),
                if (doc.canDraw) const PopupMenuItem(value: 'image', child: Text('匯入圖片')),
                const PopupMenuItem(value: 'import', child: Text('匯入筆刷')),
                if (widget.onPostToGroup != null)
                  const PopupMenuItem(value: 'post', child: Text('發布到群組（原畫質）')),
                const PopupMenuItem(value: 'fit', child: Text('畫布置中')),
                if (widget.onToggleFullscreen != null)
                  PopupMenuItem(
                    value: 'fullscreen',
                    child: Text(widget.fullscreen ? '離開全螢幕' : '全螢幕'),
                  ),
                if (widget.onPublish != null)
                  const PopupMenuItem(value: 'publish', child: Text('發布為作品')),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 左邊兩條直的滑桿：上面大小，下面不透明度（跟 Procreate 一樣的位置）。上下有 +／− 微調。
  Widget _sideSliders() {
    // 大小用對數刻度，細筆比較好調。
    const minS = PaintTools.minSize, maxS = PaintTools.maxSize;
    double toPos(double s) => math.log(s / minS) / math.log(maxS / minS);
    double fromPos(double p) => minS * math.pow(maxS / minS, p);

    Widget step(IconData icon, String tip, VoidCallback onTap) => _RepeatButton(
          icon: icon,
          tooltip: tip,
          onTap: onTap,
        );

    Widget slider(
      double value,
      ValueChanged<double> onChanged,
      String label,
      VoidCallback plus,
      VoidCallback minus,
      String name,
    ) {
      return Expanded(
        child: Container(
          width: 44,
          margin: const EdgeInsets.symmetric(vertical: 4),
          decoration: BoxDecoration(
            color: context.appColors.panel.withValues(alpha: 0.9),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: context.appColors.line),
          ),
          child: Column(
            children: [
              step(Icons.add, '$name加大', plus),
              Expanded(
                child: RotatedBox(
                  quarterTurns: 3,
                  child: SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 4,
                      overlayShape: SliderComponentShape.noOverlay,
                      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
                    ),
                    child: Slider(value: value, onChanged: onChanged),
                  ),
                ),
              ),
              Text(label, style: TextStyle(fontSize: 10, color: context.appColors.sub)),
              step(Icons.remove, '$name減小', minus),
            ],
          ),
        ),
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 520),
      child: Column(
        children: [
          slider(
            toPos(tools.size).clamp(0.0, 1.0),
            (p) => tools.setSize(fromPos(p)),
            tools.size >= 10 ? tools.size.round().toString() : tools.size.toStringAsFixed(1),
            () => tools.stepSize(1),
            () => tools.stepSize(-1),
            '筆刷',
          ),
          slider(
            tools.opacity,
            tools.setOpacity,
            '${(tools.opacity * 100).round()}%',
            () => tools.stepOpacity(1),
            () => tools.stepOpacity(-1),
            '不透明度',
          ),
        ],
      ),
    );
  }
}

/// 按住會一直重複的小按鈕（+／−）。
class _RepeatButton extends StatefulWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  const _RepeatButton({required this.icon, required this.tooltip, required this.onTap});

  @override
  State<_RepeatButton> createState() => _RepeatButtonState();
}

class _RepeatButtonState extends State<_RepeatButton> {
  Timer? _timer;

  void _start() {
    widget.onTap();
    _timer?.cancel();
    _timer = Timer(const Duration(milliseconds: 400), () {
      _timer = Timer.periodic(const Duration(milliseconds: 80), (_) => widget.onTap());
    });
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 用原始的按下／放開事件：手勢辨識在網頁上偶爾收不到放開，會一直加下去。
    return Tooltip(
      message: widget.tooltip,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => _start(),
        onPointerUp: (_) => _stop(),
        onPointerCancel: (_) => _stop(),
        child: SizedBox(
          width: 44,
          height: 36,
          child: Icon(widget.icon, size: 20, color: context.appColors.text),
        ),
      ),
    );
  }
}

/// 下方浮動列的外框。
class _Bar extends StatelessWidget {
  final List<Widget> children;

  const _Bar({required this.children});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 520),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        decoration: BoxDecoration(
          color: context.appColors.panel.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: context.appColors.line),
        ),
        child: Row(children: children),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final IconData icon;
  final String text;

  const _Chip({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: context.appColors.panel.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.appColors.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: context.appColors.primary),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }
}
