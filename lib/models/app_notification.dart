import 'package:cloud_firestore/cloud_firestore.dart';

class AppNotification {
  final String id;
  final String type;
  final String title;
  final String body;
  final String actorId;
  final String actorName;
  final String actorPhotoUrl;
  final String targetType;
  final String targetId;
  final Timestamp? createdAt;
  final bool read;

  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.actorId,
    required this.actorName,
    required this.actorPhotoUrl,
    required this.targetType,
    required this.targetId,
    required this.createdAt,
    required this.read,
  });

  factory AppNotification.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    return AppNotification.fromData(doc.id, data);
  }

  factory AppNotification.fromData(String id, Map<String, dynamic> data) {
    return AppNotification(
      id: id,
      type: data['type'] as String? ?? '',
      title: data['title'] as String? ?? '',
      body: data['body'] as String? ?? '',
      actorId: data['actorId'] as String? ?? '',
      actorName: data['actorName'] as String? ?? '',
      actorPhotoUrl: data['actorPhotoUrl'] as String? ?? '',
      targetType: data['targetType'] as String? ?? '',
      targetId: data['targetId'] as String? ?? '',
      createdAt: data['createdAt'] as Timestamp?,
      read: data['read'] == true,
    );
  }
}
