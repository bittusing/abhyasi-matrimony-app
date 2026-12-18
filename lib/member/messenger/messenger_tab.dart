import 'dart:async';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../config/api_config.dart';
import '../../models/member_card.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/chat_socket.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../activity/inbox.dart';
import '../widgets/member_header.dart';

/// Messenger: online matches on top, then the conversations.
class MessengerTab extends StatefulWidget {
  const MessengerTab({super.key});

  @override
  State<MessengerTab> createState() => _MessengerTabState();
}

class _MessengerTabState extends State<MessengerTab> with SingleTickerProviderStateMixin {
  final _api = MemberApi.instance;
  late final _tabs = TabController(length: 3, vsync: this);
  List<ChatSummary> _chats = [];
  List<MemberCard> _accepted = [];
  List<MemberCard> _interests = [];

  /// Members who match the partner preference and were on the app in the last few minutes
  List<MemberCard> _onlineMatches = [];
  int _onlineTotal = 0;
  bool _loading = true;
  String? _error;

  /// All, Unread or Online
  String _filter = 'All';
  StreamSubscription<ChatEvent>? _sub;

  @override
  void initState() {
    super.initState();
    ChatSocket.instance.connect();
    _sub = ChatSocket.instance.events.listen((e) {
      if (e.name == 'receive_message' || e.name == 'message_sent') _load(quiet: true);
    });
    _load();
  }

