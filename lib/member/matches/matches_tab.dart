import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../models/member_card.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/card_actions.dart';
import '../widgets/member_header.dart';
import '../widgets/photo_card.dart';
import 'refine_screen.dart';
import '../profile/profile_pager.dart';

/// The home tab: search bar, quick filters and one big match card at a time.
class MatchesTab extends StatefulWidget {
  const MatchesTab({super.key});

  @override
  State<MatchesTab> createState() => _MatchesTabState();
}

class _MatchesTabState extends State<MatchesTab> {
  final _api = MemberApi.instance;
  final _pager = PageController();

  /// all, daily, new or top, as on the website
  String _list = 'all';
  Map<String, dynamic> _filters = {};
  List<MapEntry<String, String>> _chips = [];
  final List<MemberCard> _items = [];
  int _page = 1;
  int _total = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;
  int _request = 0;

  List<String> get _smart => [...((_filters['smart'] as List?) ?? const []).map((e) => '$e')];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _pager.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    _items.clear();
    _page = 1;
    _hasMore = true;
    _error = null;
    if (_pager.hasClients) _pager.jumpToPage(0);
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    final request = ++_request;
    setState(() => _loading = true);
    try {
      final page = await _api.matches(list: _list, filters: _filters, page: _page);
      if (request != _request || !mounted) return;
      setState(() {
        _items.addAll(page.items);
        _total = page.total;
        _hasMore = page.hasMore;
        if (page.chips.isNotEmpty) _chips = page.chips;
        _page++;
      });
    } on ApiException catch (e) {
      if (request == _request && mounted) setState(() => _error = e.message);
    } finally {
      if (request == _request && mounted) setState(() => _loading = false);
    }
  }

  void _setList(String list) {
    setState(() => _list = _list == list ? 'all' : list);
    _reload();
  }

  void _toggleSmart(String value) {
    final s = _smart;
    s.contains(value) ? s.remove(value) : s.add(value);
    setState(() => _filters = {..._filters, 'smart': s});
    _reload();
  }

  Future<void> _openRefine() async {
    final result = await Navigator.of(context).push<Map<String, dynamic>>(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => RefineScreen(list: _list, filters: _filters),
    ));
    if (result != null) {
      setState(() => _filters = result);
      _reload();
    }
  }

  int get _activeFilterCount => _filters.entries
      .where((e) => e.value is List ? (e.value as List).isNotEmpty : e.value != null)
      .length;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Column(children: [
        const MemberHeader('Matches'),
        _searchBar(),
        _chipRow(),
        Expanded(child: _feed()),
      ]),
    );
  }

  Widget _searchBar() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
        child: Container(
          height: 42,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(21),
            border: Border.all(color: const Color(0xFFE8E9ED)),
            boxShadow: const [
              BoxShadow(color: Color(0x29000000), blurRadius: 10, offset: Offset(0, 2)),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(21),
              onTap: () async {
                final searched = await context.push<bool>('/settings-partner-preference');
                if (searched == true) _reload();
              },
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Row(children: [
                  Icon(Icons.search, color: Color(0xFF2B2F38), size: 25),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text("Tell us what you're looking for",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 16, color: Color(0xFF2B2F38))),
                  ),
                ]),
              ),
            ),
          ),
        ),
      );

  Widget _chip(String label, {bool selected = false, VoidCallback? onTap, IconData? icon}) => Material(
        color: selected ? Js.redSoft : Colors.white,
        shape: StadiumBorder(
            side: BorderSide(color: selected ? Js.red : const Color(0xFF9EA4AE), width: 1.2)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Container(
            height: 32,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (icon != null) ...[
                Icon(icon, size: 19, color: selected ? Js.red : const Color(0xFF2B2F38)),
                const SizedBox(width: 6),
              ],
              Text(label,
                  style: TextStyle(
                      fontSize: 15.5,
                      color: selected ? Js.red : const Color(0xFF2B2F38),
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
            ]),
          ),
        ),
      );

  Widget _chipRow() {
    final n = _activeFilterCount;
    final lists = const [MapEntry('daily', 'Daily Picks'), MapEntry('top', 'Top Profiles')];
    return SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
        children: [
          _chip(n == 0 ? 'Filters' : 'Filters ($n)', selected: n > 0, icon: Icons.tune, onTap: _openRefine),
          Container(
              width: 1.2,
              margin: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              color: const Color(0xFFCDD0D6)),
          for (final l in lists) ...[
            _chip(l.value, selected: _list == l.key, onTap: () => _setList(l.key)),
            const SizedBox(width: 8),
          ],
          for (final c in _chips) ...[
            _chip(c.value, selected: _smart.contains(c.key), onTap: () => _toggleSmart(c.key)),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _feed() {
    if (_items.isEmpty) {
      if (_loading) return const Center(child: CircularProgressIndicator(color: Js.red));
      return _EmptyFeed(
        error: _error,
        filtered: _activeFilterCount > 0 || _list != 'all',
        onRetry: _reload,
        onClear: () {
          setState(() {
            _filters = {};
            _list = 'all';
          });
          _reload();
        },
      );
    }
    return RefreshIndicator(
      color: Js.red,
      onRefresh: _reload,
      child: PageView.builder(
        controller: _pager,
        scrollDirection: Axis.vertical,
        itemCount: _items.length + (_hasMore ? 1 : 0),
        onPageChanged: (i) {
          if (i >= _items.length - 3) _loadMore();
        },
        itemBuilder: (context, i) {
          if (i >= _items.length) {
            return const Center(child: CircularProgressIndicator(color: Js.red));
          }
          final m = _items[i];
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
            child: PhotoCard(
              key: ValueKey(m.id),
              m: m,
              header: i == 0 && _total > 0 ? '$_total ${_total == 1 ? 'match' : 'matches'}' : null,
              onTap: () => openProfile(context, [for (final x in _items) x.id], i),
              actions: CardActions(
                m: m,
                onGone: () {
                  setState(() => _items.removeAt(i));
                  if (_items.length < 3) _loadMore();
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _EmptyFeed extends StatelessWidget {
  final String? error;
  final bool filtered;
  final VoidCallback onRetry;
  final VoidCallback onClear;
  const _EmptyFeed({this.error, required this.filtered, required this.onRetry, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 84,
            height: 84,
            decoration: const BoxDecoration(color: Js.redSoft, shape: BoxShape.circle),
            child: Icon(error != null ? Icons.wifi_off : Icons.favorite_border, color: Js.red, size: 40),
          ),
          const SizedBox(height: 18),
          Text(
              error != null
                  ? 'Could not load matches'
                  : filtered
                      ? 'No matches for these filters'
                      : 'No new matches right now',
              style: Js.h2,
              textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(
              error ??
                  (filtered
                      ? 'Remove some filters to see more members.'
                      : 'New members join every day. Widen your partner preference to see more.'),
              style: Js.body.copyWith(color: Js.muted),
              textAlign: TextAlign.center),
          const SizedBox(height: 22),
          SizedBox(
            width: 220,
            child: JsButton(error != null ? 'Try again' : filtered ? 'Clear filters' : 'Refresh',
                onPressed: error == null && filtered ? onClear : onRetry),
          ),
        ]),
      ),
    );
  }
}
