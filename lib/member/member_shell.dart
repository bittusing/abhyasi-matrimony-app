import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/member_provider.dart';
import '../theme/js.dart';
import 'activity/activity_tab.dart';
import 'matches/matches_tab.dart';
import 'member_drawer.dart';
import 'membership/member_tab.dart';
import 'messenger/messenger_tab.dart';

/// The member area: Matches, Activity, Messenger and Member, with the menu behind the own photo.
class MemberShell extends StatefulWidget {
  final int initialTab;
  const MemberShell({super.key, this.initialTab = 0});

  /// Lets any screen switch the tab, for example "View plans" opens Member.
  static final tab = ValueNotifier<int>(0);

  static final scaffoldKey = GlobalKey<ScaffoldState>();

  static void openDrawer() => scaffoldKey.currentState?.openDrawer();

  @override
  State<MemberShell> createState() => _MemberShellState();
}

class _MemberShellState extends State<MemberShell> with WidgetsBindingObserver {
  final _visited = <int>{};

  @override
  void initState() {
    super.initState();
    MemberShell.tab.value = widget.initialTab;
    _visited.add(widget.initialTab);
    MemberShell.tab.addListener(_onTab);
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<MemberProvider>().refresh());
  }

  @override
  void didUpdateWidget(MemberShell old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) MemberShell.tab.value = widget.initialTab;
  }

  @override
  void dispose() {
    MemberShell.tab.removeListener(_onTab);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) context.read<MemberProvider>().refreshCounts();
  }

  void _onTab() {
    setState(() => _visited.add(MemberShell.tab.value));
    context.read<MemberProvider>().refreshCounts();
  }

  @override
  Widget build(BuildContext context) {
    final index = MemberShell.tab.value;
    // A tab is built the first time it is opened and then kept, so it keeps its place.
    Widget lazy(int i, Widget Function() build) =>
        _visited.contains(i) ? build() : const SizedBox.shrink();
    return PopScope(
      canPop: index == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) MemberShell.tab.value = 0;
      },
      child: Scaffold(
        key: MemberShell.scaffoldKey,
        backgroundColor: Colors.white,
        drawer: const MemberDrawer(),
        body: IndexedStack(index: index, children: [
          lazy(0, () => const MatchesTab()),
          lazy(1, () => const ActivityTab()),
          lazy(2, () => const MessengerTab()),
          lazy(3, () => const MemberTab()),
        ]),
        bottomNavigationBar: const _BottomBar(),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar();

  @override
  Widget build(BuildContext context) {
    final m = context.watch<MemberProvider>();
    return ValueListenableBuilder<int>(
      valueListenable: MemberShell.tab,
      builder: (context, index, _) => Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(color: Color(0x1AE0245E), blurRadius: 18, offset: Offset(0, -4)),
            BoxShadow(color: Color(0x0F000000), blurRadius: 2, offset: Offset(0, -0.5)),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(children: [
              _item(0, index, Icons.favorite_border, Icons.favorite, 'Matches', 0),
              _item(1, index, Icons.schedule_outlined, Icons.watch_later, 'Activity',
                  m.counts.fresh('interestReceived')),
              _item(2, index, Icons.forum_outlined, Icons.forum, 'Messenger', m.unreadChats),
              Expanded(child: _MemberItem(selected: index == 3, paid: m.isPaid)),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _item(int i, int current, IconData icon, IconData active, String label, int badge) {
    final sel = i == current;
    return Expanded(
      child: InkWell(
        onTap: () => MemberShell.tab.value = i,
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Badge(
            isLabelVisible: badge > 0,
            label: Text(badge > 99 ? '99+' : '$badge'),
            backgroundColor: Js.red,
            child: Icon(sel ? active : icon, color: sel ? Js.red : const Color(0xFF7C828D), size: 27),
          ),
          const SizedBox(height: 4),
          Text(label,
              style: TextStyle(
                  fontSize: 14,
                  color: sel ? Js.ink : const Color(0xFF5F6670),
                  fontWeight: sel ? FontWeight.w600 : FontWeight.w400)),
        ]),
      ),
    );
  }
}

/// The last tab: a "Pro" tag that fills red when open, as on Jeevansathi.
class _MemberItem extends StatelessWidget {
  final bool selected;
  final bool paid;
  const _MemberItem({required this.selected, required this.paid});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => MemberShell.tab.value = 3,
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: selected ? Js.red : Colors.transparent,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: selected ? Js.red : const Color(0xFF7C828D), width: 1.4),
          ),
          child: Text(paid ? 'Pro' : 'Up',
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : const Color(0xFF7C828D))),
        ),
        const SizedBox(height: 5),
        Text(paid ? 'Member' : 'Upgrade',
            style: TextStyle(
                fontSize: 14,
                color: selected ? Js.ink : const Color(0xFF5F6670),
                fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
      ]),
    );
  }
}
