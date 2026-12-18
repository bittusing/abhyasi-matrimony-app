import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../theme/js.dart';
import 'biodata_service.dart';

/// The member's own id, from the member area or from the login.
String? myMemberId(BuildContext context) => context.read<MemberProvider>().id ?? context.read<AuthProvider>().user?.id;

/// "Your biodata is ready!": what goes in it, the template, download and share.
class BiodataScreen extends StatefulWidget {
  /// Opens the photo page. The biodata is made again when it returns.
  final Future<void> Function(BuildContext context)? onChangePhoto;

  /// Opens Edit Profile. When null, the screen closes, which goes back to Edit Profile.
  final Future<void> Function(BuildContext context)? onEditProfile;

  /// The member's own profile (getDetailView1) when already loaded; otherwise the screen loads it.
  final Map<String, dynamic>? profile;

  const BiodataScreen({super.key, this.onChangePhoto, this.onEditProfile, this.profile});

  @override
  State<BiodataScreen> createState() => _BiodataScreenState();
}

class _BiodataScreenState extends State<BiodataScreen> {
  final _service = BiodataService.instance;
  Map<String, dynamic>? _profile;
  BiodataTemplate _template = BiodataTemplate.classic;
  final Map<BiodataTemplate, Biodata> _made = {};
  bool _loading = true;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    if (widget.profile == null) {
      _load();
    } else {
      _profile = widget.profile;
      _loading = false;
      _service.savedTemplate().then((t) {
        if (mounted) setState(() => _template = t);
      });
    }
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final id = myMemberId(context);
      if (id == null) throw ApiException('Please log in again.');
      final results = await Future.wait([_service.savedTemplate(), _service.loadProfile(id)]);
      if (!mounted) return;
      setState(() {
        _template = results[0] as BiodataTemplate;
        _profile = results[1] as Map<String, dynamic>;
        _made.clear();
      });
    } catch (e) {
      if (mounted) jsToast(context, _message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _message(Object e) => e is ApiException ? e.message : 'Your profile could not be loaded. Please try again.';

  Future<Biodata?> _biodata() async {
    final profile = _profile;
    if (profile == null) {
      jsToast(context, 'Your profile could not be loaded. Please try again.');
      return null;
    }
    return _made[_template] ??= await _service.build(profile, _template);
  }

  Future<void> _run(Future<void> Function(Biodata biodata) action) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final biodata = await _biodata();
      if (biodata != null) await action(biodata);
    } catch (e) {
      if (mounted) jsToast(context, 'Could not make your biodata. Please try again.');
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _download() => _run((b) async {
        await _service.save(b);
        if (mounted) jsToast(context, 'Saved ${b.fileName}');
        await _service.share(b);
      });

  Future<void> _share() => _run(_service.share);

  void _pick(BiodataTemplate t) {
    setState(() => _template = t);
    _service.saveTemplate(t);
  }

  Future<void> _then(Future<void> Function(BuildContext)? open) async {
    if (open == null) {
      Navigator.of(context).pop();
      return;
    }
    await open(context);
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final hasPhoto = _profile != null && _service.mainPhoto(_profile!) != null;
    return Scaffold(
      backgroundColor: Colors.white,
      body: Column(children: [
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            _Header(onBack: () => Navigator.of(context).maybePop()),
            const SizedBox(height: 26),
            const Center(
              child: Text("You've already added the following, edit if required",
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 15.5, color: Js.ink)),
            ),
            const SizedBox(height: 18),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(30),
                child: Center(child: CircularProgressIndicator(color: Js.red)),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 18, 0),
                child: Column(children: [
                  _CheckStep(
                    icon: Icons.photo_library_rounded,
                    iconColor: Js.green,
                    title: hasPhoto ? 'Photo uploaded' : 'No photo yet',
                    subtitle:
                        hasPhoto ? 'Your biodata uses your profile photo' : 'Add a photo to show it on your biodata',
                    action: hasPhoto ? 'Change Profile Photo' : 'Add Profile Photo',
                    done: hasPhoto,
                    connectBelow: true,
                    onTap: () => _then(widget.onChangePhoto),
                  ),
                  _CheckStep(
                    icon: Icons.account_circle_rounded,
                    iconColor: const Color(0xFF4F86F7),
                    title: 'Profile details added',
                    subtitle: 'Non-mandatory details can be edited',
                    action: 'Edit Profile Details',
                    done: true,
                    onTap: () => _then(widget.onEditProfile),
                  ),
                ]),
              ),
            const SizedBox(height: 26),
            Container(
              color: Js.greyBg,
              padding: const EdgeInsets.only(top: 24, bottom: 26),
              child: Column(children: [
                const Text('You may choose any template', style: TextStyle(fontSize: 15.5, color: Js.ink)),
                const SizedBox(height: 20),
                SizedBox(
                  height: 236,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    itemCount: BiodataTemplate.values.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 16),
                    itemBuilder: (_, i) {
                      final t = BiodataTemplate.values[i];
                      return _TemplateThumb(template: t, selected: t == _template, onTap: () => _pick(t));
                    },
                  ),
                ),
              ]),
            ),
          ]),
        ),
        _BottomBar(working: _working, enabled: !_loading && _profile != null, onDownload: _download, onShare: _share),
      ]),
    );
  }
}

