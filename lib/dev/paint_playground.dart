// 茶繪測試頁：不用登入、不用 Firebase，兩個「使用者」共用一個模擬房間。
//
// 在 A 畫完按「儲存」，B 那邊就會出現（模擬 150ms 網路延遲），反過來也一樣。
//
// 執行方式（任選一個）：
//   flutter run -t lib/dev/paint_playground.dart            （手機／平板）
//   flutter run -d chrome -t lib/dev/paint_playground.dart  （電腦瀏覽器）

import 'package:material_ui/material_ui.dart';

import '../paint/document.dart';
import '../paint/sync.dart';
import '../paint/ui/paint_canvas.dart';
import '../paint/ui/paint_studio.dart';
import '../theme/app_theme.dart';

void main() => runApp(const PaintPlaygroundApp());

class PaintPlaygroundApp extends StatelessWidget {
  const PaintPlaygroundApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '茶繪測試',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(Brightness.light),
      darkTheme: buildAppTheme(Brightness.dark),
      home: const PaintPlayground(),
    );
  }
}

class PaintPlayground extends StatefulWidget {
  final Duration latency;

  const PaintPlayground({super.key, this.latency = const Duration(milliseconds: 150)});

  @override
  State<PaintPlayground> createState() => _PaintPlaygroundState();
}

class _User {
  final String name;
  final PaintDocument doc;
  final tools = PaintTools();
  final view = CanvasView();

  _User(this.name, this.doc);

  void dispose() {
    doc.dispose();
    tools.dispose();
    view.dispose();
  }
}

class _PaintPlaygroundState extends State<PaintPlayground> {
  late final LoopbackPaintHub _hub = LoopbackPaintHub(latency: widget.latency);
  late final List<_User> _users = [
    _User('小A', PaintDocument(sync: _hub.client('a'))..attach()),
    _User('小B', PaintDocument(sync: _hub.client('b'))..attach()),
  ];
  int _tab = 0;

  @override
  void dispose() {
    for (final u in _users) {
      u.dispose();
    }
    super.dispose();
  }

  Widget _studio(_User u) => PaintStudio(doc: u.doc, tools: u.tools, view: u.view);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Scaffold(
      appBar: AppBar(
        title: const Text('茶繪測試（兩人同步）'),
        bottom: wide
            ? null
            : PreferredSize(
                preferredSize: const Size.fromHeight(44),
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: [
                      for (var i = 0; i < _users.length; i++)
                        ButtonSegment(value: i, label: Text(_users[i].name)),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                ),
              ),
      ),
      body: wide
          ? Row(
              children: [
                for (var i = 0; i < _users.length; i++) ...[
                  if (i > 0) const VerticalDivider(width: 1),
                  Expanded(
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(6),
                          child: Text(_users[i].name,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                        ),
                        Expanded(child: _studio(_users[i])),
                      ],
                    ),
                  ),
                ],
              ],
            )
          : IndexedStack(
              index: _tab,
              children: [for (final u in _users) _studio(u)],
            ),
    );
  }
}
