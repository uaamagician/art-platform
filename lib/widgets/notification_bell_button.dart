import 'package:material_ui/material_ui.dart';

import '../screens/notifications_screen.dart';
import '../services/auth_service.dart';
import '../services/notification_service.dart';
import 'auth_guard.dart';

class NotificationBellButton extends StatelessWidget {
  const NotificationBellButton({super.key});

  Future<void> _open(BuildContext context) async {
    if (!await ensureSignedIn(context) || !context.mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (context) => const NotificationsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: AuthService().authStateChanges,
      initialData: AuthService().currentUser,
      builder: (context, authSnapshot) {
        final uid = authSnapshot.data?.uid;
        if (uid == null) {
          return IconButton(
            tooltip: '通知',
            onPressed: () => _open(context),
            icon: const Icon(Icons.notifications_none_outlined),
          );
        }

        return StreamBuilder<int>(
          stream: NotificationService().unreadCountStream(uid),
          builder: (context, snapshot) {
            final count = snapshot.data ?? 0;
            return IconButton(
              tooltip: '通知',
              onPressed: () => _open(context),
              icon: Stack(
                clipBehavior: Clip.none,
                children: [
                  const Icon(Icons.notifications_none_outlined),
                  if (count > 0)
                    Positioned(
                      top: -5,
                      right: -7,
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: 17,
                          minHeight: 17,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.error,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Center(
                          child: Text(
                            count > 99 ? '99+' : '$count',
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onError,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
