import 'dart:math';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/group.dart';
import 'firestore_service.dart';

class GroupService {
  CollectionReference<Map<String, dynamic>> get _col =>
      appFirestore.collection('groups');

  Stream<List<Group>> myGroupsStream(String uid) => _col
      .where('memberIds', arrayContains: uid)
      .snapshots()
      .map((s) => _sortByActivity(s.docs.map(Group.fromDoc).toList()));

  Future<List<Group>> discover(String uid) async {
    final snap = await _col.orderBy('createdAt', descending: true).limit(60).get();
    return snap.docs
        .map(Group.fromDoc)
        .where((g) => !g.isMember(uid) && !g.isPrivate)
        .toList();
  }

  Stream<Group?> groupStream(String id) =>
      _col.doc(id).snapshots().map((s) => s.exists ? Group.fromDoc(s) : null);

  Future<String> create({
    required User user,
    required String name,
    required String description,
    bool isPrivate = false,
    Uint8List? photo,
    String photoType = 'image/jpeg',
  }) async {
    final ref = _col.doc();
    await ref.set({
      'name': name,
      'description': description,
      'ownerId': user.uid,
      'memberIds': [user.uid],
      'locked': false,
      'isPrivate': isPrivate,
      'photoUrl': '',
      'lastMessage': '',
      'createdAt': FieldValue.serverTimestamp(),
    });
    // 頭像和邀請碼是附加的：失敗了群組還是建好了，之後可以在成員頁補上。
    if (photo != null) {
      try {
        await setPhoto(ref.id, user.uid, photo, photoType);
      } catch (_) {}
    }
    try {
      await ensureInviteCode(ref.id);
    } catch (_) {}
    return ref.id;
  }

  // ---- 邀請碼（傳送碼）---------------------------------------------------------
  // 碼本體放在 groups/{id}/secrets/invite（只有成員讀得到），
  // 另外用 groupInvites/{碼} 讓人「輸入碼就找得到群組」，但不能列出全部。

  static const _codeChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'; // 沒有容易看錯的 0 O 1 I
  static final _random = Random.secure();

  CollectionReference<Map<String, dynamic>> get _invites =>
      appFirestore.collection('groupInvites');

  DocumentReference<Map<String, dynamic>> _secret(String groupId) =>
      _col.doc(groupId).collection('secrets').doc('invite');

  String _randomCode() => List.generate(
        6,
        (_) => _codeChars[_random.nextInt(_codeChars.length)],
      ).join();

  /// 目前的邀請碼；不是成員或還沒有碼就回 null。
  Future<String?> inviteCode(String groupId) async {
    try {
      final snap = await _secret(groupId).get();
      return snap.data()?['code'] as String?;
    } catch (_) {
      return null;
    }
  }

  /// 取得邀請碼，沒有就產生一個（舊群組也能補）。[regenerate] 會換新碼，舊碼立刻失效。只有服主能做。
  Future<String> ensureInviteCode(String groupId, {bool regenerate = false}) async {
    final existing = await inviteCode(groupId);
    if (existing != null && !regenerate) return existing;
    for (var i = 0; i < 6; i++) {
      final code = _randomCode();
      if ((await _invites.doc(code).get()).exists) continue;
      final batch = appFirestore.batch();
      batch.set(_invites.doc(code), {
        'groupId': groupId,
        'createdAt': FieldValue.serverTimestamp(),
      });
      batch.set(_secret(groupId), {'code': code});
      if (existing != null) batch.delete(_invites.doc(existing));
      await batch.commit();
      return code;
    }
    throw StateError('產生邀請碼失敗');
  }

  /// 用邀請碼加入群組，回傳群組 id。找不到碼會丟 [GroupCodeNotFound]。
  Future<String> joinByCode(String code, String uid) async {
    final normalized = code.trim().toUpperCase();
    if (normalized.isEmpty) throw const GroupCodeNotFound();
    final invite = await _invites.doc(normalized).get();
    final groupId = invite.data()?['groupId'] as String?;
    if (!invite.exists || groupId == null) throw const GroupCodeNotFound();
    final group = await _col.doc(groupId).get();
    if (!group.exists) throw const GroupCodeNotFound();
    if (Group.fromDoc(group).isMember(uid)) return groupId;

    // 先交「通行證」（規則會檢查碼對不對），再加入，最後把通行證收掉。
    final pass = _col.doc(groupId).collection('joins').doc(uid);
    await pass.set({'code': normalized, 'createdAt': FieldValue.serverTimestamp()});
    try {
      await _col.doc(groupId).update({'memberIds': FieldValue.arrayUnion([uid])});
    } finally {
      try {
        await pass.delete();
      } catch (_) {}
    }
    return groupId;
  }

