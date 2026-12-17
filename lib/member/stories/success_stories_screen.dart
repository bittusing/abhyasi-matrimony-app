import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/js_form.dart';

/// Couples who met here, as approved by our team, and the way to send your own story.
class SuccessStoriesScreen extends StatefulWidget {
  const SuccessStoriesScreen({super.key});

  @override
  State<SuccessStoriesScreen> createState() => _SuccessStoriesScreenState();
}

class _SuccessStoriesScreenState extends State<SuccessStoriesScreen> {
  final _items = <Map<String, dynamic>>[];
  int _page = 1;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _reload() async {
    _items.clear();
    _page = 1;
    _hasMore = true;
    _error = null;
    await _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final d = await MemberApi.instance.successStories(page: _page);
      if (!mounted) return;
      setState(() {
        _items.addAll([for (final s in (d['items'] as List?) ?? const []) if (s is Map) s.cast<String, dynamic>()]);
        _hasMore = d['hasMore'] == true;
        _page++;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException ? e.message : 'Could not load stories.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _share() async {
    final sent = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const ShareStoryScreen()),
    );
    if (sent == true && mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const JsAppBar(title: 'Success Stories'),
      body: RefreshIndicator(
        color: Js.red,
        onRefresh: _reload,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 400) _more();
            return false;
          },
          child: ListView(padding: EdgeInsets.zero, children: [
            const _Banner(),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Found your match here?', style: Js.h2),
                const SizedBox(height: 4),
                const Text('Share your story and inspire other abhyasis looking for a life partner.',
                    style: Js.body),
                const SizedBox(height: 14),
                JsButton('Share Your Story', onPressed: _share),
              ]),
            ),
            const SizedBox(height: 10),
            for (final s in _items) _StoryCard(s),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(28),
                child: Center(child: CircularProgressIndicator(color: Js.red)),
              ),
            if (!_loading && _items.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 24, 32, 40),
                child: Text(
                  _error ?? 'Stories from our couples will appear here. Be the first to share yours!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14.5, color: Js.muted, height: 1.4),
                ),
              ),
            const SizedBox(height: 24),
          ]),
        ),
      ),
    );
  }
}

class _StoryCard extends StatefulWidget {
  final Map<String, dynamic> s;
  const _StoryCard(this.s);

  @override
  State<_StoryCard> createState() => _StoryCardState();
}

class _StoryCardState extends State<_StoryCard> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    final date = DateTime.tryParse('${s['weddingDate']}');
    final story = '${s['story'] ?? ''}';
    final long = story.length > 220;
    return Container(
      margin: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      decoration: Js.card(radius: 18),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(height: 120, child: CustomPaint(painter: CouplePainter(seed: '${s['_id']}'.hashCode, compact: true))),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${s['coupleNames'] ?? ''}', style: Js.h3.copyWith(fontSize: 17)),
            if (date != null || '${s['city'] ?? ''}'.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text(
                [
                  if (date != null) 'Married ${DateFormat('MMMM yyyy').format(date.toLocal())}',
                  if ('${s['city'] ?? ''}'.isNotEmpty) '${s['city']}',
                ].join(' · '),
                style: Js.small,
              ),
            ],
            const SizedBox(height: 10),
            Text(story,
                maxLines: _open ? null : 5,
                overflow: _open ? null : TextOverflow.ellipsis,
                style: Js.body),
            if (long)
              GestureDetector(
                onTap: () => setState(() => _open = !_open),
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(_open ? 'Show less' : 'Read more', style: Js.link),
                ),
              ),
          ]),
        ),
      ]),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 220,
      child: Stack(fit: StackFit.expand, children: [
        CustomPaint(painter: CouplePainter(seed: 7)),
        const Positioned(
          left: 20,
          bottom: 18,
          right: 150,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text('Made for each other',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.w800, height: 1.15)),
            SizedBox(height: 4),
            Text('Couples who found each other on Abhyasi Matrimony',
                style: TextStyle(color: Colors.white, fontSize: 13.5, height: 1.3)),
          ]),
        ),
      ]),
    );
  }
}

/// Our own illustration: a couple under a garland of marigolds, with floating hearts.
class CouplePainter extends CustomPainter {
  final int seed;
  final bool compact;
  CouplePainter({required this.seed, this.compact = false});

  static const _palettes = [
    [Color(0xFFD7263D), Color(0xFFF46036)],
    [Color(0xFFB5179E), Color(0xFFF72585)],
    [Color(0xFF7209B7), Color(0xFFE0245E)],
    [Color(0xFFC9184A), Color(0xFFFF8FA3)],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rnd = math.Random(seed);
    final colors = _palettes[seed.abs() % _palettes.length];
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()..shader = LinearGradient(colors: colors, begin: Alignment.topLeft, end: Alignment.bottomRight).createShader(rect),
    );

