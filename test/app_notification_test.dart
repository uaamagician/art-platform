import 'package:art_platform/models/app_notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('parses notification details and unread state', () {
    final notification = AppNotification.fromData('notification-1', {
      'type': 'group_message',
      'title': 'Sketch club 有新訊息',
      'body': 'Artist：晚安',
      'actorId': 'artist-1',
      'actorName': 'Artist',
      'actorPhotoUrl': 'https://example.com/avatar.png',
      'targetType': 'group',
      'targetId': 'group-1',
      'read': false,
    });

    expect(notification.id, 'notification-1');
    expect(notification.type, 'group_message');
    expect(notification.actorName, 'Artist');
    expect(notification.targetType, 'group');
    expect(notification.targetId, 'group-1');
    expect(notification.read, isFalse);
  });
}
