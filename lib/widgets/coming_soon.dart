import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// 框架階段共用：還沒接功能的按鈕先呼叫這個，做好之後換成自己的程式。
void showComingSoon(BuildContext context) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(const SnackBar(content: Text('這個功能還在開發中')));
}

/// 標示「這一頁目前是示範資料」。接上真的資料後就可以拿掉。
class DemoBanner extends StatelessWidget {
  final EdgeInsetsGeometry margin;

  const DemoBanner({
    super.key,
    this.margin = const EdgeInsets.fromLTRB(16, 4, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: margin,
      child: Text(
        '版面示意（示範資料），功能開發中',
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 12, color: context.appColors.faint),
      ),
    );
  }
}

/// 長得像追蹤按鈕的小膠囊，給示範資料用（不會寫入資料庫）。
class DemoPill extends StatelessWidget {
  final String label;

  const DemoPill(this.label, {super.key});

  @override
  Widget build(BuildContext context) {
    return FilledButton(
      onPressed: () => showComingSoon(context),
      style: FilledButton.styleFrom(
        minimumSize: const Size(64, 32),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
      ),
      child: Text(label),
    );
  }
}

/// 示範用的創作者列（創作者名錄、搜尋結果、粉絲列表共用）。
class DemoPersonRow extends StatelessWidget {
  final String name;
  final String bio;

  const DemoPersonRow({super.key, required this.name, this.bio = ''});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: CircleAvatar(
        radius: 24,
        backgroundColor: context.appColors.avatarBg,
        child: Text(
          name.characters.first,
          style: TextStyle(
            color: context.appColors.avatarText,
            fontSize: 19,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: bio.isEmpty
          ? null
          : Text(bio, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const DemoPill('追蹤'),
      onTap: () => showComingSoon(context),
    );
  }
}
