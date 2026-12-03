import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/commission_comment.dart';
import '../models/commission_application.dart';
import '../models/commission.dart';
import 'firestore_service.dart';

class CommissionService {
  static const reportReasons = [
    '詐騙或可疑',
    '成人內容未標示',
    '垃圾訊息或廣告',
    '侵權或抄襲',
    '騷擾或不當內容',
    '其他',
  ];

  CollectionReference<Map<String, dynamic>> get _col =>
      appFirestore.collection('commissions');

  DocumentReference<Map<String, dynamic>> newRef() => _col.doc();

  DocumentReference<Map<String, dynamic>> ref(String id) => _col.doc(id);

  Future<List<Commission>> fetchAll({int limit = 100}) async {
    final snap = await _col
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    return snap.docs.map(Commission.fromDoc).toList();
  }

  Future<List<Commission>> fetchByUser(String uid) async {
    final snapshot = await _col.where('userId', isEqualTo: uid).get();
    return _newestFirst(snapshot.docs.map(Commission.fromDoc));
  }

  Stream<List<Commission>> streamByUser(String uid) => _col
      .where('userId', isEqualTo: uid)
      .snapshots()
      .map((snapshot) => _newestFirst(snapshot.docs.map(Commission.fromDoc)));

  List<Commission> _newestFirst(Iterable<Commission> commissions) {
    final sorted = commissions.toList()
      ..sort((a, b) {
        final aCreatedAt = a.createdAt;
        final bCreatedAt = b.createdAt;
        if (aCreatedAt == null) {
          return bCreatedAt == null ? a.id.compareTo(b.id) : 1;
        }
        if (bCreatedAt == null) return -1;
        final byCreatedAt = bCreatedAt.compareTo(aCreatedAt);
        return byCreatedAt != 0 ? byCreatedAt : a.id.compareTo(b.id);
      });
    return sorted.take(100).toList();
  }

  Stream<Commission?> stream(String id) => _col
      .doc(id)
      .snapshots()
      .map((s) => s.exists ? Commission.fromDoc(s) : null);

  Stream<List<CommissionApplication>> applicationsStream(String id) => _col
      .doc(id)
      .collection('applications')
      .orderBy('createdAt', descending: true)
      .snapshots()
      .map((snap) => snap.docs.map(CommissionApplication.fromDoc).toList());

  Stream<CommissionApplication?> applicationStream(
    String commissionId,
    String userId,
  ) => _col
      .doc(commissionId)
      .collection('applications')
      .doc(userId)
      .snapshots()
      .map((snap) => snap.exists ? CommissionApplication.fromDoc(snap) : null);

  Stream<List<CommissionComment>> commentsStream(String commissionId) => _col
      .doc(commissionId)
      .collection('comments')
      .orderBy('createdAt')
      .snapshots()
      .map((snap) => snap.docs.map(CommissionComment.fromDoc).toList());

  Future<void> addComment({
    required String commissionId,
    required String userId,
    required String userName,
    required String userPhotoUrl,
    required String text,
    String? parentId,
  }) => _col.doc(commissionId).collection('comments').add({
    'userId': userId,
    'userName': userName,
    'userPhotoUrl': userPhotoUrl,
    'text': text,
    'parentId': parentId,
    'deleted': false,
    'createdAt': FieldValue.serverTimestamp(),
  });

  Future<void> deleteComment(String commissionId, String commentId) => _col
      .doc(commissionId)
      .collection('comments')
      .doc(commentId)
      .update({'deleted': true});

  Future<void> create(
    DocumentReference<Map<String, dynamic>> ref,
    Commission commission,
  ) => ref.set(commission.toFirestore());

  Future<bool> update(Commission current, Commission updated) async {
    await _col.doc(current.id).update(updated.toEditableFirestore());
    var imagesCleaned = true;
    for (final url in current.imageUrls) {
      if (updated.imageUrls.contains(url)) continue;
      try {
        await FirebaseStorage.instance.refFromURL(url).delete();
      } on FirebaseException {
        imagesCleaned = false;
      }
    }
    return imagesCleaned;
  }

  Future<void> setOpen(String id, bool open) => _col.doc(id).update({
    'status': open ? 'open' : 'closed',
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> setStatus(String id, CommissionStatus status) =>
      _col.doc(id).update({
        'status': status.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> apply({
    required Commission commission,
    required String userId,
    required String userName,
    required String userPhotoUrl,
    required String message,
  }) => _col.doc(commission.id).collection('applications').doc(userId).set({
    'userId': userId,
    'userName': userName,
    'userPhotoUrl': userPhotoUrl,
    'message': message,
    'status': CommissionApplicationStatus.pending.value,
    'createdAt': FieldValue.serverTimestamp(),
    'updatedAt': FieldValue.serverTimestamp(),
  });

  Future<void> respondToApplication({
    required String commissionId,
    required String applicantId,
    required bool accept,
  }) async {
    final commissionRef = _col.doc(commissionId);
    final applicationRef = commissionRef
        .collection('applications')
        .doc(applicantId);
    final batch = appFirestore.batch();
    batch.update(applicationRef, {
      'status': accept
          ? CommissionApplicationStatus.accepted.value
          : CommissionApplicationStatus.rejected.value,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    if (accept) {
      batch.update(commissionRef, {
        'status': CommissionStatus.inProgress.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    await batch.commit();
  }

  Future<void> withdrawApplication(String commissionId, String userId) =>
      _col.doc(commissionId).collection('applications').doc(userId).update({
        'status': CommissionApplicationStatus.withdrawn.value,
        'updatedAt': FieldValue.serverTimestamp(),
      });

  Future<void> delete(Commission commission) async {
    final applications = _col.doc(commission.id).collection('applications');
    while (true) {
      final page = await applications.limit(400).get();
      if (page.docs.isEmpty) break;
      final batch = appFirestore.batch();
      for (final application in page.docs) {
        batch.delete(application.reference);
      }
      await batch.commit();
    }
    final comments = _col.doc(commission.id).collection('comments');
    while (true) {
      final page = await comments.limit(400).get();
      if (page.docs.isEmpty) break;
      final batch = appFirestore.batch();
      for (final comment in page.docs) {
        batch.delete(comment.reference);
      }
      await batch.commit();
    }
    await _col.doc(commission.id).delete();
    for (final url in commission.imageUrls) {
      try {
        await FirebaseStorage.instance.refFromURL(url).delete();
      } catch (_) {}
    }
  }

  /// Files a report and bumps the public report counter in one atomic write.
  /// After [Commission.hideAfterReports] reports the commission is hidden from lists.
  Future<void> report(Commission commission, String uid, String reason) {
    final batch = appFirestore.batch();
    batch.set(
      appFirestore
          .collection('reports')
          .doc('commission_${commission.id}_$uid'),
      {
        'targetType': 'commission',
        'targetId': commission.id,
        'reporterId': uid,
        'reason': reason,
        'createdAt': FieldValue.serverTimestamp(),
      },
    );
    batch.update(_col.doc(commission.id), {
      'reportCount': FieldValue.increment(1),
    });
    return batch.commit();
  }
}
