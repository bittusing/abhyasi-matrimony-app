import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/member_card.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/card_actions.dart';
import '../widgets/member_actions.dart';
import '../widgets/photo_card.dart';
import '../profile/profile_pager.dart';

/// One list of the Activity area: where it comes from and how its cards are titled.
class InboxList {
  final String label;

  /// Count key in `dashboard/activityCounts`
  final String countKey;
  final List<String> endpoints;

  /// Name for `updateNotificationCount`, so the red numbers go away
  final String? seenType;
  final String Function(MemberCard m) header;
  final String emptyTitle;
  final String emptyText;

  const InboxList({
    required this.label,
    required this.countKey,
    required this.endpoints,
    required this.header,
    this.seenType,
    required this.emptyTitle,
    required this.emptyText,
  });
}

String _on(MemberCard m) => m.actionAt == null ? '' : '\non ${DateFormat('d MMM yy').format(m.actionAt!.toLocal())}';
String _received(MemberCard m) => m.remindedAt != null
    ? 'Reminder Received\non ${DateFormat('d MMM yy').format(m.remindedAt!.toLocal())}'
    : '${m.isSuperReceived ? 'Super Interest Received' : 'Interest Received'}${_on(m)}';
String _sent(MemberCard m) => '${m.isSuperSent ? 'Super Interest Sent' : 'Interest Sent'}${_on(m)}';
String _accepted(MemberCard m) => '${m.sentInterest == 'accept' ? 'Accepted your interest' : 'You accepted'}${_on(m)}';

class Inboxes {
  static final received = InboxList(
      label: 'Received',
      countKey: 'interestReceived',
      endpoints: const ['interest/getInterests'],
      seenType: 'interestReceived',
      header: _received,
      emptyTitle: 'No new interests',
      emptyText: 'Interests that members send you appear here.');

  /// Interests from members who do not fit your criteria (Privacy Settings → "Only to matches that fit My criteria").
  static final filtered = InboxList(
      label: 'Filtered',
      countKey: 'filteredInterests',
      endpoints: const ['interest/getFilteredInterests'],
      seenType: 'filteredInterests',
      header: _received,
      emptyTitle: 'No filtered interests',
      emptyText: 'Interests from members who do not fit your criteria appear here, so they do not crowd your inbox.');
  static final accepted = InboxList(
      label: 'Accepted',
      countKey: 'accepted',
      endpoints: const ['dashboard/getAcceptanceProfiles/acceptedMe', 'dashboard/getAcceptanceProfiles/acceptedByMe'],
      seenType: 'acceptedMe',
      header: _accepted,
      emptyTitle: 'No accepted interests yet',
      emptyText: 'When an interest is accepted, by you or by them, the member appears here and you can chat.');
  static final sent = InboxList(
      label: 'Sent',
      countKey: 'interestSent',
      endpoints: const ['dashboard/getMyInterestedProfiles'],
      seenType: 'interestSent',
      header: _sent,
      emptyTitle: 'No interests sent',
      emptyText: 'Send interests to members you like from Matches.');
  static final visitors = InboxList(
      label: 'Profile Visitors',
      countKey: 'visitors',
      endpoints: const ['dashboard/getProfileVisitors'],
      header: (_) => 'Visited your profile',
      emptyTitle: 'No visitors yet',
      emptyText: 'Members who view your profile appear here.');
  static final shortlisted = InboxList(
      label: 'Shortlisted',
      countKey: 'shortlisted',
      endpoints: const ['dashboard/getMyShortlistedProfiles'],
      seenType: 'shortlistedProfile',
      header: (_) => 'Shortlisted by you',
      emptyTitle: 'Nobody shortlisted yet',
      emptyText: 'Tap the star on a profile to keep it here.');
  static final iDeclined = InboxList(
      label: 'Declined by me',
      countKey: 'iDeclined',
      endpoints: const ['dashboard/getMyDeclinedProfiles'],
      seenType: 'iDeclined',
      header: (m) => 'You declined${_on(m)}',
      emptyTitle: 'Nothing here',
      emptyText: 'Interests you decline appear here.');
  static final theyDeclined = InboxList(
      label: 'Declined by them',
      countKey: 'theyDeclined',
      endpoints: const ['dashboard/getUsersWhoHaveDeclinedMe'],
      seenType: 'theyDeclined',
      header: (m) => 'Declined your interest${_on(m)}',
      emptyTitle: 'Nothing here',
      emptyText: 'Members who decline your interest appear here.');
  static final contactsViewed = InboxList(
      label: 'Contacts viewed',
      countKey: 'unlockedProfiles',
      endpoints: const ['dashboard/getMyUnlockedProfiles'],
      seenType: 'unlockedProfiles',
      header: (_) => 'You viewed the contact',
      emptyTitle: 'No contact views yet',
      emptyText: 'Reach out to profiles you like and start a conversation.');
  static final sharedWithMe = InboxList(
      label: 'Shared with me',
      countKey: 'contactSharedWithMe',
      endpoints: const ['dashboard/contactsSharedWithMe'],
      seenType: 'contactSharedWithMe',
      header: (_) => 'Shared the contact with you',
      emptyTitle: 'Nothing shared yet',
      emptyText: 'Members who share their phone number with you appear here.');
  static final sharedByMe = InboxList(
      label: 'Shared by me',
      countKey: 'contactSharedByMe',
      endpoints: const ['dashboard/contactsSharedByMe'],
      header: (_) => 'You shared your contact',
      emptyTitle: 'Nothing shared yet',
      emptyText: 'Members you share your phone number with appear here.');
  static final ignored = InboxList(
      label: 'Ignored',
      countKey: 'ignored',
      endpoints: const ['dashboard/getAllIgnoredProfiles'],
      seenType: 'ignoredProfile',
      header: (_) => 'Ignored',
      emptyTitle: 'Nobody ignored',
      emptyText: 'Members you ignore are hidden from your matches and listed here.');
  static final blocked = InboxList(
      label: 'Blocked',
      countKey: 'blocked',
      endpoints: const ['dashboard/getMyBlockedProfiles'],
      seenType: 'blockedProfile',
      header: (_) => 'Blocked',
      emptyTitle: 'Nobody blocked',
      emptyText: 'Members you block cannot see you or contact you.');

