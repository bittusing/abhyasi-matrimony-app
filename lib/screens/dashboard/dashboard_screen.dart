import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/notification_count_provider.dart';
import '../../services/version_service.dart';
import '../../theme/colors.dart';
import '../../utils/profile_utils.dart';
import '../../widgets/common/update_dialog.dart';
import '../../widgets/dashboard/dashboard_banner_slider.dart';
import '../../widgets/profile/match_card.dart';
import '../profile_lists/profile_list_type.dart';

/// Home: rows of profiles, the newest activity first.
class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  static const _routes = {
    ProfileListType.interestReceived: '/interests-received',
    ProfileListType.dailyRecommendations: '/daily-picks',
    ProfileListType.justJoined: '/just-joined',
    ProfileListType.profileVisitors: '/profile-visitors',
    ProfileListType.allProfiles: '/profiles',
  };

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _load();
      _checkForUpdate();
    });
  }

  Future<void> _load({bool force = false}) async {
    context.read<NotificationCountProvider>().fetchCounts();
    await context.read<DashboardProvider>().load(force: force);
  }

  Future<void> _checkForUpdate() async {
    final update = await VersionService.instance.checkForUpdate();
    if (update == null || !mounted) return;
    final force = update['forceUpgrade'] == true;
    showDialog(
      context: context,
      barrierDismissible: !force,
      builder: (context) => UpdateDialog(
        forceUpgrade: force,
        recommendUpgrade: update['recommendUpgrade'] == true,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final home = context.watch<DashboardProvider>();
    final user = context.watch<AuthProvider>().user;

    return RefreshIndicator(
      onRefresh: () => _load(force: true),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          _Greeting(name: user?.name, profileId: formatProfileId(user?.heartsId)),
          const _ActivityChips(),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: DashboardBannerSlider(
              slides: [
                {
                  'image': 'assets/images/banner11.jpg',
                  'title': 'Heartfulness Celebrations',
                },
                {
                  'image': 'assets/images/banner1.jpg',
                  'title': 'Heartfulness Weddings',
                },
                {
                  'image': 'assets/images/banner2.jpg',
                  'title': 'Celebrating Togetherness',
                },
                {
                  'image': 'assets/images/banner3.jpg',
                  'title': 'Sacred Moments',
                },
              ],
            ),
          ),
          if (home.isFirstLoad)
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (home.isEmpty)
            Padding(
              padding: const EdgeInsets.all(40),
              child: Column(children: [
                Text(home.error ?? 'No matches right now. New members join every day.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 12),
                OutlinedButton(
                    onPressed: () => _load(force: true),
                    child: const Text('Refresh')),
              ]),
            )
          else
            for (final type in DashboardProvider.sections)
              if (home.profilesOf(type).isNotEmpty)
                _ProfileRow(
                  type: type,
                  profiles: home.profilesOf(type),
                  onViewAll: () => context.push(_routes[type]!),
                ),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  final String? name;
  final String profileId;

  const _Greeting({this.name, required this.profileId});

  @override
  Widget build(BuildContext context) {
    final firstName = (name ?? '').trim().split(' ').first;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(firstName.isEmpty ? 'Welcome' : 'Namaste, $firstName',
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w700)),
              if (profileId.isNotEmpty)
                Text(profileId,
                    style: const TextStyle(
                        fontSize: 12.5, color: AppColors.lightTextSecondary)),
            ],
          ),
        ),
        OutlinedButton(
          onPressed: () => context.push('/my-profile'),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.primary),
            visualDensity: VisualDensity.compact,
          ),
          child: const Text('Edit profile'),
        ),
      ]),
    );
  }
}

/// Shortcuts to what is waiting for an answer
class _ActivityChips extends StatelessWidget {
  const _ActivityChips();

  @override
  Widget build(BuildContext context) {
    final counts = context.watch<NotificationCountProvider>();
    Widget chip(ProfileListType type, String label, String route) {
      final isNew = counts.unseenOf(type) > 0;
      return Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ActionChip(
          onPressed: () => context.push(route),
          backgroundColor:
              isNew ? AppColors.primary.withOpacity(0.08) : Colors.white,
          side: BorderSide(
              color: isNew ? AppColors.primary : AppColors.lightBorder),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          label: Text('$label  ${counts.totalOf(type)}',
              style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: isNew ? AppColors.primary : AppColors.lightText)),
        ),
      );
    }

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
      child: Row(children: [
        chip(ProfileListType.interestReceived, 'Interests',
            '/interests-received'),
        chip(ProfileListType.acceptedMe, 'Accepted', '/acceptance'),
        chip(ProfileListType.shortlisted, 'Shortlisted', '/shortlisted'),
        chip(ProfileListType.interestSent, 'Sent', '/interests-sent'),
      ]),
    );
  }
}

class _ProfileRow extends StatelessWidget {
  final ProfileListType type;
  final List<Map<String, dynamic>> profiles;
  final VoidCallback onViewAll;

  const _ProfileRow(
      {required this.type, required this.profiles, required this.onViewAll});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 4, 6),
          child: Row(children: [
            Expanded(
                child: Text(type.title,
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w700))),
            TextButton(onPressed: onViewAll, child: const Text('View all')),
          ]),
        ),
        SizedBox(
          height: 236,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: profiles.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (context, index) => _SmallCard(profiles[index]),
          ),
        ),
      ],
    );
  }
}

class _SmallCard extends StatelessWidget {
  final Map<String, dynamic> profile;

  const _SmallCard(this.profile);

  @override
  Widget build(BuildContext context) {
    final details = [profile['caste'], profile['occupation']]
        .where((text) => text != null && '$text'.isNotEmpty)
        .join(', ');
    return SizedBox(
      width: 152,
      child: Card(
        margin: EdgeInsets.zero,
        elevation: 1,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        child: InkWell(
          onTap: () => context.push('/profile/${profile['id']}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                  child: MemberPhoto(
                      url: (profile['imageUrl'] as String?)
                          ?.replaceFirst('w=960', 'w=480'),
                      gender: profile['gender'])),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${profile['name']}, ${profile['age']}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 14),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      details.isEmpty ? '${profile['location']}' : details,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.lightTextSecondary),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
