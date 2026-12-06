import 'package:material_ui/material_ui.dart';

import 'motion.dart';

/// 內建貼圖：花拉加上一句話。貼圖在訊息裡只存代號（文字訊息 `[[st:代號]]`），
/// 所以不用上傳圖片，也不用改資料庫規則；舊版 App 會看到那段文字。
class ChatSticker {
  final String id;
  final String asset;
  final String label;

  const ChatSticker(this.id, this.asset, this.label);

  static const prefix = '[[st:';
  static const suffix = ']]';

  String get messageText => '$prefix$id$suffix';

  static ChatSticker? parse(String text) {
    if (!text.startsWith(prefix) || !text.endsWith(suffix)) return null;
    final id = text.substring(prefix.length, text.length - suffix.length);
    for (final s in all) {
      if (s.id == id) return s;
    }
    return null;
  }

  static const all = [
    ChatSticker('hi', 'assets/mascot/idle.png', '嗨！'),
    ChatSticker('morning', 'assets/mascot/happy_1.png', '早安'),
    ChatSticker('great', 'assets/mascot/happy_2.png', '太棒了'),
    ChatSticker('thanks', 'assets/mascot/happy_3.png', '謝謝你'),
    ChatSticker('ok', 'assets/mascot/idle.png', '收到'),
    ChatSticker('love', 'assets/mascot/happy_1.png', '好喜歡'),
    ChatSticker('haha', 'assets/mascot/happy_3.png', '哈哈哈'),
    ChatSticker('go', 'assets/mascot/happy_2.png', '加油！'),
    ChatSticker('cry', 'assets/mascot/sad_1.png', '嗚嗚嗚'),
    ChatSticker('tired', 'assets/mascot/sad_2.png', '好累喔'),
    ChatSticker('nooo', 'assets/mascot/sad_3.png', '不要啊'),
    ChatSticker('help', 'assets/mascot/sad_4.png', '救命'),
    ChatSticker('deadline', 'assets/mascot/sad_2.png', '趕稿中'),
    ChatSticker('sorry', 'assets/mascot/sad_1.png', '對不起'),
    ChatSticker('sleep', 'assets/mascot/sad_4.png', '想睡覺'),
    ChatSticker('night', 'assets/mascot/idle.png', '晚安'),
  ];
}

/// 一張貼圖：花拉在上，白字加青綠描邊的一句話在下，像貼紙。
class StickerView extends StatelessWidget {
  final ChatSticker sticker;
  final double size;

  const StickerView({super.key, required this.sticker, this.size = 120});

  @override
  Widget build(BuildContext context) {
    final fontSize = size * 0.19;
    TextStyle style({Paint? foreground, Color? color}) => TextStyle(
      fontSize: fontSize,
      fontWeight: FontWeight.w900,
      letterSpacing: 1,
      color: color,
      foreground: foreground,
    );
    return SizedBox(
      width: size,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            sticker.asset,
            height: size * 0.82,
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
          SizedBox(height: size * 0.02),
          Stack(
            children: [
              Text(
                sticker.label,
                style: style(
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = fontSize * 0.34
                    ..strokeJoin = StrokeJoin.round
                    ..color = const Color(0xFF1F7F80),
                ),
              ),
              Text(sticker.label, style: style(color: Colors.white)),
            ],
          ),
        ],
      ),
    );
  }
}

/// 貼圖面板：蓋在輸入欄下面（取代鍵盤），點一張就送出。
class StickerPanel extends StatelessWidget {
  final ValueChanged<ChatSticker> onPick;

  const StickerPanel({super.key, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 270,
      child: GridView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 4,
          mainAxisSpacing: 10,
          crossAxisSpacing: 6,
          childAspectRatio: 0.82,
        ),
        itemCount: ChatSticker.all.length,
        itemBuilder: (context, i) {
          final s = ChatSticker.all[i];
          return Pressable(
            onTap: () => onPick(s),
            child: FittedBox(child: StickerView(sticker: s, size: 100)),
          );
        },
      ),
    );
  }
}