  // ---- 群組頭像、公開／私人 -----------------------------------------------------

  /// 換群組頭像（服主或管理員）。圖片存在自己的資料夾 groups/{群組}/{uid}/avatar/。
  Future<String> setPhoto(
    String groupId,
    String uid,
    Uint8List bytes,
    String contentType,
  ) async {
    final ext = contentType.split('/').last.replaceAll('jpeg', 'jpg');
    final file = FirebaseStorage.instance.ref(
      'groups/$groupId/$uid/avatar/${DateTime.now().millisecondsSinceEpoch}.$ext',
    );
    await file.putData(bytes, SettableMetadata(contentType: contentType));
    final url = await file.getDownloadURL();
    final old = (await _col.doc(groupId).get()).data()?['photoUrl'] as String?;
    await _col.doc(groupId).update({'photoUrl': url});
    if (old != null && old.isNotEmpty) {
      // 舊頭像盡量刪掉；不是自己上傳的就刪不掉，沒關係。
      try {
        await FirebaseStorage.instance.refFromURL(old).delete();
      } catch (_) {}
    }
    return url;
  }

  /// 公開／私人（服主）。私人群組不會出現在探索，只能用邀請碼加入。
  Future<void> setPrivate(String groupId, bool value) =>
      _col.doc(groupId).update({'isPrivate': value});

  Future<void> join(String groupId, String uid) =>
      _col.doc(groupId).update({'memberIds': FieldValue.arrayUnion([uid])});

  Future<void> leave(String groupId, String uid) =>
      _col.doc(groupId).update({'memberIds': FieldValue.arrayRemove([uid])});

  /// 移出成員（服主或管理員）。身分、禁畫的紀錄也一起清掉。
  Future<void> kick(String groupId, String uid) => _col.doc(groupId).update({
        'memberIds': FieldValue.arrayRemove([uid]),
        'adminIds': FieldValue.arrayRemove([uid]),
        'guestIds': FieldValue.arrayRemove([uid]),
        'paintBannedIds': FieldValue.arrayRemove([uid]),
      });

  /// 改身分。管理員只有服主能設定；成員、訪客服主和管理員都能改。
  Future<void> setRole(String groupId, String uid, GroupRole role) {
    final update = <String, Object>{
      'guestIds': role == GroupRole.guest
          ? FieldValue.arrayUnion([uid])
          : FieldValue.arrayRemove([uid]),
    };
    if (role == GroupRole.admin) {
      update['adminIds'] = FieldValue.arrayUnion([uid]);
      update['paintBannedIds'] = FieldValue.arrayRemove([uid]);
    }
    return _col.doc(groupId).update(update);
  }

  /// 取消管理員（只有服主）。
  Future<void> removeAdmin(String groupId, String uid, {GroupRole to = GroupRole.member}) =>
      _col.doc(groupId).update({
        'adminIds': FieldValue.arrayRemove([uid]),
        if (to == GroupRole.guest) 'guestIds': FieldValue.arrayUnion([uid]),
      });

  /// 禁止／恢復畫畫。
  Future<void> setPaintBanned(String groupId, String uid, bool banned) =>
      _col.doc(groupId).update({
        'paintBannedIds':
            banned ? FieldValue.arrayUnion([uid]) : FieldValue.arrayRemove([uid]),
      });

  Future<void> setDrawPolicy(String groupId, DrawPolicy policy) =>
      _col.doc(groupId).update({'drawPolicy': policy.name});

  Future<void> setLocked(String groupId, bool locked) =>
      _col.doc(groupId).update({'locked': locked});

