import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../services/content_filter_service.dart';
import '../theme/app_theme.dart';
import '../utils/disclaimer.dart';
import '../widgets/content_filter_switches.dart';

import 'package:image_picker/image_picker.dart';

import 'package:firebase_storage/firebase_storage.dart'; //new_add
import '../services/profile_service.dart'; //new_add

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

  Future<void> _pickAvatar(BuildContext context) async {
    final picker = ImagePicker();

    final XFile? image = await picker.pickImage(
      source: ImageSource.gallery,
    );

    if (image == null) return;

    final user = AuthService().currentUser;
    if (user == null) return;

    try {
      final bytes = await image.readAsBytes();

      // 取得圖片副檔名
      final extension = image.name.split('.').last.toLowerCase();

      // 判斷圖片格式
      final contentTypeMap = {
        'jpg': 'image/jpeg',
        'jpeg': 'image/jpeg',
        'png': 'image/png',
        'webp': 'image/webp',
      };

      if (!contentTypeMap.containsKey(extension)) {
        throw Exception('不支援的圖片格式：$extension');
      }

      // 建立 Storage 儲存路徑
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('avatars/${user.uid}/profile.$extension');

      // 設定圖片格式
      final metadata = SettableMetadata(
        contentType: contentTypeMap[extension],
      );

      // 上傳圖片
      final snapshot = await storageRef.putData(
        bytes,
        metadata,
      );

      final downloadUrl = await snapshot.ref.getDownloadURL();
      //new_add(start)
        // 更新 Firebase Auth 的頭像網址
        await user.updatePhotoURL(downloadUrl);

        // 重新載入使用者資料
        await user.reload();

        // 更新 Firestore 的公開個人資料
        await ProfileService().updatePhotoUrl(
          user.uid,
          downloadUrl,
        );
      //new_add(end)
      debugPrint('圖片上傳成功！');
      debugPrint('圖片網址：$downloadUrl');

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('頭像圖片上傳成功！')),
      );
    } catch (e) {
      debugPrint('圖片上傳失敗：$e');

      if (!context.mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('圖片上傳失敗：$e')),
      );
    }
  }

  Future<void> _confirmSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('登出？'),
        actions: [
          TextButton(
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

  Widget _textCard(String text) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.line),
    ),
    child: Text(
      text,
      style: const TextStyle(height: 1.6, color: Color(0xFF5C544C)),
    ),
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
            _section('個人檔案設定'),
            Card(
              child: ListTile(
                leading: const Icon(Icons.account_circle_outlined),
                title: const Text('更改頭像'),
                subtitle: const Text('上傳圖片作為個人檔案頭像'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickAvatar(context),
              ),
            ),
          ],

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
                      style: const TextStyle(color: AppColors.muted),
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
          _textCard(aboutText),
          _section('委託免責聲明'),
          _textCard(commissionDisclaimer),
        ],
      ),
    );
  }
}