    // soft glow behind the couple
    final cx = compact ? size.width * 0.5 : size.width * 0.76;
    final base = size.height;
    final scale = size.height / 220;
    canvas.drawCircle(Offset(cx, base * 0.55), 90 * scale,
        Paint()..color = Colors.white.withValues(alpha: 0.13));
    canvas.drawCircle(Offset(cx, base * 0.55), 64 * scale,
        Paint()..color = Colors.white.withValues(alpha: 0.10));

    // floating hearts
    for (var i = 0; i < (compact ? 7 : 12); i++) {
      final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.85);
      _heart(canvas, p, (6 + rnd.nextDouble() * 10) * scale,
          Colors.white.withValues(alpha: 0.12 + rnd.nextDouble() * 0.18));
    }

    // marigold garland across the top
    final garland = Paint()..color = const Color(0xFFFFB703);
    final garland2 = Paint()..color = const Color(0xFFFB8500);
    for (var x = -10.0; x < size.width + 10; x += 13 * scale) {
      final y = 6 * scale + math.sin(x / size.width * math.pi * 3) * 8 * scale + 8 * scale;
      canvas.drawCircle(Offset(x, y), 6.5 * scale, (x ~/ (13 * scale)).isEven ? garland : garland2);
    }

    // the couple
    final skin = const Color(0xFFF1C27D);
    final skin2 = const Color(0xFFE0AC69);
    final groomX = cx - 26 * scale;
    final brideX = cx + 26 * scale;
    final headY = base - 120 * scale;

    // groom: sherwani and safa
    final body = Path()
      ..moveTo(groomX - 34 * scale, base)
      ..quadraticBezierTo(groomX - 36 * scale, headY + 40 * scale, groomX, headY + 30 * scale)
      ..quadraticBezierTo(groomX + 36 * scale, headY + 40 * scale, groomX + 34 * scale, base)
      ..close();
    canvas.drawPath(body, Paint()..color = const Color(0xFFFFF3D6));
    canvas.drawLine(Offset(groomX, headY + 34 * scale), Offset(groomX, base),
        Paint()
          ..color = const Color(0xFFE9C46A)
          ..strokeWidth = 2.2 * scale);
    canvas.drawCircle(Offset(groomX, headY + 10 * scale), 17 * scale, Paint()..color = skin2);
    final safa = Path()
      ..moveTo(groomX - 19 * scale, headY + 4 * scale)
      ..quadraticBezierTo(groomX, headY - 22 * scale, groomX + 19 * scale, headY + 4 * scale)
      ..quadraticBezierTo(groomX, headY - 4 * scale, groomX - 19 * scale, headY + 4 * scale)
      ..close();
    canvas.drawPath(safa, Paint()..color = const Color(0xFFE63946));
    canvas.drawCircle(Offset(groomX + 4 * scale, headY - 8 * scale), 3.2 * scale, Paint()..color = const Color(0xFFFFD166));

    // bride: lehenga and dupatta
    final lehenga = Path()
      ..moveTo(brideX - 40 * scale, base)
      ..quadraticBezierTo(brideX - 30 * scale, headY + 44 * scale, brideX, headY + 30 * scale)
      ..quadraticBezierTo(brideX + 30 * scale, headY + 44 * scale, brideX + 40 * scale, base)
      ..close();
    canvas.drawPath(lehenga, Paint()..color = const Color(0xFF9D0208));
    for (var i = 1; i < 4; i++) {
      canvas.drawLine(Offset(brideX - (40 - i * 2) * scale, base - i * 12 * scale),
          Offset(brideX + (40 - i * 2) * scale, base - i * 12 * scale),
          Paint()
            ..color = const Color(0xFFFFD166).withValues(alpha: 0.8)
            ..strokeWidth = 1.4 * scale);
    }
    canvas.drawCircle(Offset(brideX, headY + 12 * scale), 16 * scale, Paint()..color = skin);
    final dupatta = Path()
      ..moveTo(brideX - 22 * scale, headY + 40 * scale)
      ..quadraticBezierTo(brideX - 24 * scale, headY - 14 * scale, brideX, headY - 12 * scale)
      ..quadraticBezierTo(brideX + 24 * scale, headY - 14 * scale, brideX + 26 * scale, headY + 52 * scale)
      ..quadraticBezierTo(brideX + 14 * scale, headY + 8 * scale, brideX, headY + 2 * scale)
      ..quadraticBezierTo(brideX - 14 * scale, headY + 8 * scale, brideX - 22 * scale, headY + 40 * scale)
      ..close();
    canvas.drawPath(dupatta, Paint()..color = const Color(0xFFD00000).withValues(alpha: 0.92));
    canvas.drawCircle(Offset(brideX, headY + 6 * scale), 2 * scale, Paint()..color = const Color(0xFFD00000));

    // varmala on both
    final mala = Paint()
      ..color = const Color(0xFFFFB703)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4 * scale;
    canvas.drawArc(Rect.fromCenter(center: Offset(groomX, headY + 36 * scale), width: 30 * scale, height: 34 * scale),
        0.1, math.pi - 0.2, false, mala);
    canvas.drawArc(Rect.fromCenter(center: Offset(brideX, headY + 36 * scale), width: 28 * scale, height: 32 * scale),
        0.1, math.pi - 0.2, false, mala);

    // a heart between them
    _heart(canvas, Offset(cx, headY - 30 * scale), 13 * scale, Colors.white);
  }

  void _heart(Canvas canvas, Offset c, double r, Color color) {
    final p = Path()
      ..moveTo(c.dx, c.dy + r * 0.9)
      ..cubicTo(c.dx - r * 1.6, c.dy - r * 0.2, c.dx - r * 0.6, c.dy - r * 1.3, c.dx, c.dy - r * 0.45)
      ..cubicTo(c.dx + r * 0.6, c.dy - r * 1.3, c.dx + r * 1.6, c.dy - r * 0.2, c.dx, c.dy + r * 0.9)
      ..close();
    canvas.drawPath(p, Paint()..color = color);
  }

  @override
  bool shouldRepaint(CouplePainter old) => old.seed != seed || old.compact != compact;
}