  static final byName = {
    'received': received,
    'filtered': filtered,
    'accepted': accepted,
    'sent': sent,
    'visitors': visitors,
    'shortlisted': shortlisted,
    'iDeclined': iDeclined,
    'theyDeclined': theyDeclined,
    'contactsViewed': contactsViewed,
    'sharedWithMe': sharedWithMe,
    'sharedByMe': sharedByMe,
    'ignored': ignored,
    'blocked': blocked,
  };
}

/// Loads one inbox page by page; merges several endpoints into one list.
class InboxLoader extends ChangeNotifier {
  final InboxList list;
  InboxLoader(this.list);

  final items = <MemberCard>[];
  int page = 1;
  bool hasMore = true;
  bool loading = false;
  String? error;

  /// Set when the plan does not include this list (profile visitors)
  String? locked;
  int lockedCount = 0;

  Future<void> reload() async {
    items.clear();
    page = 1;
    hasMore = true;
    error = null;
    locked = null;
    await more();
  }

  Future<void> more() async {
    if (loading || !hasMore) return;
    loading = true;
    notifyListeners();
    try {
      final pages = await Future.wait([for (final e in list.endpoints) MemberApi.instance.list(e, page: page)]);
      final seen = items.map((e) => e.id).toSet();
      for (final p in pages) {
        for (final m in p.items) {
          if (seen.add(m.id)) items.add(m);
        }
      }
      hasMore = pages.any((p) => p.hasMore);
      page++;
      if (list.seenType != null) {
        MemberApi.instance
            .markSeen([for (final p in pages) ...p.items.map((e) => e.id)], list.seenType!).catchError((_) {});
      }
    } on ApiException catch (e) {
      final d = e.details;
      if (e.statusCode == 403 && d is Map) {
        locked = '${d['msg'] ?? e.message}';
        lockedCount = (d['count'] as num?)?.toInt() ?? 0;
        hasMore = false;
      } else {
        error = e.message;
      }
    } finally {
      loading = false;
      notifyListeners();
    }
  }
}

/// A full screen of one or more inboxes as tabs.
class InboxScreen extends StatelessWidget {
  final String title;
  final List<InboxList> lists;
  final int initial;
  const InboxScreen({super.key, required this.title, required this.lists, this.initial = 0});

  @override
  Widget build(BuildContext context) {
    final counts = context.watch<MemberProvider>().counts;
    String tabLabel(InboxList l) {
      final n = counts.total(l.countKey);
      return n > 0 ? '${l.label.toUpperCase()} ($n)' : l.label.toUpperCase();
    }

    final appBar = AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      title: Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: Js.ink)),
      bottom: lists.length < 2
          ? null
          : TabBar(
              isScrollable: lists.length > 2,
              tabAlignment: lists.length > 2 ? TabAlignment.start : TabAlignment.fill,
              indicatorColor: Js.red,
              labelColor: Js.ink,
              unselectedLabelColor: Js.muted,
              labelStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              tabs: [for (final l in lists) Tab(text: tabLabel(l))],
            ),
    );
    return DefaultTabController(
      length: lists.length,
      initialIndex: initial,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: appBar,
        body: TabBarView(children: [for (final l in lists) InboxView(list: l)]),
      ),
    );
  }
}

