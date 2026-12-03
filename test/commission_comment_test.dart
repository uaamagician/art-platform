import 'package:art_platform/models/commission_comment.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses a root commission comment', () {
    final comment = CommissionComment.fromData('root-1', {
      'userId': 'user-1',
      'userName': 'Artist',
      'text': 'Is this still available?',
      'parentId': null,
      'deleted': false,
    });

    expect(comment.id, 'root-1');
    expect(comment.parentId, isNull);
    expect(comment.deleted, isFalse);
    expect(comment.text, 'Is this still available?');
  });

  test('parses reply and deleted state', () {
    final comment = CommissionComment.fromData('reply-1', {
      'userId': 'user-2',
      'text': 'Yes, it is.',
      'parentId': 'root-1',
      'deleted': true,
    });

    expect(comment.parentId, 'root-1');
    expect(comment.deleted, isTrue);
  });
}
