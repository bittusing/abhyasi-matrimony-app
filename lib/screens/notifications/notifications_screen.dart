import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/notification_count_provider.dart';
import '../../theme/colors.dart';
import '../profile_lists/profile_list_type.dart';

/// The "Activity" tab: every list of interests, saved and hidden profiles.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _groups = [
    (
      'Interests',
      [
        (ProfileListType.interestReceived, '/interests-received', Icons.favorite),
        (ProfileListType.interestSent, '/interests-sent', Icons.send_outlined),
        (ProfileListType.acceptedMe, '/acceptance', Icons.handshake_outlined),
        (
          ProfileListType.acceptedByMe,
          '/acceptance?tab=1',
          Icons.check_circle_outline
        ),
        (ProfileListType.iDeclined, '/i-declined', Icons.thumb_down_outlined),
        (ProfileListType.theyDeclined, '/they-declined', Icons.heart_broken_outlined),
      ]
    ),
    (
      'Saved',
      [
        (ProfileListType.shortlisted, '/shortlisted', Icons.star_outline),
        (ProfileListType.unlocked, '/unlocked-profiles', Icons.lock_open),
        (ProfileListType.profileVisitors, '/profile-visitors', Icons.visibility_outlined),
      ]
    ),
    (
      'Hidden',
      [
        (ProfileListType.ignored, '/ignored', Icons.visibility_off_outlined),
        (ProfileListType.blocked, '/blocked', Icons.block),
      ]
    ),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<NotificationCountProvider>().fetchCounts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final counts = context.watch<NotificationCountProvider>();
    return RefreshIndicator(
      onRefresh: counts.fetchCounts,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          for (final (title, items) in _groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
              child: Text(title,
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.lightTextSecondary)),
            ),
            Card(
              margin: EdgeInsets.zero,
              elevation: 0,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: const BorderSide(color: AppColors.lightBorder),
              ),
              child: Column(children: [
                for (final (type, route, icon) in items)
                  ListTile(
                    leading: Icon(icon, color: AppColors.primary),
                    title: Text(type.title,
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (counts.unseenOf(type) > 0)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                              color: AppColors.primary,
                              borderRadius: BorderRadius.circular(12)),
                          child: Text('${counts.unseenOf(type)} new',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700)),
                        ),
                      if (type != ProfileListType.profileVisitors)
                        Text('${counts.totalOf(type)}',
                            style: const TextStyle(
                                fontSize: 14,
                                color: AppColors.lightTextSecondary)),
                      const Icon(Icons.chevron_right,
                          color: AppColors.lightTextSecondary),
                    ]),
                    onTap: () => context.push(route),
                  ),
              ]),
            ),
          ],
        ],
      ),
    );
  }
}
