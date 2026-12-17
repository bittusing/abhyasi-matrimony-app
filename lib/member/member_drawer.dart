import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../providers/member_provider.dart';
import '../theme/js.dart';
import 'member_shell.dart';
import 'widgets/member_header.dart';

/// The menu behind the own photo, as on Jeevansathi.
class MemberDrawer extends StatelessWidget {
  const MemberDrawer({super.key});

  @override
  Widget build(BuildContext context) {
    final m = context.watch<MemberProvider>();
    final plan = m.plan;
    void go(String path) {
      Navigator.of(context).pop();
      context.push(path);
    }

    return Drawer(
      width: MediaQuery.of(context).size.width * 0.84,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(),
      child: SafeArea(
        child: ListView(padding: EdgeInsets.zero, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
            child: Row(children: [
              Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
                MemberAvatar(url: m.photoUrl(width: 480), size: 62, name: m.name),
                if (m.isPaid)
                  Positioned(
                    bottom: -8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                      decoration: BoxDecoration(
                          color: Js.red, borderRadius: BorderRadius.circular(12)),
                      child: const Text('Pro',
                          style: TextStyle(
                              color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
                    ),
                  ),
              ]),
              const SizedBox(width: 16),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Js.ink), maxLines: 1, overflow: TextOverflow.ellipsis),
                  const SizedBox(height: 4),
                  Text('ID - ${m.profileCode}', style: const TextStyle(fontSize: 14.5, color: Js.text)),
                ]),
              ),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
            child: Material(
              color: Colors.white,
              elevation: 2,
              shadowColor: Colors.black26,
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  Navigator.of(context).pop();
                  MemberShell.tab.value = 3;
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
                  child: Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(plan == null ? 'Free Member' : '${plan.planName} Member',
                            style: Js.h3),
                        const SizedBox(height: 3),
                        Text(
                            plan == null
                                ? 'Upgrade to contact members'
                                : plan.expiry == null
                                    ? '${plan.daysLeft} days left'
                                    : 'Expiring on ${DateFormat('d MMMM').format(plan.expiry!.toLocal())}',
                            style: Js.body.copyWith(fontSize: 14)),
                      ]),
                    ),
                    const Icon(Icons.chevron_right, color: Js.muted),
                  ]),
                ),
              ),
            ),
          ),
          const Divider(height: 1, indent: 16, endIndent: 16, color: Js.line),
          const SizedBox(height: 6),
          _item(Icons.edit_note_outlined, 'Edit Profile', () => go('/my-profile')),
          _item(Icons.person_search_outlined, 'Partner Preferences', () => go('/settings-partner-preference')),
          _item(Icons.search, 'Search by Profile ID', () => go('/search-by-id')),
          _item(Icons.auto_awesome_outlined, 'Spotlight', () => go('/spotlight')),
          _item(Icons.brightness_4_outlined, 'Kundli Matches', () => go('/kundli-matches')),
          _item(Icons.stars_outlined, 'Astrology Services', () => go('/astrology')),
          _item(Icons.settings_outlined, 'Account & Settings', () => go('/account-settings')),
          _item(Icons.verified_user_outlined, 'Safety Center', () => go('/safety')),
          _item(Icons.headset_mic_outlined, 'Help & Support', () => go('/help')),
          _item(Icons.favorite_border, 'Success Stories', () => go('/success-stories')),
          const SizedBox(height: 8),
          const Divider(height: 1, indent: 20, endIndent: 20, color: Js.line),
          InkWell(
            onTap: () => go('/feedback'),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(20, 18, 20, 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Enjoying the app so far?', style: TextStyle(fontSize: 16.5, color: Js.ink)),
                SizedBox(height: 4),
                Text('Tell us what you like and what we can do better', style: TextStyle(fontSize: 14, color: Js.muted)),
              ]),
            ),
          ),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  Widget _item(IconData icon, String label, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 55,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Icon(icon, color: const Color(0xFF4A505C), size: 20),
              const SizedBox(width: 10),
              Expanded(child: Text(label, style: const TextStyle(fontSize: 16.5, color: Js.ink))),
              const Icon(Icons.chevron_right, color: Color(0xFF4A505C), size: 24),
            ]),
          ),
        ),
      );
}
