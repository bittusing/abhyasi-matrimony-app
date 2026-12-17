import 'package:flutter/material.dart';
import '../../models/profile_models.dart';
import '../../widgets/common/bottom_navigation_widget.dart';
import '../../widgets/profile/profile_list_view.dart';
import 'profile_list_type.dart';

/// One or more lists of members. Several lists become tabs.
class ProfileListScreen extends StatelessWidget {
  final String? title;
  final List<ProfileListType> lists;
  final int initialTab;

  const ProfileListScreen(
      {super.key, required this.lists, this.title, this.initialTab = 0});

  @override
  Widget build(BuildContext context) {
    if (lists.length == 1) {
      return Scaffold(
        appBar: AppBar(title: Text(title ?? lists.first.title)),
        bottomNavigationBar: const BottomNavigationWidget(),
        body: ProfileListView(type: lists.first),
      );
    }
    return DefaultTabController(
      length: lists.length,
      initialIndex: initialTab,
      child: Scaffold(
        appBar: AppBar(
          title: Text(title ?? ''),
          bottom: ProfileTabs(lists: lists),
        ),
        bottomNavigationBar: const BottomNavigationWidget(),
        body: TabBarView(
            children: [for (final list in lists) ProfileListView(type: list)]),
      ),
    );
  }
}

class ProfileTabs extends StatelessWidget implements PreferredSizeWidget {
  final List<ProfileListType> lists;

  const ProfileTabs({super.key, required this.lists});

  @override
  Size get preferredSize => const Size.fromHeight(46);

  @override
  Widget build(BuildContext context) => TabBar(
        isScrollable: lists.length > 2,
        tabAlignment: lists.length > 2 ? TabAlignment.start : null,
        labelStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
        tabs: [for (final list in lists) Tab(text: list.title)],
      );
}

/// The result of the search page
class SearchResultsScreen extends StatelessWidget {
  final ProfileSearchPayload filters;

  const SearchResultsScreen({super.key, required this.filters});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Search Results')),
        bottomNavigationBar: const BottomNavigationWidget(),
        body: ProfileListView(filters: filters),
      );
}
