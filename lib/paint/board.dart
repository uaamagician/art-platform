// 群組裡的畫布（一個群組可以有很多張，畫完一張可以再開下一張）。
//
// 資料在 groups/{groupId}/boards/{boardId}，每張畫布底下有自己的 layers、strokes。
// 誰正在哪張畫布畫畫，記在 groups/{groupId}/presence/{uid}（畫的時候最多 20 秒寫一次）。

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../services/firestore_service.dart';

/// 新畫布可以選的大小（都是橫式）。
enum BoardSize {
  normal('標準', 2048, 1152),
  large('大', 3072, 1728),
  huge('超大', 4096, 2304);

  final String label;
  final int width;
  final int height;
  const BoardSize(this.label, this.width, this.height);

  /// 越大的畫布每個圖層越吃記憶體，圖層上限少一點，手機才不會當掉。
  int get maxLayers => switch (this) {
        BoardSize.normal => 20,
        BoardSize.large => 14,
        BoardSize.huge => 8,
      };
}

class Board {
  final String id;
  final String name;
  final int width;
  final int height;
  final String createdBy;
  final double order;

  const Board({
    required this.id,
    required this.name,
    required this.width,
    required this.height,
    required this.createdBy,
    required this.order,
  });

  int get maxLayers {
    final area = width * height;
    if (area > 3072 * 1728) return BoardSize.huge.maxLayers;
    if (area > 2048 * 1152) return BoardSize.large.maxLayers;
    return BoardSize.normal.maxLayers;
  }

  factory Board.fromMap(String id, Map<String, dynamic> m) => Board(
        id: id,
        name: m['name'] as String? ?? '畫布',
        width: ((m['width'] as num?)?.toInt() ?? 3072).clamp(256, 4096),
        height: ((m['height'] as num?)?.toInt() ?? 1728).clamp(256, 4096),
        createdBy: m['createdBy'] as String? ?? '',
        order: (m['order'] as num?)?.toDouble() ?? 0,
      );
}

/// 有人正在某張畫布上畫畫。
class Presence {
  final String uid;
  final String boardId;
  final String name;
  final String photoUrl;
  final DateTime at;

  const Presence({
    required this.uid,
    required this.boardId,
    required this.name,
    required this.photoUrl,
    required this.at,
  });
}

class BoardService {
  final String groupId;
  final FirebaseFirestore _db;

  BoardService(this.groupId, {FirebaseFirestore? db}) : _db = db ?? appFirestore;

  DocumentReference<Map<String, dynamic>> get _group => _db.collection('groups').doc(groupId);
  CollectionReference<Map<String, dynamic>> get _boards => _group.collection('boards');

  Stream<List<Board>> boards() => _boards.snapshots().map((s) {
        final list = [for (final d in s.docs) Board.fromMap(d.id, d.data())];
        list.sort((a, b) => a.order.compareTo(b.order));
        return list;
      });

  Future<String> create({
    required String name,
    required BoardSize size,
    required String uid,
    required double order,
  }) async {
    final ref = _boards.doc();
    await ref.set({
      'name': name,
      'width': size.width,
      'height': size.height,
      'createdBy': uid,
      'order': order,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  Future<void> rename(String boardId, String name) => _boards.doc(boardId).update({'name': name});

  /// 刪除畫布（連同上面所有的筆畫、圖層）。
  Future<void> delete(String boardId) async {
    final board = _boards.doc(boardId);
    for (final name in ['strokes', 'layers']) {
      while (true) {
        final snap = await board.collection(name).limit(400).get();
        if (snap.docs.isEmpty) break;
        final batch = _db.batch();
        for (final d in snap.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
      }
    }
    await board.delete();
  }

  /// 最近 60 秒內有在畫的人。
  Stream<List<Presence>> presence() => _group.collection('presence').snapshots().map((s) {
        final now = DateTime.now();
        return [
          for (final d in s.docs)
            if (d.data()['at'] is Timestamp)
              Presence(
                uid: d.id,
                boardId: d.data()['boardId'] as String? ?? '',
                name: d.data()['name'] as String? ?? '',
                photoUrl: d.data()['photoUrl'] as String? ?? '',
                at: (d.data()['at'] as Timestamp).toDate(),
              ),
        ].where((p) => now.difference(p.at).inSeconds < 60).toList();
      });

  DateTime? _lastPresence;
  String? _lastBoard;

  /// 我正在 [boardId] 畫畫。同一張畫布 20 秒內只寫一次，省資料庫寫入。
  Future<void> markDrawing(String uid, String boardId, {String name = '', String photoUrl = ''}) async {
    final now = DateTime.now();
    if (_lastBoard == boardId &&
        _lastPresence != null &&
        now.difference(_lastPresence!).inSeconds < 20) {
      return;
    }
    _lastPresence = now;
    _lastBoard = boardId;
    try {
      await _group.collection('presence').doc(uid).set({
        'boardId': boardId,
        'name': name,
        'photoUrl': photoUrl,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (_) {
      // 顯示誰在畫只是輔助，失敗沒關係。
    }
  }

  Future<void> clearPresence(String uid) async {
    if (_lastPresence == null) return;
    _lastPresence = null;
    _lastBoard = null;
    try {
      await _group.collection('presence').doc(uid).delete();
    } catch (_) {}
  }
}