// ---------- Header ----------

class _Header extends StatelessWidget {
  final VoidCallback onBack;
  const _Header({required this.onBack});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.lerp(Js.red, Colors.white, 0.55)!,
            Color.lerp(Js.red, Colors.white, 0.8)!,
            Color.lerp(Js.gold, Colors.white, 0.9)!,
          ],
        ),
      ),
      padding: EdgeInsets.only(top: top),
      child: Column(children: [
        Align(
          alignment: Alignment.centerLeft,
          child: IconButton(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Js.ink, size: 22),
            padding: const EdgeInsets.all(16),
          ),
        ),
        const SizedBox(height: 6),
        const Text('Your biodata is ready!',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Js.ink, height: 1.25)),
        IntrinsicWidth(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Share or edit anytime',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: Js.ink, height: 1.25)),
            SizedBox(height: 14, child: CustomPaint(painter: _SwooshPainter(Js.red))),
          ]),
        ),
        const SizedBox(height: 18),
        const SizedBox(height: 170, child: _PaperStack()),
      ]),
    );
  }
}

/// The hand-drawn line under "Share or edit anytime".
class _SwooshPainter extends CustomPainter {
  final Color color;
  _SwooshPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final w = size.width;
    final path = Path()
      ..moveTo(w * 0.08, 3)
      ..quadraticBezierTo(w * 0.55, 1, w * 1.0, 2)
      ..quadraticBezierTo(w * 0.8, 6, w * 0.6, 11)
      ..quadraticBezierTo(w * 0.75, 9, w * 0.86, 10);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_SwooshPainter old) => old.color != color;
}

/// Three tilted biodata pages, drawn.
class _PaperStack extends StatelessWidget {
  const _PaperStack();

  @override
  Widget build(BuildContext context) {
    return Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.hardEdge, children: [
      Positioned(
        bottom: -30,
        left: 0,
        right: 0,
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Transform.translate(
            offset: const Offset(-12, 14),
            child: Transform.rotate(angle: -0.22, child: const _Paper(border: Js.red, photoRight: false)),
          ),
          const SizedBox(width: 2),
          Transform.translate(
            offset: const Offset(12, 14),
            child:
                Transform.rotate(angle: 0.22, child: const _Paper(border: Js.redSoft, photoRight: true, round: true)),
          ),
        ]),
      ),
      const Positioned(bottom: -12, child: _Paper(border: Js.gold, photoRight: true, front: true)),
    ]);
  }
}

class _Paper extends StatelessWidget {
  final Color border;
  final bool photoRight;
  final bool round;
  final bool front;
  const _Paper({required this.border, required this.photoRight, this.round = false, this.front = false});

