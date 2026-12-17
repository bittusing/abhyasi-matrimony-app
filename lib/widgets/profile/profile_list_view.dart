import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../models/profile_models.dart';
import '../../providers/notification_count_provider.dart';
import '../../screens/profile_lists/profile_list_type.dart';
import '../../services/api_client.dart';
import '../../services/profile_service.dart';
import '../../theme/colors.dart';
import '../../utils/profile_utils.dart';
import 'match_card.dart';

/// A list of members that loads more while scrolling. Shows [type], or the result of [filters].
class ProfileListView extends StatefulWidget {
  final ProfileListType type;
  final ProfileSearchPayload? filters;

  const ProfileListView(
      {super.key, this.type = ProfileListType.allProfiles, this.filters});

  @override
  State<ProfileListView> createState() => _ProfileListViewState();
}

class _ProfileListViewState extends State<ProfileListView>
    with AutomaticKeepAliveClientMixin {
  static const _pageSize = 12;

  final _service = ProfileService();
  final _profiles = <Map<String, dynamic>>[];
  final _seenIds = <String>{};
  final _busy = <String>{};
  int _page = 0;
  int _total = 0;
  int _removed = 0;
  bool _hasMore = true;
  bool _gotNothingNew = false;
  bool _isLoading = false;
  ApiException? _error;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  /// [reset] starts again from the first page, with the old list on screen until the new one is there.
  Future<void> _loadMore({bool reset = false}) async {
    if (_isLoading) return;
    _isLoading = true;
    if (mounted && _profiles.isEmpty) setState(() => _error = null);
    try {
      // Activity lists shrink when a profile is removed, so the page to load moves back with them.
      final page = reset
          ? 1
          : widget.type.seenAs != null && !_gotNothingNew
              ? _profiles.length ~/ _pageSize + 1
              : _page + 1;
      final response = widget.filters != null
          ? await _service.searchPage(widget.filters!,
              page: page, limit: _pageSize)
          : await _service.getPage(widget.type.endpoint,
              page: page, limit: _pageSize);
      if (!mounted) return;
      setState(() {
        if (reset) {
          _profiles.clear();
          _seenIds.clear();
          _removed = 0;
        }
        _page = page;
        _total = response.total;
        _hasMore = response.hasMore;
        _error = null;
        final fresh = response.data
            .map(transformProfile)
            .where((profile) => _seenIds.add(profile['id']))
            .toList();
        _gotNothingNew = fresh.isEmpty;
        _profiles.addAll(fresh);
      });
      _markSeen(response.data);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is ApiException
            ? e
            : ApiException('Something went wrong. Please try again.'));
      }
    } finally {
      _isLoading = false;
    }
  }

  Future<void> _markSeen(List<ApiProfile> loaded) async {
    final name = widget.filters == null ? widget.type.seenAs : null;
    if (name == null || loaded.isEmpty) return;
    final counts = context.read<NotificationCountProvider>();
    try {
      await _service.updateNotificationCount(
          loaded.map((p) => p.clientID ?? p.id ?? '').toList(), name);
      await counts.fetchCounts();
    } catch (_) {
      // Only the badge: it is right again the next time
    }
  }

  void _toast(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        backgroundColor: isError ? AppColors.error : AppColors.success,
      ));
  }

  /// Runs an action and changes only this card: the list does not jump or load again.
  Future<void> _run(Map<String, dynamic> profile,
      Future<void> Function(String id) action, String message,
      {bool remove = false, Map<String, dynamic>? change}) async {
    final id = profile['id'] as String;
    if (!_busy.add(id)) return;
    try {
      await action(id);
      if (!mounted) return;
      setState(() {
        if (remove) {
          _profiles.remove(profile);
          _removed++;
        } else if (change != null) {
          profile.addAll(change);
        }
      });
      _toast(message);
      context.read<NotificationCountProvider>().fetchCounts();
      if (_profiles.isEmpty && _hasMore) _loadMore();
    } catch (e) {
      _toast(e.toString(), isError: true);
    } finally {
      _busy.remove(id);
    }
  }

  List<CardAction> _actionsFor(Map<String, dynamic> p) {
    final interest = p['interestSent'] == true
        ? CardAction(
            Icons.check_circle,
            'Interest Sent',
            () => _run(p, _service.unsendInterest, 'Interest cancelled',
                change: {'interestSent': false}),
            highlighted: true)
        : CardAction(
            Icons.favorite_border,
            'Interest',
            () => _run(p, _service.sendInterest, 'Interest sent',
                change: {'interestSent': true}));
    final shortlist = p['isShortlisted'] == true
        ? CardAction(
            Icons.star,
            'Shortlisted',
            () => _run(
                p, _service.unshortlistProfile, 'Removed from your shortlist',
                change: {'isShortlisted': false}),
            highlighted: true)
        : CardAction(
            Icons.star_border,
            'Shortlist',
            () => _run(p, _service.shortlistProfile, 'Added to your shortlist',
                change: {'isShortlisted': true}));
    final ignore = CardAction(
        Icons.close,
        'Ignore',
        () =>
            _run(p, _service.ignoreProfile, 'Profile ignored', remove: true));
    final chat = CardAction(
        Icons.chat_bubble_outline, 'Chat', () => openChat(context, p));
    CardAction accept(String label) => CardAction(
        Icons.check_circle_outline,
        label,
        () => _run(p, _service.acceptInterest, 'Interest accepted',
            remove: true),
        highlighted: true);
    final decline = CardAction(
        Icons.highlight_off,
        'Decline',
        () => _run(p, _service.declineInterest, 'Interest declined',
            remove: true));

    switch (widget.filters != null ? ProfileListType.allProfiles : widget.type) {
      case ProfileListType.allProfiles:
      case ProfileListType.dailyRecommendations:
      case ProfileListType.justJoined:
      case ProfileListType.profileVisitors:
      case ProfileListType.unlocked:
        return [interest, shortlist, ignore, chat];
      case ProfileListType.interestReceived:
        return [accept('Accept'), decline, chat];
      case ProfileListType.interestSent:
        return [
          CardAction(
              Icons.undo,
              'Cancel Interest',
              () => _run(p, _service.unsendInterest, 'Interest cancelled',
                  remove: true)),
          shortlist,
          chat
        ];
      case ProfileListType.acceptedMe:
        return [shortlist, chat];
      case ProfileListType.acceptedByMe:
        return [decline, shortlist, chat];
      case ProfileListType.shortlisted:
        return [
          interest,
          CardAction(
              Icons.star,
              'Remove',
              () => _run(p, _service.unshortlistProfile,
                  'Removed from your shortlist',
                  remove: true),
              highlighted: true),
          chat
        ];
      case ProfileListType.iDeclined:
        return [accept('Accept Again')];
      case ProfileListType.theyDeclined:
        return [shortlist];
      case ProfileListType.ignored:
        return [
          CardAction(
              Icons.undo,
              'Remove from Ignored',
              () => _run(p, _service.unignoreProfile, 'Profile restored',
                  remove: true))
        ];
      case ProfileListType.blocked:
        return [
          CardAction(
              Icons.lock_open,
              'Unblock',
              () => _run(p, _service.unblockProfile, 'Profile unblocked',
                  remove: true))
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (_profiles.isEmpty) {
      if (_error != null) return _buildMessage(_error!);
      if (_page == 0) return const Center(child: CircularProgressIndicator());
      return _buildMessage(null);
    }
    final count = _total - _removed;
    return RefreshIndicator(
      onRefresh: () => _loadMore(reset: true),
      child: NotificationListener<ScrollNotification>(
        onNotification: (scroll) {
          // The next page is asked for well before the end, so that scrolling never stops.
          if (_hasMore &&
              _error == null &&
              scroll.metrics.axis == Axis.vertical &&
              scroll.metrics.extentAfter < 1500) {
            _loadMore();
          }
          return false;
        },
        child: ListView.builder(
          padding: const EdgeInsets.only(bottom: 24),
          itemCount: _profiles.length + 2,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
                child: Text('$count ${count == 1 ? 'profile' : 'profiles'}',
                    style: Theme.of(context).textTheme.bodySmall),
              );
            }
            if (index == _profiles.length + 1) return _buildFooter();
            final profile = _profiles[index - 1];
            return MatchCard(
              key: ValueKey(profile['id']),
              profile: profile,
              actions: _actionsFor(profile),
              onTap: () => context.push('/profile/${profile['id']}'),
            );
          },
        ),
      ),
    );
  }

  Widget _buildFooter() {
    if (_error != null) {
      return Center(
        child: TextButton.icon(
          onPressed: () {
            setState(() => _error = null);
            _loadMore();
          },
          icon: const Icon(Icons.refresh),
          label: Text('${_error!.message}  Tap to retry.'),
        ),
      );
    }
    if (!_hasMore) return const SizedBox(height: 8);
    return const Padding(
      padding: EdgeInsets.all(20),
      child: Center(child: CircularProgressIndicator()),
    );
  }

  Widget _buildMessage(ApiException? error) {
    final details = error?.details;
    final needsPlan = details is Map && details['upgradeRequired'] == true;
    return RefreshIndicator(
      onRefresh: () => _loadMore(reset: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(32, 96, 32, 32),
        children: [
          Icon(
              needsPlan
                  ? Icons.visibility_outlined
                  : error != null
                      ? Icons.cloud_off
                      : Icons.people_outline,
              size: 56,
              color: AppColors.primary.withOpacity(0.5)),
          const SizedBox(height: 16),
          Text(
            error?.message ??
                (widget.filters != null
                    ? 'No profiles match these filters. Try fewer filters.'
                    : widget.type.emptyText),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, height: 1.5),
          ),
          const SizedBox(height: 20),
          if (needsPlan)
            Center(
              child: ElevatedButton(
                  onPressed: () => context.push('/membership'),
                  child: const Text('See plans')),
            )
          else if (error != null)
            Center(
              child: ElevatedButton(
                  onPressed: _loadMore, child: const Text('Try again')),
            ),
        ],
      ),
    );
  }
}

/// Opens the conversation with the member of this card.
void openChat(BuildContext context, Map<String, dynamic> profile) {
  context.push('/messages/${profile['id']}', extra: {
    'name': profile['name'],
    'imageUrl': profile['imageUrl'],
    'gender': profile['gender'],
  });
}
