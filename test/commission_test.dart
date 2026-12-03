import 'package:art_platform/models/commission.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Commission _commission({
  int? budgetMin,
  int? budgetMax,
  bool budgetNegotiable = false,
  String budgetText = '',
  Timestamp? deadline,
  CommissionStatus status = CommissionStatus.open,
}) => Commission(
  id: 'commission-1',
  userId: 'owner-1',
  userName: 'Creator',
  userPhotoUrl: '',
  type: CommissionType.request,
  title: 'Test commission',
  description: '',
  category: '',
  tags: const [],
  budgetText: budgetText,
  budgetMin: budgetMin,
  budgetMax: budgetMax,
  budgetNegotiable: budgetNegotiable,
  deadline: deadline,
  contact: '',
  imageUrls: const [],
  isNsfw: false,
  status: status,
  reportCount: 0,
  createdAt: null,
);

void main() {
  test('formats structured budgets and retains legacy budget text', () {
    expect(
      _commission(
        budgetMin: 1500,
        budgetMax: 3000,
        budgetNegotiable: true,
        budgetText: '依複雜度調整',
      ).budgetLabel,
      'NT\$1,500–NT\$3,000 · 可議 · 依複雜度調整',
    );
    expect(_commission(budgetText: 'NT\$1,500 起').budgetLabel, 'NT\$1,500 起');
  });

  test('formats a fixed integer budget without a range', () {
    expect(
      _commission(budgetMin: 1500, budgetMax: 1500).budgetLabel,
      'NT\$1,500',
    );
  });

  test('expired open commissions are not available for applications', () {
    final expired = _commission(
      deadline: Timestamp.fromDate(
        DateTime.now().subtract(const Duration(days: 1)),
      ),
    );

    expect(expired.expired, isTrue);
    expect(expired.available, isFalse);
  });
}
