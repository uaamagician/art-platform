import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../services/content_filter_service.dart';
import '../theme/app_theme.dart';
import '../utils/disclaimer.dart';
import '../widgets/content_filter_switches.dart';

class _HomeLayoutSwitch extends StatelessWidget {
  const _HomeLayoutSwitch();

  @override
  Widget build(BuildContext context) {
    final preferences = ContentFilterService.instance;
    return ListenableBuilder(
      listenable: preferences,
      builder: (context, _) => SwitchListTile(
        title: const Text('主頁版面改為雙排'),
        value: preferences.homeTwoColumn,
        onChanged: preferences.setHomeTwoColumn,
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('登出？'),
        actions: [
          TextButton(
            style: cancelButtonStyle(context),
            onPressed: () => Navigator.pop(context, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('登出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AuthService().signOut();
    if (context.mounted) Navigator.of(context).pop();
  }

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(
      title,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
    ),
  );

  Widget _textCard(BuildContext context, String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: context.appColors.card,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: context.appColors.line),
    ),
    child: Text(
      text,
      style: TextStyle(height: 1.6, color: context.appColors.sub),
    ),
  );

  Future<void> _setThemeMode(BuildContext context, ThemeMode mode) async {
    try {
      await AppThemeController.instance.setThemeMode(mode);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('無法儲存外觀設定：$error')));
      }
    }
  }

  Widget _appearanceCard(BuildContext context) {
    final mode = AppThemeController.instance.themeMode;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              mode == ThemeMode.dark ? '目前使用深色模式' : '目前使用淺色模式',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            SegmentedButton<ThemeMode>(
              segments: const [
                ButtonSegment(
                  value: ThemeMode.light,
                  label: Text('淺色'),
                  icon: Icon(Icons.light_mode_outlined),
                ),
                ButtonSegment(
                  value: ThemeMode.dark,
                  label: Text('深色'),
                  icon: Icon(Icons.dark_mode_outlined),
                ),
              ],
              selected: {mode},
              onSelectionChanged: (selection) =>
                  _setThemeMode(context, selection.first),
            ),
            const SizedBox(height: 6),
            Text(
              mode == ThemeMode.dark ? '黑色背景，適合低光環境' : '白色背景，清爽明亮',
              style: TextStyle(color: context.appColors.muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;

    return Scaffold(
      appBar: AppBar(title: const Text('設定')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          _section('內容設定'),
          const Card(child: ContentFilterSwitches()),
          _section('外觀'),
          ListenableBuilder(
            listenable: AppThemeController.instance,
            builder: (context, _) => _appearanceCard(context),
          ),
          _section('偏好'),
          const Card(child: _HomeLayoutSwitch()),
          if (user != null) ...[
            _section('帳號'),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      user.displayName ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      user.email ?? '',
                      style: TextStyle(color: context.appColors.muted),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () => _confirmSignOut(context),
                      child: const Text('登出'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          _section('關於'),
          _textCard(context, aboutText),
          _section('委託免責聲明'),
          _textCard(context, commissionDisclaimer),
        ],
      ),
    );
  }
}
