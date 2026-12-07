import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

import 'auth_service.dart';
import 'profile_service.dart';

/// 從相簿或相機選圖，上傳當大頭貼或封面橫幅。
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
    final url = await _pickInto(user.uid, 'avatar', source, 1024);
    if (url == null) return null;
    await user.updatePhotoURL(url);
    await user.reload();
    await ProfileService().updatePhotoUrl(user.uid, url);
    return url;
  }

  static Future<String?> pickAndUploadCover() async {
    final user = AuthService().currentUser;
    if (user == null) return null;
    final url = await _pickInto(user.uid, 'cover', ImageSource.gallery, 1600);
    if (url == null) return null;
    await ProfileService().updateCoverUrl(user.uid, url);
    return url;
  }

  // 放在 posts/{uid}/ 底下：現有的 Storage 規則已經允許，不用另外部署。
  static Future<String?> _pickInto(
    String uid,
    String name,
    ImageSource source,
    double maxSize,
  ) async {
    final image = await ImagePicker().pickImage(
      source: source,
      maxWidth: maxSize,
      maxHeight: maxSize,
      imageQuality: 90,
    );
    if (image == null) return null;

    final bytes = await image.readAsBytes();
    var ext = image.name.contains('.')
        ? image.name.split('.').last.toLowerCase()
        : 'jpg';
    if (!_types.containsKey(ext)) ext = 'jpg';
    final ref = FirebaseStorage.instance.ref('posts/$uid/profile/$name.$ext');
    final snapshot = await ref.putData(
      bytes,
      SettableMetadata(contentType: _types[ext]),
    );
    return snapshot.ref.getDownloadURL();
  }
}