  @override
  void dispose() {
    _sub?.cancel();
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load({bool quiet = false}) async {
    if (!quiet) setState(() => _loading = true);
    try {
      final r = await Future.wait([
        _api.chats(),
        _api.list('dashboard/getAcceptanceProfiles/acceptedMe', limit: 50),
        _api.list('dashboard/getAcceptanceProfiles/acceptedByMe', limit: 50),
        _api.list('interest/getInterests', limit: 50),
        _api.matches(filters: const {'smart': ['online']}, limit: 20).catchError((_) => MemberPage.empty),
      ]);
      if (!mounted) return;
      final seen = <String>{};
      setState(() {
        _chats = r[0] as List<ChatSummary>;
        _accepted = [
          for (final m in [...(r[1] as MemberPage).items, ...(r[2] as MemberPage).items])
            if (seen.add(m.id)) m
        ];
        _interests = (r[3] as MemberPage).items;
        final onlinePage = r[4] as MemberPage;
        _onlineMatches = onlinePage.items;
        _onlineTotal = onlinePage.total;
        _error = null;
      });
      context.read<MemberProvider>().setUnreadChats(_chats.fold(0, (s, c) => s + c.unreadCount));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _openChat(String id, String name) async {
    await context.push('/chat/$id?name=${Uri.encodeComponent(name)}');
    _load(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final online = context.watch<ChatSocket>().online;
    // Online matches from the search, plus accepted members the chat server sees online
    final seen = <String>{};
    final onlineMatches = [
      for (final m in [..._accepted.where((m) => online.contains(m.id)), ..._onlineMatches])
        if (seen.add(m.id)) m
    ];
    final onlineCount = _onlineTotal + _accepted.where((m) => online.contains(m.id) && !_onlineMatches.any((o) => o.id == m.id)).length;
    return SafeArea(
      bottom: false,
      child: Column(children: [
        const MemberHeader('Messenger'),
        Expanded(
          child: RefreshIndicator(
            color: Js.red,
            onRefresh: _load,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                if (onlineMatches.isNotEmpty) SliverToBoxAdapter(child: _onlineStrip(onlineMatches, onlineCount)),
                const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
                    child: Text('My Conversations',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Js.ink)),
                  ),
                ),
                SliverToBoxAdapter(
                  child: TabBar(
                    controller: _tabs,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 10),
                    indicatorColor: Js.red,
                    indicatorWeight: 2.5,
                    indicatorSize: TabBarIndicatorSize.tab,
                    labelColor: Js.ink,
                    unselectedLabelColor: const Color(0xFF6B717C),
                    labelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                    unselectedLabelStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w400),
                    dividerColor: Js.line,
                    tabs: const [Tab(text: 'Accepted'), Tab(text: 'Interests'), Tab(text: 'Calls & Contacts')],
                  ),
                ),
              ],
              body: TabBarView(controller: _tabs, children: [
                _acceptedTab(online),
                _interestsTab(),
                const _ContactsTab(),
              ]),
            ),
          ),
        ),
      ]),
    );
  }

  Widget _onlineStrip(List<MemberCard> list, int total) {
    const shown = 5;
    final more = total - shown;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 6, 0),
        child: Row(children: [
          const Text('Online Matches', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Js.ink)),
          const SizedBox(width: 8),
          Text('$total', style: const TextStyle(fontSize: 15, color: Color(0xFF6B717C))),
          const Spacer(),
          TextButton(
            onPressed: () => _openOnlineList(list),
            style: TextButton.styleFrom(
                foregroundColor: Js.red, visualDensity: VisualDensity.compact, padding: const EdgeInsets.symmetric(horizontal: 10)),
            child: const Text('View All', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Text('Initiate a chat with your matches to get faster response',
            style: TextStyle(fontSize: 13, color: Color(0xFF4B5160))),
      ),
      SizedBox(
        height: 86,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            for (final m in list.take(shown)) _onlineAvatar(m),
            if (more > 0)
              _bubble(
                  onTap: () => _openOnlineList(list),
                  child: Container(
                    width: 56,
                    height: 56,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(color: Color(0xFF2B2F38), shape: BoxShape.circle),
                    child: Text('+$more',
                        style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
                  ),
                  label: 'View All'),
          ],
        ),
      ),
    ]);
  }

  Widget _bubble({required Widget child, required String label, required VoidCallback onTap}) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: 76,
          child: Column(children: [
            child,
            const SizedBox(height: 6),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 12.5, color: Js.ink)),
          ]),
        ),
      );

  Widget _onlineAvatar(MemberCard m) => _bubble(
        onTap: () => _openOnline(m),
        child: MemberAvatar(url: m.photoUrl(width: 160), size: 56, name: m.displayName, online: true),
        label: m.displayName,
      );

  /// Connected members open the chat; others open their profile, where a chat can be started.
  void _openOnline(MemberCard m) {
    if (_accepted.any((a) => a.id == m.id)) {
      _openChat(m.id, m.displayName);
    } else {
      context.push('/profile/${m.id}');
    }
  }

  void _openOnlineList(List<MemberCard> list) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          title: const Text('Online Matches', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: Js.ink)),
        ),
        body: GridView.count(
          crossAxisCount: 4,
          padding: const EdgeInsets.all(12),
          childAspectRatio: 0.78,
          children: [for (final m in list) _onlineAvatar(m)],
        ),
      ),
    ));
  }

  Widget _acceptedTab(Set<String> online) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Js.red));
    if (_error != null) return InboxEmpty(title: 'Could not load', text: _error!, onRetry: _load);
    // Conversations first, then accepted members without messages yet
    final talked = {for (final c in _chats) c.userId};
    final rows = <_Row>[
      for (final c in _chats)
        _Row(c.userId, c.userName, c.photoId == null ? null : ApiConfig.buildImageUrl(c.userId, c.photoId!, width: 160),
            c.lastMessage.isEmpty ? 'Say hello' : '${c.isLastMessageFromMe ? 'You: ' : ''}${c.lastMessage}',
            c.lastMessageTime, c.unreadCount, !c.isLastMessageFromMe && c.lastMessage.isNotEmpty),
      for (final m in _accepted)
        if (!talked.contains(m.id))
          _Row(m.id, m.displayName, m.photoUrl(width: 160),
              m.sentInterest == 'accept' ? 'They accepted your interest' : 'You accepted the interest',
              null, 0, m.sentInterest == 'accept'),
    ];
    final shown = rows.where((r) => switch (_filter) {
          'Unread' => r.unread > 0,
          'Online' => online.contains(r.id),
          _ => true,
        });
    final onlineCount = rows.where((r) => online.contains(r.id)).length;
    return ListView(padding: const EdgeInsets.only(bottom: 20), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Row(children: [
          for (final f in ['All', 'Unread', 'Online']) ...[
            JsChip(f == 'Online' ? 'Online ($onlineCount)' : f,
                dense: true, selected: _filter == f, onTap: () => setState(() => _filter = f)),
            const SizedBox(width: 8),
          ],
        ]),
      ),
      if (shown.isEmpty)
        const SizedBox(
          height: 260,
          child: InboxEmpty(
              title: 'No conversations yet',
              text: 'When an interest is accepted you can chat here. Paid members can start a chat with anyone.'),
        ),
      for (final r in shown)
        _ChatRow(row: r, online: online.contains(r.id), onTap: () => _openChat(r.id, r.name)),
    ]);
  }

  Widget _interestsTab() {
    if (_loading) return const Center(child: CircularProgressIndicator(color: Js.red));
    if (_interests.isEmpty) {
      return const InboxEmpty(title: 'No pending interests', text: 'Interests you receive appear here, with any message.');
    }
    return ListView(padding: const EdgeInsets.only(top: 8, bottom: 20), children: [
      for (final m in _interests)
        _ChatRow(
          row: _Row(
              m.id,
              m.displayName,
              m.photoUrl(width: 160),
              [
                [m.age == null ? null : '${m.age} Years', m.heightText, m.labels['occupation']]
                    .where((e) => e != null && e.isNotEmpty)
                    .join(', '),
                [m.labels['caste'], m.labels['motherTongue']].where((e) => e != null && e.isNotEmpty).join(', '),
                [m.labels['income'], m.labels['maritalStatus']].where((e) => e != null && e.isNotEmpty).join(' '),
              ].where((e) => e.isNotEmpty).join('\n'),
              m.actionAt,
              0,
              false,
              relative: true),
          online: false,
          onTap: () => context.push('/profile/${m.id}'),
        ),
    ]);
  }
}

