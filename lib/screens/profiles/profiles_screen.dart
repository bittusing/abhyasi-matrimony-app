import 'package:flutter/material.dart';
import '../../widgets/profile/profile_list_view.dart';
import '../profile_lists/profile_list_screen.dart';
import '../profile_lists/profile_list_type.dart';

/// The "Matches" tab
class ProfilesScreen extends StatelessWidget {
  static const lists = [
    ProfileListType.allProfiles,
    ProfileListType.dailyRecommendations,
    ProfileListType.justJoined,
    ProfileListType.profileVisitors,
  ];

  final ProfileListType initial;

  const ProfilesScreen({super.key, this.initial = ProfileListType.allProfiles});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: lists.length,
      initialIndex: lists.indexOf(initial),
      child: Column(
        children: [
          const Material(
              color: Colors.white, child: ProfileTabs(lists: lists)),
          Expanded(
            child: TabBarView(children: [
              for (final list in lists) ProfileListView(type: list)
            ]),
          ),
        ],
      ),
    );
  }
}