  @override
  Widget build(BuildContext context) {
    Widget line(double w, {double h = 4}) => Container(
          width: w,
          height: h,
          margin: const EdgeInsets.only(bottom: 5),
          decoration: BoxDecoration(color: const Color(0xFFE3E5EA), borderRadius: BorderRadius.circular(2)),
        );
    final photo = Container(
      width: 36,
      height: round ? 36 : 44,
      decoration: BoxDecoration(
        color: Color.lerp(Js.red, Colors.white, 0.75),
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(4),
      ),
      child: const Icon(Icons.person_rounded, color: Colors.white, size: 26),
    );
    return Container(
      width: front ? 150 : 128,
      height: front ? 168 : 150,
      padding: const EdgeInsets.all(5),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Container(
        padding: const EdgeInsets.all(9),
        decoration:
            BoxDecoration(border: Border.all(color: border, width: 1.4), borderRadius: BorderRadius.circular(3)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(width: 52, height: 6, color: Js.ink.withValues(alpha: 0.55)),
                const SizedBox(height: 8),
                line(60),
                line(44),
              ]),
            ),
            if (photoRight) photo,
          ]),
          const SizedBox(height: 8),
          const Text('PERSONAL DETAILS', style: TextStyle(fontSize: 5.5, letterSpacing: 1, color: Js.muted)),
          const SizedBox(height: 5),
          line(90),
          line(70),
          line(84),
          const SizedBox(height: 4),
          const Text('EDUCATION DETAILS', style: TextStyle(fontSize: 5.5, letterSpacing: 1, color: Js.muted)),
          const SizedBox(height: 5),
          line(96),
        ]),
      ),
    );
  }
}

// ---------- Checklist ----------