class _Row {
  final String id;
  final String name;
  final String? photo;
  final String text;
  final DateTime? time;
  final int unread;
  final bool yourTurn;

  /// "14h ago" instead of a date
  final bool relative;
  _Row(this.id, this.name, this.photo, this.text, this.time, this.unread, this.yourTurn, {this.relative = false});
}

class _ChatRow extends StatelessWidget {
  final _Row row;
  final bool online;
  final VoidCallback onTap;
  const _ChatRow({required this.row, required this.online, required this.onTap});

  String _when(DateTime? t, bool relative) {
    if (t == null) return '';
    final local = t.toLocal();
    final now = DateTime.now();
    final ago = now.difference(local);
    if (relative) {
      if (ago.inMinutes < 60) return '${ago.inMinutes.clamp(1, 59)}m ago';
      if (ago.inHours < 24) return '${ago.inHours}h ago';
      if (ago.inDays < 7) return '${ago.inDays}d ago';
    } else if (ago.inHours < 24 && now.day == local.day) {
      return DateFormat('h:mm a').format(local);
    }
    return DateFormat('dd/MM/yy').format(local);
  }

  @override
  Widget build(BuildContext context) {
    final multi = row.text.contains('\n');
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 16, 0),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          MemberAvatar(url: row.photo, size: 56, name: row.name, online: online),
          const SizedBox(width: 16),
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(bottom: 12),
              decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(row.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 17,
                            color: Js.ink,
                            fontWeight: row.unread > 0 ? FontWeight.w700 : FontWeight.w500)),
                  ),
                  Text(_when(row.time, row.relative),
                      style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B717C))),
                ]),
                const SizedBox(height: 5),
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                  Expanded(
                    child: Text(row.text,
                        maxLines: multi ? 3 : 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14.5,
                            height: multi ? 1.45 : null,
                            color: row.unread > 0 ? Js.ink : const Color(0xFF5F6670),
                            fontWeight: row.unread > 0 ? FontWeight.w600 : FontWeight.w400)),
                  ),
                  if (row.unread > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(color: Js.red, borderRadius: BorderRadius.circular(10)),
                      child: Text('${row.unread}',
                          style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700)),
                    )
                  else if (row.yourTurn)
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                          border: Border.all(color: Js.red, width: 0.9), borderRadius: BorderRadius.circular(12)),
                      child: const Text('Your Turn - Reply',
                          style: TextStyle(color: Js.red, fontSize: 11, fontWeight: FontWeight.w500)),
                    ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

/// Contact views and shared contacts.
class _ContactsTab extends StatelessWidget {
  const _ContactsTab();

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: Container(
            decoration: BoxDecoration(color: Js.greyBg, borderRadius: BorderRadius.circular(24)),
            child: TabBar(
              indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Js.red)),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelColor: Js.red,
              unselectedLabelColor: Js.text,
              tabs: const [Tab(text: 'Contact views', height: 40), Tab(text: 'Shared with me', height: 40)],
            ),
          ),
        ),
        Expanded(
          child: TabBarView(children: [
            InboxView(list: Inboxes.contactsViewed),
            InboxView(list: Inboxes.sharedWithMe),
          ]),
        ),
      ]),
    );
  }
}