/// The cards of one inbox, one under the other.
class InboxView extends StatefulWidget {
  final InboxList list;
  const InboxView({super.key, required this.list});

  @override
  State<InboxView> createState() => _InboxViewState();
}

class _InboxViewState extends State<InboxView> with AutomaticKeepAliveClientMixin {
  late final loader = InboxLoader(widget.list)..addListener(_update);

  void _update() {
    if (mounted) setState(() {});
  }

  @override
  void initState() {
    super.initState();
    loader.reload();
  }

  @override
  void dispose() {
    loader.dispose();
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l = widget.list;
    if (loader.items.isEmpty) {
      if (loader.loading) return const Center(child: CircularProgressIndicator(color: Js.red));
      if (loader.locked != null) {
        return _Locked(text: loader.locked!, count: loader.lockedCount);
      }
      return InboxEmpty(
          title: loader.error == null ? l.emptyTitle : 'Could not load',
          text: loader.error ?? l.emptyText,
          onRetry: loader.reload);
    }
    final height = MediaQuery.of(context).size.height * 0.68;
    return RefreshIndicator(
      color: Js.red,
      onRefresh: loader.reload,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.extentAfter < 900) loader.more();
          return false;
        },
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
          itemCount: loader.items.length + (loader.hasMore ? 1 : 0),
          itemBuilder: (context, i) {
            if (i >= loader.items.length) {
              return const Padding(
                  padding: EdgeInsets.all(20), child: Center(child: CircularProgressIndicator(color: Js.red)));
            }
            final m = loader.items[i];
            return Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: SizedBox(
                height: height,
                child: PhotoCard(
                  m: m,
                  header: l.header(m),
                  goldBorder: m.isSuperReceived && l == Inboxes.received,
                  onTap: () => openProfile(context, [for (final x in loader.items) x.id], i),
                  actions: _actionsFor(context, l, m, () => setState(() => loader.items.removeAt(i))),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Buttons of a card in a list. Blocked and ignored members get their own undo button.
Widget _actionsFor(BuildContext context, InboxList l, MemberCard m, VoidCallback remove) {
  if (l == Inboxes.blocked || l == Inboxes.ignored) {
    final blocked = l == Inboxes.blocked;
    return Center(
      child: RoundAction(blocked ? Icons.lock_open : Icons.undo, blocked ? 'Unblock' : 'Un-ignore', onTap: () async {
        final ok = blocked
            ? await MemberActions.block(context, m.id, m.displayName, false)
            : await MemberApi.instance.ignore(m.id, false).then((_) => true, onError: (_) => false);
        if (ok) remove();
      }),
    );
  }
  return CardActions(m: m, onGone: remove, sentList: l == Inboxes.sent);
}

class InboxEmpty extends StatelessWidget {
  final String title;
  final String text;
  final VoidCallback? onRetry;
  const InboxEmpty({super.key, required this.title, required this.text, this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(color: Js.greyBg, shape: BoxShape.circle),
              child: const Icon(Icons.inbox_outlined, size: 36, color: Js.muted),
            ),
            const SizedBox(height: 16),
            Text(title, style: Js.h2, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(text, style: Js.body.copyWith(color: Js.muted), textAlign: TextAlign.center),
            if (onRetry != null) ...[
              const SizedBox(height: 10),
              TextButton(onPressed: onRetry, child: const Text('Refresh', style: Js.link)),
            ],
          ]),
        ),
      );
}

class _Locked extends StatelessWidget {
  final String text;
  final int count;
  const _Locked({required this.text, required this.count});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 80,
              height: 80,
              decoration: const BoxDecoration(color: Js.purpleSoft, shape: BoxShape.circle),
              child: const Icon(Icons.lock_outline, size: 36, color: Js.purple),
            ),
            const SizedBox(height: 16),
            Text(count > 0 ? '$count members viewed your profile' : 'See who viewed your profile',
                style: Js.h2, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(text, style: Js.body.copyWith(color: Js.muted), textAlign: TextAlign.center),
            const SizedBox(height: 20),
            SizedBox(
              width: 220,
              child: JsButton('View plans',
                  onPressed: () => MemberActions.showUpgrade(context, 'Profile visitors are part of a paid plan.')),
            ),
          ]),
        ),
      );
}
