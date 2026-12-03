import 'package:cloud_firestore/cloud_firestore.dart';

class CommissionComment {
  final String id;
  final String userId;
  final String userName;
  final String userPhotoUrl;
  final String text;
  final String? parentId;
  final bool deleted;
  final Timestamp? createdAt;

  const CommissionComment({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhotoUrl,
    required this.text,
    required this.parentId,
    required this.deleted,
    required this.createdAt,
  });

  factory CommissionComment.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    return CommissionComment.fromData(doc.id, data);
  }

  factory CommissionComment.fromData(String id, Map<String, dynamic> data) =>
      CommissionComment(
        id: id,
        userId: data['userId'] as String? ?? '',
        userName: data['userName'] as String? ?? '',
        userPhotoUrl: data['userPhotoUrl'] as String? ?? '',
        text: data['text'] as String? ?? '',
        parentId: data['parentId'] as String?,
        deleted: data['deleted'] == true,
        createdAt: data['createdAt'] as Timestamp?,
      );
}