class _CheckStep extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String action;
  final bool done;
  final bool connectBelow;
  final VoidCallback onTap;

  const _CheckStep({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.action,
    required this.done,
    required this.onTap,
    this.connectBelow = false,
  });

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 50,
          child: Column(children: [
            const Spacer(),
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration:
                  BoxDecoration(shape: BoxShape.circle, color: (done ? Js.green : Js.muted).withValues(alpha: 0.12)),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(shape: BoxShape.circle, color: done ? Js.green : Js.chipLine),
                child: Icon(done ? Icons.check_rounded : Icons.priority_high_rounded, color: Colors.white, size: 18),
              ),
            ),
            Expanded(
              child: connectBelow
                  ? CustomPaint(painter: _DashPainter(), child: const SizedBox(width: 2))
                  : const SizedBox(),
            ),
          ]),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            margin: const EdgeInsets.only(bottom: 24),
            decoration: Js.card(radius: 14),
            padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(icon, color: iconColor, size: 24),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: Js.h3.copyWith(fontSize: 16.5))),
              ]),
              const SizedBox(height: 6),
              Text(subtitle, style: const TextStyle(fontSize: 14.5, color: Js.text)),
              const SizedBox(height: 10),
              InkWell(
                onTap: onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(action, style: Js.link.copyWith(fontSize: 15)),
                    const SizedBox(width: 8),
                    const Icon(Icons.arrow_forward_rounded, color: Js.red, size: 18),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _DashPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Js.chipLine
      ..strokeWidth = 1.4;
    final x = size.width / 2;
    for (double y = 4; y < size.height + 30; y += 8) {
      canvas.drawLine(Offset(x, y), Offset(x, y + 4), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

// ---------- Templates ----------

class _TemplateThumb extends StatelessWidget {
  final BiodataTemplate template;
  final bool selected;
  final VoidCallback onTap;
  const _TemplateThumb({required this.template, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final (paper, frame, accent) = switch (template) {
      BiodataTemplate.classic => (const Color(0xFFFFF8E8), Js.gold, const Color(0xFF8A6414)),
      BiodataTemplate.elegant => (Colors.white, Js.line, Js.red),
      BiodataTemplate.simple => (Colors.white, Colors.black54, Colors.black87),
    };
    Widget line(double w) => Container(
          width: w,
          height: 4,
          margin: const EdgeInsets.only(bottom: 5),
          decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(2)),
        );
    Widget heading() => Container(
          width: 46,
          height: 5,
          margin: const EdgeInsets.only(top: 6, bottom: 6),
          color: accent.withValues(alpha: 0.75),
        );
    final band = template == BiodataTemplate.elegant;
    final page = Container(
      width: 140,
      height: 190,
      decoration: BoxDecoration(
        color: paper,
        border: Border.all(color: selected ? Js.red : frame, width: selected ? 2 : 1.2),
        borderRadius: BorderRadius.circular(6),
        boxShadow: selected ? const [BoxShadow(color: Color(0x1A000000), blurRadius: 12, offset: Offset(0, 4))] : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          height: band ? 44 : 40,
          color: band ? Js.red : null,
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
          margin: template == BiodataTemplate.classic ? const EdgeInsets.all(4) : null,
          decoration: template == BiodataTemplate.classic
              ? BoxDecoration(
                  border: Border(
                      top: BorderSide(color: frame), left: BorderSide(color: frame), right: BorderSide(color: frame)))
              : null,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Container(
                  height: 6, margin: const EdgeInsets.only(top: 6, right: 20), color: band ? Colors.white : accent),
            ),
            Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: band ? Colors.white : accent.withValues(alpha: 0.18),
                shape: band ? BoxShape.circle : BoxShape.rectangle,
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            heading(),
            line(100),
            line(80),
            line(92),
            heading(),
            line(96),
            line(70),
            heading(),
            line(88),
          ]),
        ),
      ]),
    );
    return GestureDetector(
      onTap: onTap,
      child: Column(children: [
        Stack(clipBehavior: Clip.none, children: [
          Padding(padding: const EdgeInsets.only(top: 8, right: 8), child: page),
          Positioned(
            top: 0,
            right: 0,
            child: Container(
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                border: Border.all(color: selected ? Js.red : Js.chipLine, width: 2),
              ),
              alignment: Alignment.center,
              child: selected
                  ? Container(
                      width: 12, height: 12, decoration: const BoxDecoration(color: Js.red, shape: BoxShape.circle))
                  : null,
            ),
          ),
        ]),
        const SizedBox(height: 8),
        Text(template.label,
            style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? Js.red : Js.text)),
      ]),
    );
  }
}

// ---------- Bottom bar ----------

class _BottomBar extends StatelessWidget {
  final bool working;
  final bool enabled;
  final VoidCallback onDownload;
  final VoidCallback onShare;
  const _BottomBar({required this.working, required this.enabled, required this.onDownload, required this.onShare});

  @override
  Widget build(BuildContext context) {
    final active = enabled && !working;
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x14000000), blurRadius: 10, offset: Offset(0, -2))],
      ),
      padding: EdgeInsets.fromLTRB(18, 12, 18, 12 + MediaQuery.of(context).padding.bottom),
      child: Row(children: [
        SizedBox(
          width: 56,
          height: 56,
          child: OutlinedButton(
            onPressed: active ? onDownload : null,
            style: OutlinedButton.styleFrom(
              shape: const CircleBorder(),
              padding: EdgeInsets.zero,
              side: const BorderSide(color: Js.red, width: 1.4),
              foregroundColor: Js.red,
            ),
            child: const Icon(Icons.file_download_outlined, size: 26),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: SizedBox(
            height: 56,
            child: FilledButton(
              onPressed: active ? onShare : null,
              style: FilledButton.styleFrom(
                backgroundColor: Js.red,
                disabledBackgroundColor: Js.red.withValues(alpha: 0.5),
                disabledForegroundColor: Colors.white,
                foregroundColor: Colors.white,
                shape: const StadiumBorder(),
              ),
              child: working
                  ? const Row(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)),
                      SizedBox(width: 12),
                      Text('Making your biodata…', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                    ])
                  : const Text('Share Biodata', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
      ]),
    );
  }
}
