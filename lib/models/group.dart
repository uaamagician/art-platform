import 'package:cloud_firestore/cloud_firestore.dart';

/// 群組裡的身分。訪客也在 memberIds 裡（看得到聊天室和白板），只是權限比較少。
enum GroupRole {
  owner('服主'),
  admin('管理員'),
  member('成員'),
  guest('訪客');

  final String label;
  const GroupRole(this.label);
}

/// 誰可以在白板上畫畫。
enum DrawPolicy {
  all('所有人（包含訪客）'),
  members('成員以上'),
  admins('只有服主和管理員');

  final String label;
  const DrawPolicy(this.label);

  static DrawPolicy parse(Object? v) =>
      DrawPolicy.values.firstWhere((p) => p.name == v, orElse: () => DrawPolicy.members);
}

class Group {
  final String id;
  final String name;
  final String description;
  final String ownerId;
  final List<String> memberIds;
  final List<String> adminIds;
  final List<String> guestIds;

  /// 被禁止畫畫的人（搞破壞的）。
  final List<String> paintBannedIds;
  final DrawPolicy drawPolicy;
  final bool locked;
  final String lastMessage;
  final Timestamp? lastMessageAt;
  final Timestamp? createdAt;

  /// 私人群組不會出現在「探索群組」，只能用邀請碼加入。
  final bool isPrivate;

  /// 群組頭像（Storage 網址），空字串就顯示名稱第一個字。
  final String photoUrl;

  const Group({
    required this.id,
    required this.name,
    required this.description,
    required this.ownerId,
    required this.memberIds,
    this.adminIds = const [],
    this.guestIds = const [],
    this.paintBannedIds = const [],
    this.drawPolicy = DrawPolicy.members,
    required this.locked,
    required this.lastMessage,
    required this.lastMessageAt,
    required this.createdAt,
    this.isPrivate = false,
    this.photoUrl = '',
  });

  int get memberCount => memberIds.length;

  bool isMember(String? uid) => uid != null && memberIds.contains(uid);

  GroupRole? roleOf(String? uid) {
    if (uid == null || !memberIds.contains(uid)) return null;
    if (uid == ownerId) return GroupRole.owner;
    if (adminIds.contains(uid)) return GroupRole.admin;
    if (guestIds.contains(uid)) return GroupRole.guest;
    return GroupRole.member;
  }

  /// 服主或管理員。
  bool canManage(String? uid) {
    final r = roleOf(uid);
    return r == GroupRole.owner || r == GroupRole.admin;
  }

  bool isPaintBanned(String? uid) => uid != null && paintBannedIds.contains(uid);

  /// 這個人現在可以在白板上畫畫嗎（資料庫規則也是一樣的判斷）。
  bool canPaint(String? uid) {
    final r = roleOf(uid);
    if (r == null || isPaintBanned(uid)) return false;
    if (r == GroupRole.owner || r == GroupRole.admin) return true;
    if (locked) return false;
    return switch (drawPolicy) {
      DrawPolicy.all => true,
      DrawPolicy.members => r == GroupRole.member,
      DrawPolicy.admins => false,
    };
  }

  /// [actor] 可以管理 [target] 嗎（改身分、禁畫、移出）。服主管所有人；管理員只能管成員和訪客。
  bool canModerate(String actor, String target) {
    if (actor == target) return false;
    final a = roleOf(actor), t = roleOf(target);
    if (a == GroupRole.owner) return t != GroupRole.owner;
    if (a == GroupRole.admin) return t == GroupRole.member || t == GroupRole.guest;
    return false;
  }

  factory Group.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    return Group(
      id: doc.id,
      name: data['name'] as String? ?? '',
      description: data['description'] as String? ?? '',
      ownerId: data['ownerId'] as String? ?? '',
      memberIds: List<String>.from(data['memberIds'] ?? const []),
      adminIds: List<String>.from(data['adminIds'] ?? const []),
      guestIds: List<String>.from(data['guestIds'] ?? const []),
      paintBannedIds: List<String>.from(data['paintBannedIds'] ?? const []),
      drawPolicy: DrawPolicy.parse(data['drawPolicy']),
      locked: data['locked'] == true,
      lastMessage: data['lastMessage'] as String? ?? '',
      lastMessageAt: data['lastMessageAt'] as Timestamp?,
      createdAt: data['createdAt'] as Timestamp?,
      isPrivate: data['isPrivate'] == true,
      photoUrl: data['photoUrl'] as String? ?? '',
    );
  }
}

class GroupMessage {
  final String id;
  final String userId;
  final String userName;
  final String userPhotoUrl;
  final String text;
  final Timestamp? createdAt;

  /// 圖片訊息（kind 是 'image' 或 'board'）。'board' 是從白板發布的原畫質畫布。
  final String kind;
  final String imageUrl;
  final int imageWidth;
  final int imageHeight;

  const GroupMessage({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhotoUrl,
    required this.text,
    required this.createdAt,
    this.kind = 'text',
    this.imageUrl = '',
    this.imageWidth = 0,
    this.imageHeight = 0,
  });

  bool get hasImage => imageUrl.isNotEmpty;

  factory GroupMessage.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    return GroupMessage(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      userName: data['userName'] as String? ?? '',
      userPhotoUrl: data['userPhotoUrl'] as String? ?? '',
      text: data['text'] as String? ?? '',
      createdAt: data['createdAt'] as Timestamp?,
      kind: data['kind'] as String? ?? 'text',
      imageUrl: data['imageUrl'] as String? ?? '',
      imageWidth: (data['imageWidth'] as num?)?.toInt() ?? 0,
      imageHeight: (data['imageHeight'] as num?)?.toInt() ?? 0,
    );
  }
}

/// One pen stroke on the shared whiteboard. Points are normalized to 0..1.
class Stroke {
  final String id;
  final String userId;
  final int color;
  final double width;
  final List<double> points;
  final Timestamp? createdAt;

  const Stroke({
    required this.id,
    required this.userId,
    required this.color,
    required this.width,
    required this.points,
    required this.createdAt,
  });

  factory Stroke.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    return Stroke(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      color: (data['color'] as num?)?.toInt() ?? 0xFF221E1B,
      width: (data['width'] as num?)?.toDouble() ?? 4,
      points: [
        for (final v in (data['points'] as List<dynamic>? ?? const []))
          (v as num).toDouble(),
      ],
      createdAt: data['createdAt'] as Timestamp?,
    );
  }
}
