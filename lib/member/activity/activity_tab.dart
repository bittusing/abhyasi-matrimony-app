import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/card_actions.dart';
import '../widgets/member_header.dart';
import '../widgets/photo_card.dart';
import 'inbox.dart';
import '../profile/profile_pager.dart';

/// Activity: visits and shortlist counts, the interest cards, and the other lists.
class ActivityTab extends StatefulWidget {
  const ActivityTab({super.key});

  @override
  State<ActivityTab> createState() => _ActivityTabState();
}

class _ActivityTabState extends State<ActivityTab> {
  final _inboxes = [Inboxes.received, Inboxes.accepted, Inboxes.sent];
  int _chip = 0;
  late InboxLoader _loader = InboxLoader(_inboxes[0])..addListener(_update);
  int? _visitors;
  bool _visitorsLocked = false;

  @override
  void initState() {
    super.initState();
    _loader.reload();
    _loadVisitors();
  }

  @override
  void dispose() {
    _loader.dispose();
    super.dispose();
  }

  void _update() {
    if (mounted) setState(() {});
  }

  Future<void> _loadVisitors() async {
    try {
      final p = await MemberApi.instance.list('dashboard/getProfileVisitors', limit: 1);
      if (mounted) setState(() => _visitors = p.total);
    } on ApiException catch (e) {
      final d = e.details;
      if (mounted) {
        setState(() {
          _visitorsLocked = e.statusCode == 403;
          _visitors = d is Map ? (d['count'] as num?)?.toInt() : null;
        });
      }
    }
  }

  void _select(int i) {
    if (i == _chip) return;
    _loader.dispose();
    setState(() {
      _chip = i;
      _loader = InboxLoader(_inboxes[i])..addListener(_update);
    });
    _loader.reload();
  }

  Future<void> _refresh() async {
    await Future.wait([
      _loader.reload(),
      _loadVisitors(),
      context.read<MemberProvider>().refreshCounts(),
    ]);
  }

  void _open(String title, List<String> lists, {int initial = 0}) {
    context.push('/inbox?title=${Uri.encodeComponent(title)}&lists=${lists.join(',')}&tab=$initial');
  }

  @override
  Widget build(BuildContext context) {
    final counts = context.watch<MemberProvider>().counts;
    final declined = counts.total('iDeclined') + counts.total('theyDeclined');
    return SafeArea(
      bottom: false,
      child: Column(children: [
        const MemberHeader('Activity'),
        Expanded(
          child: RefreshIndicator(
            color: Js.red,
            onRefresh: _refresh,
            child: ListView(padding: const EdgeInsets.only(bottom: 24), children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: Row(children: [
                  Expanded(
                    child: _StatCard(
                      value: _visitors,
                      locked: _visitorsLocked,
                      label: 'Profile\nVisits',
                      color: Js.purple,
                      soft: Js.purpleSoft,
                      onTap: () => _open('Profile Visits', ['visitors']),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: _StatCard(
                      value: counts.total('shortlisted'),
                      label: 'Shortlisted\nProfiles',
                      color: Js.orange,
                      soft: Js.orangeSoft,
                      onTap: () => _open('Shortlisted Profiles', ['shortlisted']),
                    ),
                  ),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
                child: Row(children: [
                  const Expanded(
                      child: Text('Interests',
                          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Js.ink))),
                  TextButton(
                    onPressed: () => _open('Interests', ['received', 'accepted', 'sent'], initial: _chip),
                    child: const Text('View All', style: Js.link),
                  ),
                ]),
              ),
              SizedBox(
                height: 48,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                  children: [
                    for (var i = 0; i < _inboxes.length; i++) ...[
                      JsChip('${_inboxes[i].label} (${_countOf(counts, _inboxes[i])})',
                          selected: _chip == i, onTap: () => _select(i)),
                      const SizedBox(width: 10),
                    ]
                  ],
                ),
              ),
              const SizedBox(height: 10),
              _carousel(),
              const SizedBox(height: 10),
              if (counts.total('filteredInterests') > 0)
                _row(
                  title: 'Filtered Interests (${counts.total('filteredInterests')})',
                  text: "Interests from members who don't fit your criteria",
                  onTap: () => _open('Filtered Interests', ['filtered']),
                ),
              _row(
                title: 'Declined/Cancelled Interests ($declined)',
                text: 'These include declined by you/by others',
                onTap: () => _open('Declined', ['iDeclined', 'theyDeclined']),
              ),
              _row(
                title: 'Contacts (${counts.total('unlockedProfiles') + counts.total('contactSharedWithMe')})',
                text: 'Contacts you viewed and contacts shared with you',
                onTap: () => _open('Contacts', ['contactsViewed', 'sharedWithMe', 'sharedByMe']),
              ),
              _row(
                title: 'Ignored & Blocked (${counts.total('ignored') + counts.total('blocked')})',
                text: 'Members hidden from your matches',
                onTap: () => _open('Ignored & Blocked', ['ignored', 'blocked']),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  int _countOf(ActivityCounts c, InboxList l) =>
      l == Inboxes.accepted ? c.total('accepted') + c.total('acceptedByMe') : c.total(l.countKey);

  Widget _carousel() {
    final l = _inboxes[_chip];
    final height = MediaQuery.of(context).size.height * 0.62;
    if (_loader.items.isEmpty) {
      return SizedBox(
        height: 260,
        child: _loader.loading
            ? const Center(child: CircularProgressIndicator(color: Js.red))
            : InboxEmpty(
                title: _loader.error == null ? l.emptyTitle : 'Could not load', text: _loader.error ?? l.emptyText),
      );
    }
    return SizedBox(
      height: height,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 600) _loader.more();
          return false;
        },
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: _loader.items.length,
          separatorBuilder: (_, __) => const SizedBox(width: 12),
          itemBuilder: (context, i) {
            final m = _loader.items[i];
            return SizedBox(
              width: MediaQuery.of(context).size.width * 0.8,
              child: PhotoCard(
                m: m,
                header: l.header(m),
                goldBorder: m.isSuperReceived && l == Inboxes.received,
                onTap: () => openProfile(context, [for (final x in _loader.items) x.id], i),
                actions: CardActions(
                  m: m,
                  sentList: l == Inboxes.sent,
                  onGone: () => setState(() => _loader.items.removeAt(i)),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _row({required String title, required String text, required VoidCallback onTap}) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w500, color: Js.ink)),
                const SizedBox(height: 3),
                Text(text, style: Js.small),
              ]),
            ),
            const Icon(Icons.chevron_right, color: Js.muted),
          ]),
        ),
      );
}

class _StatCard extends StatelessWidget {
  final int? value;
  final String label;
  final Color color;
  final Color soft;
  final bool locked;
  final VoidCallback onTap;
  const _StatCard(
      {required this.value,
      required this.label,
      required this.color,
      required this.soft,
      required this.onTap,
      this.locked = false});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: Colors.black26,
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 10, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(16)),
                child: Text(value == null ? '–' : '$value',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: color)),
              ),
              if (locked) ...[
                const Spacer(),
                const Icon(Icons.lock_outline, size: 18, color: Js.muted),
              ],
            ]),
            const SizedBox(height: 8),
            Text(label,
                style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500, color: Js.ink, height: 1.2)),
          ]),
        ),
      ),
    );
  }
}
