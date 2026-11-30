import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/content_filter_service.dart';
import '../theme/app_theme.dart';
import '../utils/disclaimer.dart';
import '../widgets/content_filter_switches.dart';
import '../widgets/prompt_dialogs.dart';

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
    final confirmed = await showConfirmDialog(
      context,
      title: '登出？',
      confirmLabel: '登出',
      destructive: true,
    );
    if (!confirmed) return;
    await AuthService().signOut();
    if (context.mounted) Navigator.of(context).pop();
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
        child: Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
      );

  Widget _textCard(String text) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: cardDecoration(),
        child: Text(text,
            style: const TextStyle(fontSize: 13.5, height: 1.6, color: AppColors.sub)),
      );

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
                    Text(user.displayName ?? '', style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(user.email ?? '', style: const TextStyle(color: AppColors.faint)),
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
          _textCard(aboutText),
          _section('委託免責聲明'),
          _textCard(commissionDisclaimer),
        ],
      ),
    );
  }
}
