import 'package:cloud_firestore/cloud_firestore.dart';

enum CommissionType {
  request('request', '委託需求'),
  offer('offer', '接單展示');

  final String value;
  final String label;

  const CommissionType(this.value, this.label);

  static CommissionType parse(String? value) =>
      value == 'offer' ? CommissionType.offer : CommissionType.request;
}

enum CommissionStatus {
  open('open', '招募中'),
  closed('closed', '已結案'),
  inProgress('in_progress', '洽談中'),
  completed('completed', '已完成');

  final String value;
  final String label;

  const CommissionStatus(this.value, this.label);

  static CommissionStatus parse(String? value) => CommissionStatus.values
      .firstWhere((status) => status.value == value, orElse: () => open);
}

class Commission {
  static const hideAfterReports = 3;

  final String id;
  final String userId;
  final String userName;
  final String userPhotoUrl;
  final CommissionType type;
  final String title;
  final String description;
  final String category;
  final List<String> tags;
  final String budgetText;
  final int? budgetMin;
  final int? budgetMax;
  final bool budgetNegotiable;
  final Timestamp? deadline;
  final String contact;
  final List<String> imageUrls;
  final bool isNsfw;
  final CommissionStatus status;
  final int reportCount;
  final Timestamp? createdAt;

  const Commission({
    required this.id,
    required this.userId,
    required this.userName,
    required this.userPhotoUrl,
    required this.type,
    required this.title,
    required this.description,
    required this.category,
    required this.tags,
    required this.budgetText,
    required this.budgetMin,
    required this.budgetMax,
    required this.budgetNegotiable,
    required this.deadline,
    required this.contact,
    required this.imageUrls,
    required this.isNsfw,
    required this.status,
    required this.reportCount,
    required this.createdAt,
  });

  bool get hiddenByReports => reportCount >= hideAfterReports;

  bool get isOpen => status == CommissionStatus.open;
  bool get inProgress => status == CommissionStatus.inProgress;
  bool get completed => status == CommissionStatus.completed;

  bool get expired =>
      deadline != null && deadline!.toDate().isBefore(DateTime.now());

  bool get available => isOpen && !expired;

  String get budgetLabel {
    if (budgetMin == null && budgetMax == null) {
      return budgetText.isNotEmpty ? budgetText : '未註明';
    }

    final String amount;
    if (budgetMin != null && budgetMax != null) {
      amount = budgetMin == budgetMax
          ? _currency(budgetMin!)
          : '${_currency(budgetMin!)}–${_currency(budgetMax!)}';
    } else if (budgetMin != null) {
      amount = '${_currency(budgetMin!)} 起';
    } else {
      amount = '最高 ${_currency(budgetMax!)}';
    }
    return [
      amount,
      if (budgetNegotiable) '可議',
      if (budgetText.isNotEmpty) budgetText,
    ].join(' · ');
  }

  static String _currency(int amount) {
    final digits = amount.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (_) => ',',
    );
    return 'NT\$$digits';
  }

  factory Commission.fromDoc(DocumentSnapshot doc) {
    final data = (doc.data() as Map<String, dynamic>?) ?? {};
    final status = data['status'] as String?;
    return Commission(
      id: doc.id,
      userId: data['userId'] as String? ?? '',
      userName: data['userName'] as String? ?? '',
      userPhotoUrl: data['userPhotoUrl'] as String? ?? '',
      type: CommissionType.parse(data['type'] as String?),
      title: data['title'] as String? ?? '',
      description: data['description'] as String? ?? '',
      category: data['category'] as String? ?? '',
      tags: List<String>.from(data['tags'] ?? const []),
      budgetText: data['budgetText'] as String? ?? '',
      budgetMin: (data['budgetMin'] as num?)?.toInt(),
      budgetMax: (data['budgetMax'] as num?)?.toInt(),
      budgetNegotiable: data['budgetNegotiable'] == true,
      deadline: data['deadline'] as Timestamp?,
      contact: data['contact'] as String? ?? '',
      imageUrls: List<String>.from(data['imageUrls'] ?? const []),
      isNsfw: data['isNsfw'] == true,
      status: CommissionStatus.parse(status),
      reportCount: (data['reportCount'] as num?)?.toInt() ?? 0,
      createdAt: data['createdAt'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() => {
    'userId': userId,
    'userName': userName,
    'userPhotoUrl': userPhotoUrl,
    'type': type.value,
    'title': title,
    'description': description,
    'category': category,
    'tags': tags,
    'budgetText': budgetText,
    if (budgetMin != null) 'budgetMin': budgetMin,
    if (budgetMax != null) 'budgetMax': budgetMax,
    'budgetNegotiable': budgetNegotiable,
    if (deadline != null) 'deadline': deadline,
    'contact': contact,
    'imageUrls': imageUrls,
    'isNsfw': isNsfw,
    'status': status.value,
    'reportCount': 0,
    'createdAt': FieldValue.serverTimestamp(),
  };

  Map<String, dynamic> toEditableFirestore() => {
    'title': title,
    'description': description,
    'category': category,
    'tags': tags,
    'budgetText': budgetText,
    'budgetMin': budgetMin,
    'budgetMax': budgetMax,
    'budgetNegotiable': budgetNegotiable,
    'deadline': deadline,
    'contact': contact,
    'imageUrls': imageUrls,
    'isNsfw': isNsfw,
    'updatedAt': FieldValue.serverTimestamp(),
  };
}
