import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../services/member_api.dart';
import 'profile_screen.dart';

/// The list a profile was opened from, so a sideways swipe moves to the next or previous one.
class ProfileNav {
  final List<String> ids;
  final int index;
  const ProfileNav(this.ids, this.index);
}

/// Opens profile [index] of [ids]; swiping left or right moves through the rest of the list.
void openProfile(BuildContext context, List<String> ids, int index) {
  if (index < 0 || index >= ids.length) return;
  context.push('/profile/${ids[index]}', extra: ProfileNav(List.unmodifiable(ids), index));
}

class ProfilePager extends StatefulWidget {
  final ProfileNav nav;
  const ProfilePager({super.key, required this.nav});

  @override
  State<ProfilePager> createState() => _ProfilePagerState();
}

class _ProfilePagerState extends State<ProfilePager> {
  late final PageController _pages = PageController(initialPage: widget.nav.index);
  double _overscroll = 0;
  bool _moving = false;
  final _visited = <String>{};

  @override
  void initState() {
    super.initState();
    _visit(widget.nav.index);
  }

  /// Pages are loaded ahead without counting as a visit; landing on one records it.
  void _visit(int i) {
    final id = widget.nav.ids[i];
    if (_visited.add(id)) MemberApi.instance.profileDetail(id).ignore();
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// A swipe past the first or last photo carries on to the previous or next profile.
  bool _onOverscroll(OverscrollNotification n) {
    if (n.depth == 0 || n.metrics.axis != Axis.horizontal || n.dragDetails == null) return false;
    _overscroll += n.overscroll;
    if (_moving || _overscroll.abs() < 36) return false;
    final forward = _overscroll > 0;
    _overscroll = 0;
    _moving = true;
    final f = forward
        ? _pages.nextPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut)
        : _pages.previousPage(duration: const Duration(milliseconds: 280), curve: Curves.easeOut);
    f.whenComplete(() => _moving = false);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final ids = widget.nav.ids;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is OverscrollNotification) return _onOverscroll(n);
        if (n is ScrollEndNotification && n.depth > 0) _overscroll = 0;
        return false;
      },
      child: PageView.builder(
        controller: _pages,
        itemCount: ids.length,
        // builds the next and previous profile too, so a swipe lands on a loaded page
        allowImplicitScrolling: true,
        onPageChanged: _visit,
        itemBuilder: (context, i) => ProfileScreen(key: ValueKey(ids[i]), id: ids[i], inPager: true),
      ),
    );
  }
}
