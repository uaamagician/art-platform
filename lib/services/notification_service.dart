import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/app_notification.dart';
import 'firestore_service.dart';

class NotificationService {
  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      appFirestore.collection('users').doc(uid).collection('notifications');

  Stream<int> unreadCountStream(String uid) =>
      _collection(uid)
          .where('read', isEqualTo: false)
          .snapshots()
          .map((snapshot) => snapshot.docs.length);

  Stream<List<AppNotification>> notificationsStream(String uid) =>
      _collection(uid)
          .orderBy('createdAt', descending: true)
          .limit(100)
          .snapshots()
          .map(
            (snapshot) => snapshot.docs.map(AppNotification.fromDoc).toList(),
          );

  Future<void> markRead(String uid, String notificationId) =>
      _collection(uid).doc(notificationId).update({'read': true});

  Future<void> markAllRead(String uid) async {
    final notifications = _collection(uid);
    while (true) {
      final page = await notifications
          .where('read', isEqualTo: false)
          .limit(400)
          .get();
      if (page.docs.isEmpty) return;

      final batch = appFirestore.batch();
      for (final notification in page.docs) {
        batch.update(notification.reference, {'read': true});
      }
      await batch.commit();
    }
  }
}