/// The form a member fills to send their story.
class ShareStoryScreen extends StatefulWidget {
  const ShareStoryScreen({super.key});

  @override
  State<ShareStoryScreen> createState() => _ShareStoryScreenState();
}

class _ShareStoryScreenState extends State<ShareStoryScreen> {
  final _form = GlobalKey<FormState>();
  final _names = TextEditingController();
  final _partner = TextEditingController();
  final _city = TextEditingController();
  final _story = TextEditingController();
  DateTime? _date;
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_names, _partner, _city, _story]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _date ?? now,
      firstDate: DateTime(now.year - 15),
      lastDate: DateTime(now.year + 1, 12, 31),
      helpText: 'WEDDING DATE',
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(colorScheme: Theme.of(context).colorScheme.copyWith(primary: Js.red)),
        child: child!,
      ),
    );
    if (d != null) setState(() => _date = d);
  }

  Future<void> _send() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final msg = await MemberApi.instance.submitStory({
        'coupleNames': _names.text.trim(),
        'partnerProfileId': _partner.text.trim(),
        'city': _city.text.trim(),
        'story': _story.text.trim(),
        if (_date != null) 'weddingDate': DateFormat('yyyy-MM-dd').format(_date!),
      });
      if (!mounted) return;
      jsToast(context, msg);
      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) jsToast(context, e is ApiException ? e.message : 'Could not send. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return JsEditFrame(
      title: 'Share Your Story',
      saveLabel: 'SUBMIT',
      saving: _busy,
      onSave: _send,
      formKey: _form,
      children: [
          const Text('Your story is shown after our team reviews it.', style: Js.small),
          jsFieldGap,
          JsTextField(
            controller: _names,
            label: 'Your Names',
            hint: 'e.g. Anita & Rahul',
            capitalization: TextCapitalization.words,
            validator: (v) => (v ?? '').trim().length < 3 ? 'Please enter both your names' : null,
          ),
          jsFieldGap,
          JsTextField(
            controller: _partner,
            label: "Partner's Profile ID (optional)",
            hint: 'e.g. ABH-100123',
            capitalization: TextCapitalization.characters,
          ),
          jsFieldGap,
          GestureDetector(
            onTap: _pickDate,
            child: AbsorbPointer(
              child: JsTextField(
                controller: TextEditingController(
                    text: _date == null ? '' : DateFormat('d MMMM yyyy').format(_date!)),
                label: 'Wedding Date (optional)',
                hint: 'Select date',
              ),
            ),
          ),
          jsFieldGap,
          JsTextField(
            controller: _city,
            label: 'City (optional)',
            capitalization: TextCapitalization.words,
          ),
          jsFieldGap,
          JsTextField(
            controller: _story,
            label: 'Your Story',
            hint: 'How did you meet? What made you say yes?',
            maxLines: 7,
            maxLength: 1500,
            validator: (v) => (v ?? '').trim().length < 30 ? 'Please write at least 30 characters' : null,
          ),
      ],
    );
  }
}
