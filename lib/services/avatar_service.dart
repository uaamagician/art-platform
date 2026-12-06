import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import 'auth_service.dart';
import 'profile_service.dart';

/// 從相簿或相機選一張圖當大頭貼：上傳到 Storage、更新帳號與公開個人資料。
/// 回傳新網址；使用者取消選圖就回傳 null；失敗會丟出例外。
class AvatarService {
  static const _types = {
    'jpg': 'image/jpeg',
    'jpeg': 'image/jpeg',
    'png': 'image/png',
    'webp': 'image/webp',
    'heic': 'image/heic',
  };

  static Future<String?> pickAndUpload(ImageSource source) async {
    final user = AuthService().currentUser;
    if (user == null) return null;
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 90,
    );
    if (image == null) return null;

    final bytes = await image.readAsBytes();
    var ext = image.name.contains('.')
        ? image.name.split('.').last.toLowerCase()
        : 'jpg';
    if (!_types.containsKey(ext)) ext = 'jpg';
    final ref = FirebaseStorage.instance.ref('avatars/${user.uid}/profile.$ext');
    final snapshot = await ref.putData(
      bytes,
      SettableMetadata(contentType: _types[ext]),
    );
    final url = await snapshot.ref.getDownloadURL();
    await user.updatePhotoURL(url);
    await user.reload();
    await ProfileService().updatePhotoUrl(user.uid, url);
    return url;
  }
}
