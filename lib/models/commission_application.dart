import 'package:cloud_firestore/cloud_firestore.dart';

enum CommissionApplicationStatus {
  pending('pending', '待回覆'),
  accepted('accepted', '已接受'),
  rejected('rejected', '已婉拒'),
  withdrawn('withdrawn', '已撤回');

  final String value;
  final String label;

  const CommissionApplicationStatus(this.value, this.label);

  static CommissionApplicationStatus parse(String? value) =>
      CommissionApplicationStatus.values.firstWhere(
        (status) => status.value == value,
        orElse: () => pending,
      );
}

class CommissionApplication {
  final String userId;
  final String userName;
  final String userPhotoUrl;
  final String message;
  final CommissionApplicationStatus status;
  final Timestamp? createdAt;

  const CommissionApplication({
    required this.userId,
    required this.userName,
    required this.userPhotoUrl,
    required this.message,
    required this.status,
    required this.createdAt,
  });

  factory CommissionApplication.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    return CommissionApplication(
      userId: data['userId'] as String? ?? doc.id,
      userName: data['userName'] as String? ?? '',
      userPhotoUrl: data['userPhotoUrl'] as String? ?? '',
      message: data['message'] as String? ?? '',
      status: CommissionApplicationStatus.parse(data['status'] as String?),
      createdAt: data['createdAt'] as Timestamp?,
    );
  }
}
