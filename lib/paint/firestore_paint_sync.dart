// 用 Firestore 做群組畫布同步。
//
// 資料位置（權限寫在 firestore.rules）：
// - groups/{groupId}/boards/{boardId}/strokes/{opId}：筆畫、填色、濾鏡、清空圖層等操作（type 欄位區分）。點列存成 Blob。
//   畫的過程不會寫資料庫，按「儲存」才用 batch 一次寫進去。
// - groups/{groupId}/boards/{boardId}/layers/{layerId}：圖層名稱、順序、透明度、混合模式、顯示、剪裁。
// - groups/{groupId}/brushes/{brushId}：群組裡有人匯入的筆刷（整個群組的畫布共用）（筆尖圖、紋理圖、參數）。

import 'dart:async';
import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../services/firestore_service.dart';
import 'model.dart';
import 'sync.dart';

class FirestorePaintSync implements PaintSync {
  final String groupId;
  final String boardId;
  @override
  final String userId;
  final FirebaseFirestore _db;

  FirestorePaintSync({
    required this.groupId,
    required this.boardId,
    required this.userId,
    FirebaseFirestore? db,
  }) : _db = db ?? appFirestore;

  DocumentReference<Map<String, dynamic>> get _group => _db.collection('groups').doc(groupId);
  DocumentReference<Map<String, dynamic>> get _board => _group.collection('boards').doc(boardId);

  /// 操作建立之後不會再改，解析過的就留著，不用每次快照都重新解析。
  final Map<String, PaintOp?> _parsed = {};

  @override
  Stream<List<PaintOp>> get ops => _board.collection('strokes').snapshots().map((snap) {
        final seen = <String>{};
        final out = <PaintOp>[];
        for (final doc in snap.docs) {
          seen.add(doc.id);
          final op = _parsed.putIfAbsent(doc.id, () => PaintOp.fromMap(doc.id, _fromFirestore(doc.data())));
          if (op != null) out.add(op);
        }
        _parsed.removeWhere((id, _) => !seen.contains(id));
        return out;
      });

  @override
  Stream<List<LayerInfo>> get layers => _board
      .collection('layers')
      .snapshots()
      .map((snap) => [for (final d in snap.docs) LayerInfo.fromMap(d.id, d.data())]);

  @override
  Stream<List<BrushDoc>> get brushes => _group.collection('brushes').snapshots().map((snap) => [
        for (final d in snap.docs) ?BrushDoc.fromMap(d.id, _fromFirestore(d.data())),
      ]);

  @override
  Future<void> commit({List<PaintOp> add = const [], List<String> remove = const []}) async {
    final col = _board.collection('strokes');
    final writes = <void Function(WriteBatch)>[
      for (final op in add)
        (b) => b.set(col.doc(op.id), {
              ..._toFirestore(op.toMap()),
              'createdAt': FieldValue.serverTimestamp(),
            }),
      for (final id in remove) (b) => b.delete(col.doc(id)),
    ];
    // Firestore 一個 batch 最多 500 筆。
    for (var i = 0; i < writes.length; i += 400) {
      final batch = _db.batch();
      for (final w in writes.skip(i).take(400)) {
        w(batch);
      }
      await batch.commit();
    }
  }

  @override
  Future<void> upsertLayer(LayerInfo layer) =>
      _board.collection('layers').doc(layer.id).set(layer.toMap());

  @override
  Future<void> deleteLayer(String id) => _board.collection('layers').doc(id).delete();

  @override
  Future<void> addBrush(BrushDoc brush) => _group
      .collection('brushes')
      .doc(brush.id)
      .set({..._toFirestore(brush.toMap()), 'createdAt': FieldValue.serverTimestamp()});

  @override
  Future<String> uploadImage(String name, Uint8List png) async {
    // Storage 路徑：groups/{groupId}/{uid}/boards/{boardId}/{name}.png（只能寫自己的資料夾）。
    final ref = FirebaseStorage.instance.ref('groups/$groupId/$userId/boards/$boardId/$name.png');
    await ref.putData(png, SettableMetadata(contentType: 'image/png'));
    return ref.getDownloadURL();
  }

  @override
  Future<Uint8List> downloadImage(String url) async {
    final data = await FirebaseStorage.instance.refFromURL(url).getData(40 * 1024 * 1024);
    if (data == null) throw StateError('圖片下載失敗');
    return data;
  }

  @override
  void dispose() {}

  /// Uint8List ↔ Firestore Blob。
  static Map<String, Object?> _toFirestore(Map<String, Object?> m) => {
        for (final e in m.entries)
          e.key: switch (e.value) {
            final Uint8List b => Blob(b),
            final Map<String, Object?> inner => _toFirestore(inner),
            final v => v,
          },
      };

  static Map<String, Object?> _fromFirestore(Map<String, dynamic> m) => {
        for (final e in m.entries)
          e.key: switch (e.value) {
            final Blob b => b.bytes,
            final Map<String, dynamic> inner => _fromFirestore(inner),
            final v => v,
          },
      };
}