  Future<void> deleteGroup(String groupId) async {
    // 每張畫布底下的筆畫、圖層先刪掉。
    final boards = await _col.doc(groupId).collection('boards').get();
    for (final board in boards.docs) {
      for (final name in ['strokes', 'layers']) {
        while (true) {
          final snap = await board.reference.collection(name).limit(400).get();
          if (snap.docs.isEmpty) break;
          final batch = appFirestore.batch();
          for (final doc in snap.docs) {
            batch.delete(doc.reference);
          }
          await batch.commit();
        }
      }
    }
    // 邀請碼的對照也一起清掉。
    try {
      final code = await inviteCode(groupId);
      if (code != null) await _invites.doc(code).delete();
    } catch (_) {}
    for (final name in ['messages', 'strokes', 'layers', 'boards', 'presence', 'brushes', 'secrets']) {
      while (true) {
        final snap = await _col.doc(groupId).collection(name).limit(400).get();
        if (snap.docs.isEmpty) break;
        final batch = appFirestore.batch();
        for (final doc in snap.docs) {
          batch.delete(doc.reference);
        }
        await batch.commit();
      }
    }
    await _col.doc(groupId).delete();
  }

  Stream<List<GroupMessage>> messagesStream(String groupId) => _col
      .doc(groupId)
      .collection('messages')
      .orderBy('createdAt', descending: true)
      .limit(100)
      .snapshots()
      .map((s) => s.docs.map(GroupMessage.fromDoc).toList());

  Future<void> sendMessage(String groupId, User user, String text) {
    final batch = appFirestore.batch();
    batch.set(_col.doc(groupId).collection('messages').doc(), {
      'userId': user.uid,
      'userName': user.displayName ?? '',
      'userPhotoUrl': user.photoURL ?? '',
      'text': text,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_col.doc(groupId), {
      'lastMessage': text.startsWith('[[st:')
          ? '[貼圖]'
          : (text.length > 40 ? '${text.substring(0, 40)}…' : text),
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
    return batch.commit();
  }

  /// 傳圖片到群組。[kind] 是 'image'（一般圖片）或 'board'（白板發布的原畫質畫布）。
  /// 圖片原檔存在 Storage：groups/{groupId}/{uid}/chat/…，大家可以下載原圖。
  Future<void> sendImage(
    String groupId,
    User user, {
    required Uint8List bytes,
    required String contentType,
    required int width,
    required int height,
    String kind = 'image',
    String caption = '',
  }) async {
    final ext = contentType.split('/').last.replaceAll('jpeg', 'jpg');
    final msgRef = _col.doc(groupId).collection('messages').doc();
    final file = FirebaseStorage.instance.ref('groups/$groupId/${user.uid}/chat/${msgRef.id}.$ext');
    await file.putData(bytes, SettableMetadata(contentType: contentType));
    final url = await file.getDownloadURL();
    final batch = appFirestore.batch();
    batch.set(msgRef, {
      'userId': user.uid,
      'userName': user.displayName ?? '',
      'userPhotoUrl': user.photoURL ?? '',
      'text': caption,
      'kind': kind,
      'imageUrl': url,
      'imageWidth': width,
      'imageHeight': height,
      'createdAt': FieldValue.serverTimestamp(),
    });
    batch.update(_col.doc(groupId), {
      'lastMessage': kind == 'board' ? '[畫布] $caption' : '[圖片]',
      'lastMessageAt': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> deleteMessage(String groupId, String messageId) =>
      _col.doc(groupId).collection('messages').doc(messageId).delete();

  Stream<List<Stroke>> strokesStream(String groupId) => _col
      .doc(groupId)
      .collection('strokes')
      .orderBy('createdAt')
      .snapshots()
      .map((s) => s.docs.map(Stroke.fromDoc).toList());

  Future<void> addStroke(
    String groupId, {
    required String uid,
    required int color,
    required double width,
    required List<double> points,
  }) {
    return _col.doc(groupId).collection('strokes').add({
      'userId': uid,
      'color': color,
      'width': width,
      'points': points,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteStroke(String groupId, String strokeId) =>
      _col.doc(groupId).collection('strokes').doc(strokeId).delete();

  Future<void> clearBoard(String groupId) async {
    while (true) {
      final snap = await _col.doc(groupId).collection('strokes').limit(400).get();
      if (snap.docs.isEmpty) break;
      final batch = appFirestore.batch();
      for (final doc in snap.docs) {
        batch.delete(doc.reference);
      }
      await batch.commit();
    }
  }

  List<Group> _sortByActivity(List<Group> groups) {
    int stamp(Group g) =>
        (g.lastMessageAt ?? g.createdAt)?.millisecondsSinceEpoch ?? 0;
    groups.sort((a, b) => stamp(b).compareTo(stamp(a)));
    return groups;
  }
}

/// 邀請碼不存在或群組已經不在了。
class GroupCodeNotFound implements Exception {
  const GroupCodeNotFound();
}
