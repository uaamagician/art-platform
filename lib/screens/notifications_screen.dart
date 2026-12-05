import 'package:material_ui/material_ui.dart';

import '../models/app_notification.dart';
import '../models/post.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import '../widgets/user_avatar.dart';
import 'commission_detail_screen.dart';
import 'group_room_screen.dart';
import 'login_screen.dart';
import 'post_detail_screen.dart';
import 'user_profile_screen.dart';
import '../widgets/mascot.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService().currentUser;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('通知')),
        body: Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (context) => const LoginScreen()),
            ),
            child: const Text('登入後查看通知'),
          ),
        ),
      );
    }

    final service = NotificationService();
    return Scaffold(
      appBar: AppBar(
        title: const Text('通知'),
        actions: [
          IconButton(
            tooltip: '全部標示為已讀',
            onPressed: () async {
              try {
                await service.markAllRead(user.uid);
              } catch (_) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('更新通知狀態失敗，請稍後再試')),
                  );
                }
              }
            },
            icon: const Icon(Icons.done_all),
          ),
        ],
      ),
      body: StreamBuilder<List<AppNotification>>(
        stream: service.notificationsStream(user.uid),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: MascotNotice.sad('通知讀取失敗，請確認網路連線'));
          }
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const MascotLoading();
          }
          final notifications = snapshot.data ?? const [];
          if (notifications.isEmpty) {
            return Center(
              child: Text(
                '目前沒有通知',
                style: TextStyle(color: context.appColors.muted),
              ),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: notifications.length,
            separatorBuilder: (context, index) =>
                Divider(height: 1, color: context.appColors.line),
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return ListTile(
                onTap: () =>
                    _openNotification(context, service, user.uid, notification),
                leading: _leading(context, notification),
                title: Text(
                  notification.title,
                  style: TextStyle(
                    fontWeight: notification.read
                        ? FontWeight.w500
                        : FontWeight.w800,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(notification.body),
                    const SizedBox(height: 4),
                    Text(
                      timeAgo(notification.createdAt),
                      style: TextStyle(
                        fontSize: 11,
                        color: context.appColors.muted,
                      ),
                    ),
                  ],
                ),
                trailing: notification.read
                    ? null
                    : Icon(
                        Icons.circle,
                        size: 9,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                isThreeLine: true,
              );
            },
          );
        },
      ),
    );
  }

  Widget _leading(BuildContext context, AppNotification notification) {
    if (notification.actorPhotoUrl.isNotEmpty ||
        notification.actorName.isNotEmpty) {
      return UserAvatar(
        photoUrl: notification.actorPhotoUrl,
        name: notification.actorName,
        radius: 20,
      );
    }

    final icon = switch (notification.type) {
      'group_message' => Icons.forum_outlined,
      'post_reported' => Icons.flag_outlined,
      _ => Icons.notifications_outlined,
    };
    return CircleAvatar(
      backgroundColor: context.appColors.tint,
      child: Icon(icon, color: context.appColors.sub),
    );
  }

  Future<void> _openNotification(
    BuildContext context,
    NotificationService service,
    String uid,
    AppNotification notification,
  ) async {
    if (!notification.read) {
      try {
        await service.markRead(uid, notification.id);
      } catch (_) {
        if (context.mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('標示已讀失敗，請稍後再試')));
        }
        return;
      }
    }
    if (!context.mounted) return;

    switch (notification.targetType) {
      case 'post':
        try {
          final snapshot = await appFirestore
              .collection('posts')
              .doc(notification.targetId)
              .get();
          if (!context.mounted) return;
          if (!snapshot.exists) {
            _showMissingTarget(context);
            return;
          }
          await Navigator.of(context).push(
            MaterialPageRoute(
              builder: (context) =>
                  PostDetailScreen(post: Post.fromFirestore(snapshot)),
            ),
          );
        } catch (_) {
          if (context.mounted) _showOpenError(context);
        }
      case 'commission':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) =>
                CommissionDetailScreen(commissionId: notification.targetId),
          ),
        );
      case 'group':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) =>
                GroupRoomScreen(groupId: notification.targetId),
          ),
        );
      case 'profile':
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => UserProfileScreen(
              uid: notification.targetId,
              fallbackName: notification.actorName,
              fallbackPhoto: notification.actorPhotoUrl,
            ),
          ),
        );
      default:
        _showMissingTarget(context);
    }
  }

  void _showMissingTarget(BuildContext context) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('這則通知的內容已不存在')));
  }

  void _showOpenError(BuildContext context) {
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('開啟通知內容失敗，請稍後再試')));
  }
}
