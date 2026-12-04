import 'package:material_ui/material_ui.dart';

import '../models/commission.dart';
import '../theme/app_theme.dart';
import '../utils/time_utils.dart';
import 'user_avatar.dart';

/// List card for a commission request / offer.
class CommissionCard extends StatelessWidget {
  final Commission commission;
  final VoidCallback onTap;

  const CommissionCard({
    super.key,
    required this.commission,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = commission;
    final isRequest = c.type == CommissionType.request;
    final typeColor = isRequest
        ? context.appColors.vermilion
        : context.appColors.green;

    return Opacity(
      opacity: c.available || c.inProgress ? 1 : 0.62,
      child: Container(
        margin: const EdgeInsets.fromLTRB(14, 6, 14, 6),
        decoration: BoxDecoration(
          color: context.appColors.card,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: context.appColors.line),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _badge(c.type.label, typeColor),
                    if (c.isOpen && c.expired) ...[
                      const SizedBox(width: 6),
                      _badge('已過期', context.appColors.muted),
                    ],
                    if (!c.isOpen) ...[
                      const SizedBox(width: 6),
                      _badge(c.status.label, context.appColors.muted),
                    ],
                    if (c.isNsfw) ...[
                      const SizedBox(width: 6),
                      _badge('成人', context.appColors.danger),
                    ],
                    const Spacer(),
                    Text(
                      timeAgo(c.createdAt),
                      style: TextStyle(
                        fontSize: 12,
                        color: context.appColors.muted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  c.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (c.description.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    c.description,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: context.appColors.muted,
                    ),
                  ),
                ],
                if (c.tags.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    c.tags.map((t) => '#$t').join('  '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: typeColor,
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: Row(
                        children: [
                          UserAvatar(
                            photoUrl: c.userPhotoUrl,
                            name: c.userName,
                            radius: 10,
                            ring: true,
                            ringColor: typeColor,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              c.userName.isNotEmpty ? c.userName : '創作者',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: context.appColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: _info(context, '預算', c.budgetLabel),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: _info(
                        context,
                        isRequest ? '期限' : '可接單至',
                        c.deadline == null ? '—' : formatDate(c.deadline!),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _badge(String text, Color color) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color),
    ),
  );

  Widget _info(BuildContext context, String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 10, color: context.appColors.muted),
      ),
      const SizedBox(height: 2),
      Text(
        value,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
      ),
    ],
  );
}
