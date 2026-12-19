import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/api_config.dart';
import '../../models/member_card.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../verification/gold_badge_icon.dart';
import '../../theme/js.dart';
import '../widgets/member_actions.dart';
import '../widgets/member_header.dart';
import '../widgets/vibes.dart';

/// Another member's profile: big photo, section tabs that jump down the page, and the action bar.
class ProfileScreen extends StatefulWidget {
  final String id;

  /// The member's own profile as others see it: no action bar, no visit.
  final bool ownPreview;

  /// Loaded inside a pager: fetched without recording a visit; the pager records it.
  final bool inPager;
  const ProfileScreen({super.key, required this.id, this.ownPreview = false, this.inPager = false});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _Section {
  final String title;
  final GlobalKey key = GlobalKey();
  _Section(this.title);
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _api = MemberApi.instance;
  final _scroll = ScrollController();
  Map<String, dynamic>? _d;
  String? _error;
  bool _busy = false;
  late List<_Section> _sections;
  int _activeTab = 0;

  Map<String, dynamic> _m(String key) => (_d?[key] as Map?)?.cast<String, dynamic>() ?? const {};
  Map<String, dynamic> get misc => _m('miscellaneous');

  /// The flags of the cards, so the shared actions can be used
  late MemberCard _card;

  @override
  void initState() {
    super.initState();
    _load();
    _scroll.addListener(_syncTab);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Map<String, dynamic>? _kundli;

  Future<void> _loadKundli() async {
    try {
      final k = await _api.kundliMatch(widget.id);
      if (mounted) setState(() => _kundli = k);
    } catch (_) {
      if (mounted) setState(() => _kundli = const {'available': false, 'missing': 'them'});
    }
  }

  Future<void> _load() async {
    if (!widget.ownPreview) _loadKundli();
    try {
      final d = await _api.profileDetail(widget.id, preview: widget.ownPreview || widget.inPager);
      if (!mounted) return;
      final misc = (d['miscellaneous'] as Map?)?.cast<String, dynamic>() ?? const {};
      final critical = (d['critical'] as Map?)?.cast<String, dynamic>() ?? const {};
      final parts = '${critical['dob'] ?? ''}'.split('/');
      setState(() {
        _d = d;
        _card = MemberCard.fromJson({
          ...misc,
          'clientID': widget.id,
          'dob': parts.length == 3 ? '${parts[2]}-${parts[1]}-${parts[0]}' : null,
          'gender': misc['gender'] == 'Female' ? 'F' : 'M',
        });
        _sections = [
          _Section('About'),
          if (_photos.length > 1) _Section('Photos'),
          _Section('Career'),
          _Section('Education'),
          _Section('Family'),
          _Section('Horoscope'),
          _Section('Lifestyle'),
          _Section('Looking For'),
        ];
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  List<String> get _photos {
    final pics = [...((misc['profilePic'] as List?) ?? const []).whereType<Map>()]
      ..sort((a, b) => (b['primary'] == true ? 1 : 0) - (a['primary'] == true ? 1 : 0));
    if (misc['photosHidden'] == true) return const [];
    return [for (final p in pics) ApiConfig.buildImageUrl(widget.id, '${p['id']}')];
  }

  void _syncTab() {
    var active = 0;
    for (var i = 0; i < _sections.length; i++) {
      final ctx = _sections[i].key.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.attached) continue;
      if (box.localToGlobal(Offset.zero).dy < 220) active = i;
    }
    if (active != _activeTab) setState(() => _activeTab = active);
  }

  void _jump(int i) {
    final ctx = _sections[i].key.currentContext;
    if (ctx != null) {
      Scrollable.ensureVisible(ctx,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.explicit,
          alignment: 0.0);
    }
  }

  Future<void> _act(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    await action();
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    if (_d == null) return _skeleton();
    final mq = MediaQuery.of(context);
    final h = mq.size.height;
    return Scaffold(
      backgroundColor: const Color(0xFFFAFAFA),
      body: Stack(children: [
        CustomScrollView(controller: _scroll, slivers: [
          SliverAppBar(
            // The rounded sheet with the section names starts at 52% of the screen.
            expandedHeight: h * 0.52 + _lip - mq.padding.top,
            pinned: true,
            backgroundColor: Colors.white,
            surfaceTintColor: Colors.white,
            leading: _circle(Icons.arrow_back, () => context.pop()),
            actions: [
              if (misc['albumLocked'] == true)
                // Album privacy: only the main photo is shown; the pill says how many there are and why.
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _pill(
                      Icons.lock_outline,
                      '${misc['photoCount'] ?? _photos.length}',
                      () => jsToast(
                          context, '${misc['albumReason'] ?? 'This member shows all photos to some members only'}')),
                )
              else if (_photos.length > 1)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _pill(Icons.photo_library_outlined, '${_photos.length}', () => _gallery(0)),
                ),
              if (!widget.ownPreview) _circle(Icons.more_vert, _more),
              const SizedBox(width: 8),
            ],
            flexibleSpace: FlexibleSpaceBar(
              collapseMode: CollapseMode.parallax,
              background: _header(),
            ),
          ),
          SliverPersistentHeader(pinned: true, delegate: _TabsHeader(this)),
          SliverToBoxAdapter(child: _body()),
          const SliverToBoxAdapter(child: SizedBox(height: 130)),
        ]),
        if (widget.ownPreview)
          Positioned(
            left: 14,
            right: 14,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(color: Js.darkBar, borderRadius: BorderRadius.circular(14)),
                child: const Row(children: [
                  Icon(Icons.visibility_outlined, color: Colors.white, size: 20),
                  SizedBox(width: 10),
                  Expanded(
                      child: Text('This is how other members see your profile',
                          style: TextStyle(color: Colors.white, fontSize: 14))),
                ]),
              ),
            ),
          )
        else
          Positioned(left: 14, right: 14, bottom: 16, child: SafeArea(top: false, child: _actionBar())),
      ]),
    );
  }

  Widget _circle(IconData icon, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.all(6),
        child: Material(
          color: Colors.black38,
          shape: const CircleBorder(),
          child: IconButton(icon: Icon(icon, color: Colors.white), onPressed: onTap),
        ),
      );

  Widget _pill(IconData icon, String text, VoidCallback onTap) => Material(
        color: Colors.black38,
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            child: Row(children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 6),
              Text(text, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
            ]),
          ),
        ),
      );

  Widget _header() {
    final photos = _photos;
    final about = _m('about');
    final age = _card.age;
    return Stack(fit: StackFit.expand, children: [
      if (photos.isEmpty)
        Container(
          color: const Color(0xFF3A3D46),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.person, size: 140, color: Colors.white.withValues(alpha: 0.2)),
            if (misc['photosHidden'] == true || ((misc['profilePic'] as List?) ?? const []).isEmpty)
              OutlinedButton(
                onPressed: misc['photoRequested'] == true
                    ? null
                    : () => _act(() async {
                          final ok = await MemberActions.requestPhoto(context, widget.id);
                          if (ok) misc['photoRequested'] = true;
                          return ok;
                        }),
                style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.white, side: const BorderSide(color: Colors.white70)),
                child: Text(misc['photoRequested'] == true
                    ? 'Photo requested'
                    : misc['photosHidden'] == true
                        ? 'Photos are private · Request'
                        : 'Request photo'),
              ),
          ]),
        )
      else
        GestureDetector(
          onTap: () => _gallery(0),
          child: CachedNetworkImage(
              imageUrl: photos.first,
              fit: BoxFit.cover,
              alignment: const Alignment(0, -0.4),
              fadeInDuration: const Duration(milliseconds: 150)),
        ),
      const IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: [0, 0.2, 0.55, 1],
              colors: [Color(0x55000000), Color(0x00000000), Color(0x00000000), Color(0xE6000000)],
            ),
          ),
        ),
      ),
      Positioned(
        left: 0,
        right: 0,
        bottom: 0,
        child: IgnorePointer(
          ignoring: false,
          child: Column(children: [
            if (_badge != null) ...[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(color: _badge!.$2, borderRadius: BorderRadius.circular(4)),
                child: Text(_badge!.$1,
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(height: 4),
            ],
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Flexible(
                child: Text('${misc['displayName'] ?? ''}${age == null ? '' : ', $age'}',
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700),
                    overflow: TextOverflow.ellipsis),
              ),
              if (misc['isVerified'] == true) ...[
                const SizedBox(width: 6),
                const Icon(Icons.verified, color: Color(0xFF4FA3F7), size: 24),
              ],
              if (misc['goldBadge'] == true) ...[
                const SizedBox(width: 6),
                const GoldBadgeIcon(size: 25),
              ],
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
              if (_d?['matchPercentage'] != null && !widget.ownPreview) _tag('${_d!['matchPercentage']}% match'),
              GestureDetector(
                onTap: () {
                  Clipboard.setData(ClipboardData(text: 'ABH-${misc['heartsId']}'));
                  jsToast(context, 'Profile ID copied');
                },
                child: _tag('ID - ABH-${misc['heartsId']}', icon: Icons.copy),
              ),
            ]),
            const SizedBox(height: 12),
            if (about['managedBy'] != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                color: Colors.white12,
                child: Text('Profile managed by ${about['managedBy']}',
                    style: const TextStyle(color: Colors.white, fontStyle: FontStyle.italic, fontSize: 14)),
              ),
            // the top of the rounded sheet, drawn over the photo
            Container(
              height: _lip,
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  Widget _tag(String text, {IconData? icon}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.black26,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.white38, width: 0.8),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(text, style: const TextStyle(color: Colors.white, fontSize: 12)),
          if (icon != null) ...[const SizedBox(width: 4), Icon(icon, size: 12, color: Colors.white)],
        ]),
      );

  static const double _lip = 18;

  /// The badge over the name: the member's plan, or Spotlight while it is on.
  (String, Color)? get _badge {
    final plan = '${misc['planName'] ?? misc['membership'] ?? ''}'.trim();
    if (misc['isSpotlight'] == true) return ('Spotlight', const Color(0xFFE0782E));
    if (plan.isNotEmpty && plan.toLowerCase() != 'free') return (plan, Js.red);
    if (misc['goldBadge'] == true) return ('Gold', const Color(0xFFC9962B));
    return null;
  }

  /// Shown while the profile loads, so a swipe lands on the same layout instead of a blank page.
  Widget _skeleton() {
    final h = MediaQuery.of(context).size.height;
    Widget bar(double w, double hh) => Container(
        width: w,
        height: hh,
        decoration: BoxDecoration(color: const Color(0xFFE9EAED), borderRadius: BorderRadius.circular(6)));
    return Scaffold(
      backgroundColor: const Color(0xFF15171C),
      body: Stack(children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFF262A33), Color(0xFF0E0F12)]),
            ),
          ),
        ),
        SafeArea(child: Align(alignment: Alignment.topLeft, child: _circle(Icons.arrow_back, () => context.pop()))),
        Positioned(
          top: h * 0.52,
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            decoration: const BoxDecoration(
                color: Color(0xFFFAFAFA), borderRadius: BorderRadius.vertical(top: Radius.circular(18))),
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),
            child: _error != null
                ? Text(_error!, textAlign: TextAlign.center, style: Js.body)
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      bar(70, 16),
                      const SizedBox(width: 20),
                      bar(60, 16),
                      const SizedBox(width: 20),
                      bar(80, 16)
                    ]),
                    const SizedBox(height: 30),
                    bar(double.infinity, 18),
                    const SizedBox(height: 10),
                    bar(220, 18),
                    const SizedBox(height: 26),
                    for (var i = 0; i < 3; i++) ...[bar(i.isEven ? 240 : 190, 14), const SizedBox(height: 16)],
                  ]),
          ),
        ),
      ]),
    );
  }

  Widget _body() {
    final basic = _m('basic');
    final critical = _m('critical');
    final about = _m('about');
    final career = _m('career');
    final edu = _m('education');
    final fam = _m('family');
    final kundali = _m('kundali');
    final life = _m('lifeStyleData');
    final her = context.read<MemberProvider>().theirPronoun;
    final she = context.read<MemberProvider>().theyWord;
    String? v(dynamic x) {
      final s = x?.toString().trim();
      return s == null || s.isEmpty || s == 'null' || s == 'NA' ? null : s;
    }

    final siblings = [
      if (v(fam['brothers']) != null && fam['brothers'] != '0')
        '${fam['brothers']} brother${fam['brothers'] == '1' ? '' : 's'}${v(fam['marriedBrothers']) != null && fam['marriedBrothers'] != '0' ? ' (${fam['marriedBrothers']} married)' : ''}',
      if (v(fam['sisters']) != null && fam['sisters'] != '0')
        '${fam['sisters']} sister${fam['sisters'] == '1' ? '' : 's'}${v(fam['marriedSisters']) != null && fam['marriedSisters'] != '0' ? ' (${fam['marriedSisters']} married)' : ''}',
    ].join(', ');

    GlobalKey k(String title) => _sections.firstWhere((x) => x.title == title).key;

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _section(k('About'), null, [
        if (v(about['description']) != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Text('"${about['description']}"',
                style: const TextStyle(fontSize: 17, fontStyle: FontStyle.italic, color: Js.ink, height: 1.4)),
          ),
        _row(Icons.straighten, v(basic['height']) == null ? null : 'Height ${basic['height']}'),
        _row(
            Icons.location_on_outlined,
            [v(basic['city']), v(basic['state']), v(basic['country'])].whereType<String>().isEmpty
                ? null
                : 'Lives in ${[v(basic['city']), v(basic['state'])].whereType<String>().join(', ')}'),
        _row(Icons.favorite_border, v(critical['maritalStatus'])),
        _row(Icons.temple_hindu_outlined, [v(basic['religion']), v(basic['cast'])].whereType<String>().join(' - ')),
        _row(Icons.translate, v(basic['motherTongue']) == null ? null : 'Mother tongue is ${basic['motherTongue']}'),
        _row(Icons.cake_outlined, v(critical['dob']) == null ? null : 'Born on ${critical['dob']}'),
        _row(Icons.public, v(basic['residentialStatus'])),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final t in [
            if (v(about['bodyType']) != null) '${about['bodyType']} body',
            if (v(about['disability']) != null && about['disability'] != 'None') 'Disability: ${about['disability']}',
            if (v(life['dietaryHabits']) != null) '${life['dietaryHabits']}',
            if (v(career['interestedInSettlingAbroad']) == 'No') 'Interested in\nsettling in India',
            if (v(fam['livingWithParents']) == 'Yes') 'Living\nwith parents',
            if (v(life['openToPets']) != null) life['openToPets'] == 'Yes' ? 'Open to pets' : 'Not open\nto pets',
          ])
            _soft(t),
        ]),
        for (final p in (life['prompts'] as List?)?.whereType<Map>() ?? const <Map>[])
          if (v(p['a']) != null) _promptQuote(v(p['question']) ?? '', p['a'].toString()),
      ]),
      if (_photos.length > 1)
        _section(k('Photos'), 'Photos', [
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            children: [
              for (var i = 0; i < _photos.length; i++)
                GestureDetector(
                  onTap: () => _gallery(i),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: CachedNetworkImage(imageUrl: _photos[i].replaceAll('w=960', 'w=480'), fit: BoxFit.cover),
                  ),
                ),
            ],
          ),
        ]),
      _section(k('Career'), 'Career', [
        if (v(career['aboutMyCareer']) != null) _para(career['aboutMyCareer']),
        _row(Icons.work_outline, v(career['occupation']),
            sub: [v(career['organisationName']), v(career['employed_in'])].whereType<String>().join(' | ')),
        _row(Icons.currency_rupee, v(career['income']) == null ? null : 'Earns ${career['income']} per annum'),
        // Only there when the contact details are open to the viewer (or on one's own profile).
        _row(Icons.link, v(career['linkedInUrl'])?.replaceFirst(RegExp(r'^https?://(www\.)?'), ''), sub: 'LinkedIn'),
        _row(
            Icons.flight_takeoff,
            v(career['interestedInSettlingAbroad']) == null
                ? null
                : 'Settling abroad: ${career['interestedInSettlingAbroad']}'),
      ]),
      _section(k('Education'), 'Education', [
        if (v(edu['aboutEducation']) != null) _para(edu['aboutEducation']),
        _row(Icons.school_outlined, v(edu['qualification'])),
        _row(Icons.account_balance_outlined, v(edu['school'])),
      ]),
      _section(k('Family'), 'Family', [
        if (v(fam['aboutMyFamily']) != null) _para(fam['aboutMyFamily']),
        _row(
            Icons.home_outlined, v(fam['familyBasedOutOf']) == null ? null : 'Based out of ${fam['familyBasedOutOf']}'),
        _row(Icons.home_work_outlined,
            v(fam['familyOriginallyFrom']) == null ? null : 'Originally from ${fam['familyOriginallyFrom']}'),
        _row(Icons.account_balance_wallet_outlined,
            v(fam['familyIncome']) == null ? null : 'Household income - ${fam['familyIncome']}'),
        _row(Icons.groups_outlined,
            [v(fam['familyType']), v(fam['familyValues']), v(fam['familyStatus'])].whereType<String>().join(' · ')),
        _row(Icons.man_outlined, v(fam['fatherOccupation']) == null ? null : 'Father - ${fam['fatherOccupation']}'),
        _row(Icons.woman_outlined, v(fam['motherOccupation']) == null ? null : 'Mother - ${fam['motherOccupation']}'),
        _row(Icons.people_outline, siblings.isEmpty ? null : siblings),
        _row(Icons.account_tree_outlined, v(fam['gothra']) == null ? null : 'Gothra - ${fam['gothra']}'),
      ]),
      _contactCard(),
      _section(k('Horoscope'), 'Horoscope', [
        _kundliCard(),
        _row(Icons.brightness_3_outlined, v(kundali['manglik'])),
        _row(
            Icons.push_pin_outlined,
            switch (v(kundali['horoscopeMatch'])) {
              'must' => 'Horoscope match is must',
              'not_necessary' => 'Horoscope match is not necessary',
              _ => null,
            }),
        _row(
            Icons.auto_awesome_outlined,
            [
              if (v(kundali['rashi']) != null) 'Rashi - ${kundali['rashi']}',
              if (v(kundali['nakshatra']) != null) 'Nakshatra - ${kundali['nakshatra']}',
            ].join(', ')),
        _row(
            Icons.schedule,
            [
              if (v(critical['dob']) != null) 'Born ${critical['dob']}',
              if (v(kundali['tob']) != null) 'at ${kundali['tob']}',
              if (v(kundali['city']) != null) 'in ${kundali['city']}',
            ].join(' ')),
      ]),
      _section(k('Lifestyle'), 'Lifestyle & Interests', [
        if (vibesFrom(life['vibes']).isNotEmpty) ...[
          Wrap(spacing: 8, runSpacing: 10, children: [for (final vb in vibesFrom(life['vibes'])) VibeChip(vb)]),
          const SizedBox(height: 16),
        ],
        _row(
            Icons.restaurant_outlined,
            [
              if (v(life['dietaryHabits']) != null) '${life['dietaryHabits']}',
              if (v(life['drinkingHabits']) != null) 'Drinks: ${life['drinkingHabits']}',
              if (v(life['smokingHabits']) != null) 'Smokes: ${life['smokingHabits']}',
            ].join(' · ')),
        _row(Icons.translate, v(life['languages']) == null ? null : 'Speaks ${life['languages']}'),
        _row(
            Icons.house_outlined,
            [
              if (life['ownAHouse'] == 'Yes') 'Owns a house',
              if (life['ownACar'] == 'Yes') 'Owns a car',
            ].join(' · ')),
        const SizedBox(height: 4),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final key in ['hobbies', 'interest', 'favMusic', 'books', 'sports', 'cuisine', 'dress'])
            for (final t in (v(life[key]) ?? '').split(',').map((e) => e.trim()).where((e) => e.isNotEmpty))
              JsChip(t, dense: true),
        ]),
        if (((_d?['inCommon'] as List?) ?? const []).isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('You both like', style: Js.h3.copyWith(color: Js.green)),
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final t in _d!['inCommon'] as List) JsChip('$t', dense: true, selected: true),
          ]),
        ],
      ]),
      _lookingFor(k('Looking For'), her, she),
    ]);
  }

  /// Guna score with them, and the way into the full Kundli Milan report.
  Widget _kundliCard() {
    final k = _kundli;
    final name = _card.displayName;
    void open() => context.push('/kundli-milan/${widget.id}?name=${Uri.encodeComponent(name)}');
    final available = k?['available'] == true;
    final score = (k?['score'] as num?)?.toDouble();
    final level = (k?['verdict'] as Map?)?['level'];
    final color = switch (level) {
      'excellent' || 'good' => Js.green,
      'average' => Js.orange,
      _ => Js.red,
    };
    final String title;
    final String sub;
    final String button;
    if (k == null) {
      title = 'Kundli Milan';
      sub = 'Checking your kundli match...';
      button = 'Check Kundli Milan';
    } else if (available) {
      final n = score == null ? '-' : (score == score.roundToDouble() ? '${score.toInt()}' : '$score');
      title = '$n/36 Gunas match';
      sub = 'Based on both of your birth details';
      button = 'View Kundli Milan';
    } else if (k['missing'] == 'you') {
      title = 'Kundli Milan';
      sub = 'Create your horoscope to see how well your kundlis match';
      button = 'Create Horoscope';
    } else {
      title = 'Kundli Milan';
      sub = '${name.isEmpty ? 'They have' : '$name has'} not added birth details yet';
      button = 'Request Horoscope';
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(color: Js.lavender, borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Icon(Icons.auto_awesome, color: available ? color : Js.purple, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Js.h3.copyWith(color: available ? color : Js.ink)),
            const SizedBox(height: 2),
            Text(sub, style: const TextStyle(fontSize: 13, color: Js.muted)),
          ]),
        ),
        TextButton(
          onPressed: k == null
              ? null
              : () async {
                  if (!available && k['missing'] == 'you') {
                    await context.push('/edit-horoscope?for=kundli');
                    _loadKundli();
                  } else {
                    open();
                  }
                },
          child: Text(button, style: Js.link),
        ),
      ]),
    );
  }

  /// One answered prompt, as a quote card in About.
  Widget _promptQuote(String question, String answer) => Container(
        width: double.infinity,
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        decoration: BoxDecoration(color: Js.redSoft, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.format_quote_rounded, color: Js.red, size: 26),
          Text(question, style: const TextStyle(fontSize: 13, color: Js.muted)),
          const SizedBox(height: 4),
          Text(answer, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.ink, height: 1.35)),
        ]),
      );

  Widget _section(Key key, String? title, List<Widget> children) {
    final shown = children.where((w) => w is! SizedBox || w.height != 0).toList();
    return Container(
      key: key,
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 14),
      decoration: Js.card(radius: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null) ...[Text(title, style: Js.h2), const SizedBox(height: 12)],
        ...shown,
      ]),
    );
  }

  Widget _para(dynamic text) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text('$text', style: Js.body),
      );

  Widget _row(IconData icon, String? text, {String? sub}) {
    if (text == null || text.trim().isEmpty) return const SizedBox(height: 0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(icon, size: 24, color: Js.text),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(text, style: const TextStyle(fontSize: 16, color: Js.ink)),
            if (sub != null && sub.isNotEmpty)
              Padding(padding: const EdgeInsets.only(top: 2), child: Text(sub, style: Js.small)),
          ]),
        ),
      ]),
    );
  }

  Widget _soft(String t) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(color: Js.greyBg, borderRadius: BorderRadius.circular(12)),
        child: Text(t, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13.5, color: Js.text)),
      );

  Widget _contactCard() {
    final c = _m('contact');
    final open = misc['isUnlocked'] == true || misc['contactSharedWithMe'] == true;
    final phone = '${c['phoneNumber'] ?? ''}';
    final email = '${c['email'] ?? ''}';
    return Container(
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: open ? Colors.white : const Color(0xFFFFF7EE),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: open ? Js.line : const Color(0xFFF6D9B5)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Icon(Icons.contact_phone_outlined, color: Js.orange),
          const SizedBox(width: 10),
          const Expanded(child: Text('Contact details', style: Js.h2)),
          if (!open) const Icon(Icons.lock_outline, color: Js.muted, size: 20),
        ]),
        const SizedBox(height: 12),
        if (open) ...[
          if (phone.isNotEmpty)
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.call, color: Js.green),
                title: Text(phone, style: Js.h3),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => launchUrl(Uri.parse('tel:$phone')),
              ),
            ),
          if (email.isNotEmpty)
            Material(
              type: MaterialType.transparency,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.mail_outline, color: Js.purple),
                title: Text(email, style: Js.h3),
                onTap: () => launchUrl(Uri.parse('mailto:$email')),
              ),
            ),
          if (misc['phoneHidden'] == true)
            const Padding(
              padding: EdgeInsets.only(bottom: 6),
              child: Text('This member has chosen not to show their phone number.', style: Js.small),
            ),
          if (misc['contactSharedWithMe'] == true) const Text('Shared with you by the member', style: Js.small),
        ] else ...[
          Text('${misc['displayName']}\'s phone number and email are hidden.', style: Js.body),
          const SizedBox(height: 12),
          JsButton('View contact', onPressed: _unlock),
        ],
        if (misc['canShareContact'] == true) ...[
          const Divider(height: 26),
          Row(children: [
            const Expanded(
              child: Text('Share my phone number with this member', style: TextStyle(fontSize: 15, color: Js.ink)),
            ),
            Switch(
              value: misc['contactSharedByMe'] == true,
              activeTrackColor: Js.red,
              onChanged: (on) async {
                try {
                  await _api.shareContact(widget.id, on);
                  setState(() => misc['contactSharedByMe'] = on);
                  if (mounted) jsToast(context, on ? 'Your phone number is shared' : 'You stopped sharing');
                } on ApiException catch (e) {
                  if (!mounted) return;
                  final d = e.details;
                  d is Map && d['upgradeRequired'] == true
                      ? MemberActions.showUpgrade(context, '${d['msg']}')
                      : jsToast(context, e.message);
                }
              },
            ),
          ]),
        ],
      ]),
    );
  }

  Future<void> _unlock() async {
    final member = context.read<MemberProvider>();
    await member.refreshPlan();
    if (!mounted) return;
    final b = member.plan?.benefit('contactViews');
    if (b == null || (b.remaining ?? 0) <= 0) {
      await MemberActions.showUpgrade(context,
          b == null ? 'Viewing contact details is part of a paid plan.' : 'You have used all your contact views.');
      return;
    }
    final yes = await MemberActions.confirmSpend(context,
        title: 'View contact details?',
        text: 'See the phone number and email of ${misc['displayName']}.',
        left: '${b.remaining} of ${b.total} contact views left');
    if (yes != true || !mounted) return;
    try {
      await _api.unlockContact(widget.id);
      await _load();
      member.refreshPlan();
    } on ApiException catch (e) {
      if (!mounted) return;
      final d = e.details;
      d is Map && (d['redirectToMembership'] == true || d['upgradeRequired'] == true)
          ? MemberActions.showUpgrade(context, '${d['msg']}')
          : jsToast(context, e.message);
    }
  }

  Widget _lookingFor(Key key, String her, String she) {
    final rows = [
      for (final r in (_d?['lookingFor'] as List?) ?? const [])
        if (r is Map) r
    ];
    final fallback = rows.isEmpty;
    final list = fallback
        ? [
            for (final r in (_d?['matchData'] as List?) ?? const [])
              if (r is Map) r
          ]
        : rows;
    final matched = list.where((r) => r['isMatched'] == true).length;
    final me = context.read<MemberProvider>();
    final photos = _photos;
    return Container(
      key: key,
      margin: const EdgeInsets.fromLTRB(14, 12, 14, 0),
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 10),
      decoration: Js.card(radius: 18),
      child: Column(children: [
        SizedBox(
          width: 130,
          height: 72,
          child: Stack(children: [
            Positioned(
              left: 8,
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                child: MemberAvatar(
                    url: photos.isEmpty ? null : photos.first.replaceAll('w=960', 'w=160'),
                    size: 66,
                    name: '${misc['displayName']}'),
              ),
            ),
            Positioned(
              right: 8,
              child: Container(
                decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                child: MemberAvatar(url: me.photoUrl(), size: 66, name: me.name),
              ),
            ),
          ]),
        ),
        const SizedBox(height: 12),
        Text(fallback ? 'How you match' : 'Who is $she looking for...', style: Js.h2.copyWith(fontSize: 21)),
        const SizedBox(height: 4),
        if (list.isNotEmpty)
          Text(
              fallback
                  ? 'You match $matched/${list.length} points'
                  : 'You meet $matched/${list.length} of $her preferences',
              style: Js.body),
        const SizedBox(height: 14),
        if (!fallback)
          Row(children: [
            Expanded(child: Text('${her[0].toUpperCase()}${her.substring(1)} Preferences', style: Js.small)),
            const Text('You Match', style: Js.small),
          ]),
        const SizedBox(height: 6),
        for (final r in list)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${r['label']}',
                      style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: Js.ink)),
                  const SizedBox(height: 2),
                  Text('${r['value'] ?? ''}', style: Js.body.copyWith(fontSize: 14.5, color: Js.muted)),
                ]),
              ),
              Icon(r['isMatched'] == true ? Icons.check : Icons.remove,
                  color: r['isMatched'] == true ? Js.green : Js.muted, size: 24),
            ]),
          ),
        if (list.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Text('No preferences shared yet', style: Js.small)),
      ]),
    );
  }

  Widget _actionBar() {
    final c = _card;
    Widget b(IconData icon, String label, VoidCallback? onTap, {Color? color, Color iconColor = Colors.white}) =>
        Expanded(
          child: InkWell(
            onTap: _busy ? null : onTap,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(color: color ?? const Color(0xFF3A3C42), shape: BoxShape.circle),
                child: Icon(icon, color: iconColor, size: 24),
              ),
              const SizedBox(height: 5),
              Text(label, style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w600)),
            ]),
          ),
        );
    final List<Widget> items;
    if (c.hasPendingInterestFromThem) {
      items = [
        b(Icons.close, 'Decline', () => _act(() => MemberActions.answer(context, c, accept: false))),
        b(Icons.check, 'Accept', () => _act(() => MemberActions.answer(context, c, accept: true)), color: Js.green),
        b(c.isShortlisted ? Icons.star : Icons.star_border, 'Shortlist',
            () => _act(() => MemberActions.toggleShortlist(context, c)),
            iconColor: c.isShortlisted ? Js.gold : Colors.white),
        b(Icons.chat_bubble_outline, 'Chat', () => MemberActions.chat(context, widget.id, c.displayName)),
      ];
    } else {
      final sent = c.sentInterest == 'new';
      items = [
        if (c.isConnected)
          b(Icons.how_to_reg, 'Connected', null, color: Js.green)
        else if (sent)
          b(Icons.done, c.isSuperSent ? 'Super Sent' : 'Sent',
              () => _act(() => MemberActions.cancelInterest(context, c)))
        else
          b(Icons.forward_to_inbox_outlined, 'Interest', () => _act(() => MemberActions.sendInterest(context, c)),
              color: Js.red),
        if (!c.isConnected && !sent)
          b(Icons.volunteer_activism_outlined, 'Super Interest',
              () => _act(() => MemberActions.sendSuperInterest(context, c))),
        b(c.isShortlisted ? Icons.star : Icons.star_border, 'Shortlist',
            () => _act(() => MemberActions.toggleShortlist(context, c)),
            iconColor: c.isShortlisted ? Js.gold : Colors.white),
        b(Icons.chat_bubble_outline, 'Chat', () => MemberActions.chat(context, widget.id, c.displayName),
            color: c.isConnected ? Js.green : null),
      ];
    }
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
      decoration: BoxDecoration(color: Js.darkBar, borderRadius: BorderRadius.circular(22)),
      child: Row(children: items),
    );
  }

  void _more() {
    final name = '${misc['displayName']}';
    final blocked = misc['isBlocked'] == true;
    Widget item(IconData icon, String title, String text, VoidCallback onTap) => ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 4),
          leading: Icon(icon, color: Js.ink),
          title: Text(title, style: Js.h3),
          subtitle: Text(text, style: Js.small),
          onTap: onTap,
        );
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          item(Icons.visibility_off_outlined, 'Ignore Profile', 'Do not show this profile in your matches again',
              () async {
            Navigator.pop(sheet);
            if (await MemberActions.ignore(context, _card) && mounted) context.pop();
          }),
          item(
              blocked ? Icons.lock_open : Icons.block,
              blocked ? 'Unblock Profile' : 'Block Profile',
              blocked
                  ? 'Let them see your profile and message you again'
                  : "Hide this profile permanently from your view; they won't be able to see you", () async {
            Navigator.pop(sheet);
            final ok = blocked
                ? await MemberActions.block(context, widget.id, name, false)
                : await MemberActions.blockWithConfirm(context, widget.id, name);
            if (ok && mounted) setState(() => misc['isBlocked'] = !blocked);
          }),
          item(Icons.flag_outlined, 'Report Profile', 'Tell our team about a fake, abusive or inappropriate profile',
              () async {
            Navigator.pop(sheet);
            final r = await MemberActions.report(context, widget.id, name, canBlock: !blocked);
            if (r == ReportOutcome.blocked && mounted) setState(() => misc['isBlocked'] = true);
          }),
          item(Icons.history, 'Chat History', 'View previous chats exchanged with this profile', () {
            Navigator.pop(sheet);
            context.push('/chat/${widget.id}?name=${Uri.encodeComponent(name)}');
          }),
          const SizedBox(height: 10),
        ]),
      ),
    );
  }

  void _gallery(int start) {
    final photos = _photos;
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
        body: PageView.builder(
          controller: PageController(initialPage: start),
          itemCount: photos.length,
          itemBuilder: (_, i) => InteractiveViewer(child: Center(child: CachedNetworkImage(imageUrl: photos[i]))),
        ),
      ),
    ));
  }
}

/// The section names under the photo; they stay at the top while scrolling.
class _TabsHeader extends SliverPersistentHeaderDelegate {
  final _ProfileScreenState state;
  _TabsHeader(this.state);

  @override
  double get minExtent => 48;
  @override
  double get maxExtent => 48;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(bottom: BorderSide(color: Js.line)),
      ),
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        children: [
          for (var i = 0; i < state._sections.length; i++)
            InkWell(
              onTap: () => state._jump(i),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  border: Border(
                      bottom: BorderSide(color: i == state._activeTab ? Js.ink : Colors.transparent, width: 2.5)),
                ),
                child: Text(state._sections[i].title,
                    style: TextStyle(
                        fontSize: 15,
                        color: i == state._activeTab ? Js.ink : Js.muted,
                        fontWeight: i == state._activeTab ? FontWeight.w600 : FontWeight.w400)),
              ),
            ),
        ],
      ),
    );
  }

  @override
  bool shouldRebuild(covariant _TabsHeader old) => true;
}
