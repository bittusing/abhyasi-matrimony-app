import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;
import '../../models/member_card.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/js_form.dart';
import '../widgets/card_actions.dart';
import '../widgets/photo_card.dart';
import '../profile/profile_pager.dart';

String _errText(Object e) => e is ApiException ? e.message : 'Something went wrong. Please try again.';

String _num(dynamic n) {
  final d = (n as num?)?.toDouble() ?? 0;
  return d == d.roundToDouble() ? d.toInt().toString() : d.toString();
}

Color _levelColor(String? level) => switch (level) {
      'excellent' => Js.green,
      'good' => const Color(0xFF3E9B5F),
      'average' => Js.orange,
      _ => Js.red,
    };

String _levelText(String? level) => switch (level) {
      'excellent' => 'Excellent Match',
      'good' => 'Good Match',
      'average' => 'Average Match',
      _ => 'Low Match',
    };

// ---------------------------------------------------------------------------
// Kundli Milan report between you and another member
// ---------------------------------------------------------------------------

class KundliMilanScreen extends StatefulWidget {
  final String id;
  final String name;
  const KundliMilanScreen({super.key, required this.id, this.name = ''});

  @override
  State<KundliMilanScreen> createState() => _KundliMilanScreenState();
}

class _KundliMilanScreenState extends State<KundliMilanScreen> {
  Map<String, dynamic>? _d;
  String? _error;
  bool _requesting = false;
  bool _requested = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      Map<String, dynamic> d;
      try {
        d = await MemberApi.instance.kundliMatch(widget.id, full: true);
      } on ApiException catch (e) {
        final x = e.details;
        if (e.statusCode != 403 || x is! Map || x['upgradeRequired'] != true) rethrow;
        d = await MemberApi.instance.kundliMatch(widget.id); // score only, report locked
      }
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = _errText(e));
    }
  }

  Future<void> _request() async {
    setState(() => _requesting = true);
    try {
      await MemberApi.instance.requestHoroscope(widget.id);
      if (!mounted) return;
      setState(() => _requested = true);
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Request sent. We will let them know.')));
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_errText(e))));
    } finally {
      if (mounted) setState(() => _requesting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Js.greyBg,
      appBar: const JsAppBar(title: 'Kundli Milan'),
      body: _error != null
          ? _Retry(text: _error!, onRetry: _load)
          : d == null
              ? const Center(child: CircularProgressIndicator(color: Js.red))
              : d['available'] == true
                  ? _report(d)
                  : _missing(d),
    );
  }

  Widget _missing(Map<String, dynamic> d) {
    final mine = d['missing'] == 'you';
    final parts = ((mine ? d['youMissing'] : d['themMissing']) as List?)?.join(', ') ?? '';
    final them = widget.name.isEmpty ? 'This member' : widget.name;
    return ListView(padding: const EdgeInsets.all(20), children: [
      Container(
        padding: const EdgeInsets.all(22),
        decoration: Js.card(radius: 18),
        child: Column(children: [
          Container(
            width: 72,
            height: 72,
            decoration: const BoxDecoration(color: Js.purpleSoft, shape: BoxShape.circle),
            child: const Icon(Icons.auto_awesome, color: Js.purple, size: 34),
          ),
          const SizedBox(height: 16),
          Text(mine ? 'Add your birth details' : '$them has not added birth details',
              textAlign: TextAlign.center, style: Js.h2),
          const SizedBox(height: 8),
          Text(
            mine
                ? 'Kundli Milan needs your date, time and place of birth. Missing: $parts.'
                : 'Kundli Milan needs their date, time and place of birth. You can ask them to add it.',
            textAlign: TextAlign.center,
            style: Js.body,
          ),
          const SizedBox(height: 22),
          if (mine)
            JsButton('Create Horoscope', onPressed: () async {
              await context.push('/edit-horoscope?for=kundli');
              if (mounted) _load();
            })
          else
            JsButton(_requested ? 'Request Sent' : 'Request Horoscope',
                busy: _requesting, onPressed: _requested ? null : _request),
        ]),
      ),
    ]);
  }

  /// The koota-by-koota report is opened with a Kundli Milan from the plan or a pack.
  Widget _locked() => Container(
        padding: const EdgeInsets.fromLTRB(18, 20, 18, 18),
        decoration: Js.card(radius: 18),
        child: Column(children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(color: Js.orangeSoft, shape: BoxShape.circle),
            child: const Icon(Icons.lock_outline, color: Js.orange, size: 26),
          ),
          const SizedBox(height: 12),
          const Text('See the full Kundli Milan', style: Js.h2, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          const Text('All 8 kootas, Manglik, Bhakoot and Nadi dosh. You have no Kundli Milan left.',
              style: Js.body, textAlign: TextAlign.center),
          const SizedBox(height: 16),
          JsButton('Buy Kundli Milan pack', onPressed: () async {
            final bought = await context.push<bool>('/packs?type=kundli');
            if (bought == true && mounted) {
              setState(() => _d = null);
              _load();
            }
          }),
        ]),
      );

  Widget _report(Map<String, dynamic> d) {
    final score = (d['score'] as num?)?.toDouble() ?? 0;
    final verdict = (d['verdict'] as Map?)?.cast<String, dynamic>() ?? const {};
    final level = verdict['level'] as String?;
    final color = _levelColor(level);
    final you = (d['you'] as Map?)?.cast<String, dynamic>() ?? const {};
    final them = (d['them'] as Map?)?.cast<String, dynamic>() ?? const {};
    final koota = [
      for (final k in (d['koota'] as List?) ?? const [])
        if (k is Map) k.cast<String, dynamic>()
    ];
    final doshas = (d['doshas'] as Map?)?.cast<String, dynamic>() ?? const {};
    final first = widget.name.split(' ').first;
    final name = widget.name.isEmpty ? 'Them' : (first.length < 3 ? widget.name : first);
    final boyIsYou = you['role'] == 'boy';
    final boyLabel = boyIsYou ? 'You' : name;
    final girlLabel = boyIsYou ? name : 'You';

    return ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 30), children: [
      Container(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 20),
        decoration: Js.card(radius: 18),
        child: Column(children: [
          SizedBox(
            width: 150,
            height: 150,
            child: CustomPaint(
              painter: _RingPainter(score / 36, color),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_num(score), style: TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: color)),
                  const Text('out of 36 Gunas', style: TextStyle(fontSize: 13, color: Js.muted)),
                ]),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(_levelText(level), style: Js.h2.copyWith(color: color)),
          const SizedBox(height: 6),
          Text('${verdict['text'] ?? ''}', textAlign: TextAlign.center, style: Js.body),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _person('You', you)),
            Container(width: 1, height: 54, color: Js.line),
            Expanded(child: _person(name, them)),
          ]),
        ]),
      ),
      const SizedBox(height: 12),
      if (d['locked'] == true)
        _locked()
      else ...[
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
          decoration: Js.card(radius: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Ashtakoot Guna Milan', style: Js.h2),
            const SizedBox(height: 4),
            Text('8 kootas, $boyLabel (boy) and $girlLabel (girl)', style: Js.small),
            const SizedBox(height: 10),
            for (final k in koota) _kootaRow(k),
          ]),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
          decoration: Js.card(radius: 18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Dosha Check', style: Js.h2),
            const SizedBox(height: 8),
            _manglikRow((doshas['manglik'] as Map?)?.cast<String, dynamic>() ?? const {}, boyLabel, girlLabel),
            _doshaRow('Bhakoot Dosh', 'Moon signs in 2/12, 5/9 or 6/8 from each other',
                (doshas['bhakoot'] as Map?)?.cast<String, dynamic>() ?? const {}),
            _doshaRow(
                'Nadi Dosh', 'Both have the same Nadi', (doshas['nadi'] as Map?)?.cast<String, dynamic>() ?? const {}),
          ]),
        ),
      ],
      const SizedBox(height: 14),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 8),
        child: Text(
          'Worked out from the Moon sign and nakshatra at the time of birth (Lahiri ayanamsa). '
          'For guidance only: please consult a trusted astrologer before deciding.',
          style: TextStyle(fontSize: 12.5, color: Js.muted, height: 1.4),
        ),
      ),
    ]);
  }

  Widget _person(String label, Map<String, dynamic> p) => Column(children: [
        Text(label, style: Js.small),
        const SizedBox(height: 4),
        Text('${p['rashi'] ?? '-'}', style: Js.h3),
        Text('${p['nakshatra'] ?? ''}${p['pada'] != null ? ' (Pada ${p['pada']})' : ''}',
            style: const TextStyle(fontSize: 13.5, color: Js.text)),
        if (p['source'] == 'declared')
          const Padding(
            padding: EdgeInsets.only(top: 2),
            child: Text('as entered in profile', style: TextStyle(fontSize: 11.5, color: Js.muted)),
          ),
      ]);

  Widget _kootaRow(Map<String, dynamic> k) {
    final max = (k['max'] as num?)?.toDouble() ?? 1;
    final got = (k['obtained'] as num?)?.toDouble() ?? 0;
    final f = max == 0 ? 0.0 : got / max;
    final c = f >= 0.75
        ? Js.green
        : f >= 0.4
            ? Js.orange
            : Js.red;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('${k['name']}', style: Js.h3)),
          Text('${_num(got)}/${_num(max)}', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: c)),
        ]),
        const SizedBox(height: 2),
        Text('${k['about'] ?? ''}', style: const TextStyle(fontSize: 13, color: Js.muted)),
        const SizedBox(height: 7),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: f, minHeight: 6, color: c, backgroundColor: Js.greyBg),
        ),
        const SizedBox(height: 6),
        Text('Boy: ${k['boy'] ?? '-'}   ·   Girl: ${k['girl'] ?? '-'}',
            style: const TextStyle(fontSize: 13, color: Js.text)),
      ]),
    );
  }

  Widget _status(String text, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(20)),
        child: Text(text, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
      );

  Widget _doshaRow(String title, String about, Map<String, dynamic> d) {
    final present = d['present'] == true;
    final cancelled = d['cancelled'] == true;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Js.h3),
            const SizedBox(height: 2),
            Text(about, style: const TextStyle(fontSize: 13, color: Js.muted)),
          ]),
        ),
        const SizedBox(width: 8),
        !present
            ? _status('No Dosh', Js.green)
            : cancelled
                ? _status('Cancelled', Js.orange)
                : _status('Present', Js.red),
      ]),
    );
  }

  Widget _manglikRow(Map<String, dynamic> m, String boyLabel, String girlLabel) {
    String side(dynamic v) => v == true
        ? 'Manglik'
        : v == false
            ? 'Non-Manglik'
            : 'Not known';
    final Widget status;
    if (m['known'] != true) {
      status = _status('Not Known', Js.muted);
    } else if (m['boy'] == m['girl']) {
      status = _status(m['boy'] == true ? 'Both Manglik' : 'No Dosh', Js.green);
    } else {
      status = _status('Mismatch', Js.red);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Manglik Dosh', style: Js.h3),
            const SizedBox(height: 2),
            Text('$boyLabel: ${side(m['boy'])}  ·  $girlLabel: ${side(m['girl'])}',
                style: const TextStyle(fontSize: 13, color: Js.muted)),
          ]),
        ),
        const SizedBox(width: 8),
        status,
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double fraction;
  final Color color;
  _RingPainter(this.fraction, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(7, 7, size.width - 14, size.height - 14);
    final base = Paint()
      ..color = Js.greyBg
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    canvas.drawArc(r, 0, math.pi * 2, false, base);
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12;
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * fraction.clamp(0, 1), false, p);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.fraction != fraction || old.color != color;
}

class _Retry extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;
  const _Retry({required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(text, textAlign: TextAlign.center, style: Js.body),
            const SizedBox(height: 16),
            SizedBox(width: 160, child: JsButton('Try Again', onPressed: onRetry)),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
// Astrology Services: your own Janampatri and the way into Kundli Milan
// ---------------------------------------------------------------------------

class AstroServicesScreen extends StatefulWidget {
  const AstroServicesScreen({super.key});

  @override
  State<AstroServicesScreen> createState() => _AstroServicesScreenState();
}

class _AstroServicesScreenState extends State<AstroServicesScreen> {
  Map<String, dynamic>? _d;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final d = await MemberApi.instance.kundli();
      if (mounted) setState(() => _d = d);
    } catch (e) {
      if (mounted) setState(() => _error = _errText(e));
    }
  }

  Future<void> _edit() async {
    await context.push('/edit-horoscope?for=kundli');
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    return Scaffold(
      backgroundColor: Js.greyBg,
      appBar: const JsAppBar(title: 'Astrology Services'),
      body: _error != null
          ? _Retry(text: _error!, onRetry: _load)
          : d == null
              ? const Center(child: CircularProgressIndicator(color: Js.red))
              : RefreshIndicator(
                  color: Js.red,
                  onRefresh: _load,
                  child: ListView(padding: const EdgeInsets.fromLTRB(14, 14, 14, 30), children: [
                    _intro(),
                    const SizedBox(height: 12),
                    if (d['available'] == true) ..._chart(d) else _noChart(d),
                  ]),
                ),
    );
  }

  Widget _intro() => Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
              colors: [Color(0xFFF2EFFB), Color(0xFFFDECEE)], begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.auto_awesome, color: Js.purple, size: 22),
            SizedBox(width: 8),
            Text('Kundli Milan', style: Js.h2),
          ]),
          const SizedBox(height: 8),
          const Text(
            'See how many of the 36 gunas you match with a member, along with the Manglik, '
            'Bhakoot and Nadi dosh check. Open any profile and tap Check Kundli Milan, or see '
            'the members whose kundli matches yours best.',
            style: Js.body,
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: FilledButton(
              onPressed: () => context.push('/kundli-matches'),
              style: FilledButton.styleFrom(
                  backgroundColor: Js.red, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24))),
              child: const Text('View Kundli Matches', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            ),
          ),
        ]),
      );

  Widget _noChart(Map<String, dynamic> d) {
    final missing = ((d['missing'] as List?) ?? const []).join(', ');
    final declared = (d['declared'] as Map?)?.cast<String, dynamic>();
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: Js.card(radius: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Your Janampatri', style: Js.h2),
        const SizedBox(height: 8),
        Text(
          'Add your exact time and place of birth to see your birth chart and get accurate '
          'Kundli Milan.${missing.isEmpty ? '' : ' Missing: $missing.'}',
          style: Js.body,
        ),
        if (declared != null) ...[
          const SizedBox(height: 10),
          Text('Until then we match with your Rashi ${declared['rashi']} and Nakshatra ${declared['nakshatra']}.',
              style: const TextStyle(fontSize: 13.5, color: Js.muted)),
        ],
        const SizedBox(height: 18),
        JsButton('Create Horoscope', onPressed: _edit),
      ]),
    );
  }

  List<Widget> _chart(Map<String, dynamic> d) {
    final chart = (d['chart'] as Map).cast<String, dynamic>();
    final birth = (d['birth'] as Map?)?.cast<String, dynamic>() ?? const {};
    final planets = (chart['planets'] as Map).cast<String, dynamic>();
    final lagna = (chart['lagna'] as Map).cast<String, dynamic>();
    final moon = (chart['moon'] as Map).cast<String, dynamic>();
    final dob = DateTime.tryParse('${birth['dob']}');
    final manglik = d['manglik'];
    final cm = (chart['manglik'] as Map?)?.cast<String, dynamic>() ?? const {};

    return [
      Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
        decoration: Js.card(radius: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Expanded(child: Text('Your Janampatri', style: Js.h2)),
            TextButton(onPressed: _edit, child: const Text('Edit', style: Js.link)),
          ]),
          Text(
            [
              if (dob != null) DateFormat('d MMM yyyy').format(dob.toUtc()),
              if (birth['time'] != null) '${birth['time']}',
              if ('${birth['place'] ?? ''}'.isNotEmpty) '${birth['place']}',
            ].join('  ·  '),
            style: const TextStyle(fontSize: 13.5, color: Js.muted),
          ),
          if (birth['placeKnown'] != true)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text('Exact city not found, the chart uses the state or country.',
                  style: TextStyle(fontSize: 12, color: Js.orange)),
            ),
          const SizedBox(height: 16),
          const Center(child: Text('Lagna Chart (D1)', style: Js.h3)),
          const SizedBox(height: 10),
          LayoutBuilder(builder: (context, c) {
            final side = math.min(c.maxWidth, 340.0);
            return Center(
              child: SizedBox(
                width: side,
                height: side,
                child: CustomPaint(painter: NorthChartPainter(lagna: lagna['sign'] as int, planets: planets)),
              ),
            );
          }),
          const SizedBox(height: 16),
          Wrap(spacing: 8, runSpacing: 8, children: [
            _fact('Lagna', '${lagna['rashi']}'),
            _fact('Moon Sign', '${moon['rashi']}'),
            _fact('Sun Sign', '${chart['sunSign']}'),
            _fact('Nakshatra', '${moon['nakshatra']} (${moon['pada']})'),
            _fact('Manglik', cm['isManglik'] == true ? (cm['cancelled'] == true ? 'Yes (cancelled)' : 'Yes') : 'No'),
          ]),
          if (cm['marsHouseFromLagna'] != null) ...[
            const SizedBox(height: 10),
            Text(
              'Mars is in house ${cm['marsHouseFromLagna']} from Lagna and ${cm['marsHouseFromMoon']} from the Moon.'
              '${manglik != null && manglik != (cm['isManglik'] == true) ? ' Your profile says ${manglik == true ? 'Manglik' : 'Non Manglik'}, and Kundli Milan uses what your profile says.' : ''}',
              style: const TextStyle(fontSize: 12.5, color: Js.muted, height: 1.35),
            ),
          ],
        ]),
      ),
      const SizedBox(height: 12),
      Container(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 10),
        decoration: Js.card(radius: 18),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Planet Positions', style: Js.h2),
          const SizedBox(height: 10),
          _planetRow(const ['Planet', 'Rashi', 'Degree', 'Nakshatra', 'House'], head: true),
          _planetRow([
            'Lagna',
            '${lagna['rashi']}',
            _deg(lagna['degree']),
            '${lagna['nakshatra']}',
            '1',
          ]),
          for (final key in const ['Su', 'Mo', 'Ma', 'Me', 'Ju', 'Ve', 'Sa', 'Ra', 'Ke'])
            if (planets[key] is Map)
              _planetRow([
                '${planets[key]['name']}${planets[key]['retro'] == true && key != 'Ra' && key != 'Ke' ? ' (R)' : ''}',
                '${planets[key]['rashi']}',
                _deg(planets[key]['degree']),
                '${planets[key]['nakshatra']}',
                '${planets[key]['house']}',
              ]),
          const SizedBox(height: 8),
          const Text('Sidereal positions, Lahiri ayanamsa, whole sign houses.',
              style: TextStyle(fontSize: 12, color: Js.muted)),
        ]),
      ),
    ];
  }

  String _deg(dynamic v) {
    final d = (v as num?)?.toDouble() ?? 0;
    final whole = d.floor();
    final min = ((d - whole) * 60).round();
    return '$whole° ${min.toString().padLeft(2, '0')}\'';
  }

  Widget _fact(String k, String v) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: Js.lavender, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(k, style: const TextStyle(fontSize: 11.5, color: Js.muted)),
          Text(v, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: Js.ink)),
        ]),
      );

  Widget _planetRow(List<String> cells, {bool head = false}) {
    const flex = [3, 3, 3, 4, 2];
    final style = head
        ? const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Js.muted)
        : const TextStyle(fontSize: 13.5, color: Js.ink);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
      child: Row(children: [
        for (var i = 0; i < cells.length; i++)
          Expanded(
            flex: flex[i],
            child: Text(cells[i], style: style, textAlign: i == cells.length - 1 ? TextAlign.end : TextAlign.start),
          ),
      ]),
    );
  }
}

/// North Indian style chart: houses fixed, signs rotate with the lagna.
class NorthChartPainter extends CustomPainter {
  /// Sign of the lagna, 0 = Mesh
  final int lagna;
  final Map<String, dynamic> planets;
  NorthChartPainter({required this.lagna, required this.planets});

  // Centre of each house (1..12) and where its sign number goes, in 0..1 units.
  static const _centre = [
    Offset(.5, .25),
    Offset(.25, .09),
    Offset(.09, .25),
    Offset(.25, .5),
    Offset(.09, .75),
    Offset(.25, .91),
    Offset(.5, .75),
    Offset(.75, .91),
    Offset(.91, .75),
    Offset(.75, .5),
    Offset(.91, .25),
    Offset(.75, .09),
  ];
  static const _signAt = [
    Offset(.5, .44),
    Offset(.25, .2),
    Offset(.2, .25),
    Offset(.44, .5),
    Offset(.2, .75),
    Offset(.25, .8),
    Offset(.5, .56),
    Offset(.75, .8),
    Offset(.8, .75),
    Offset(.56, .5),
    Offset(.8, .25),
    Offset(.75, .2),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final bg = Paint()..color = const Color(0xFFFFFBF2);
    final line = Paint()
      ..color = const Color(0xFFB8860B)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final rect = Rect.fromLTWH(0, 0, s, s);
    canvas.drawRect(rect, bg);
    canvas.drawRect(rect.deflate(0.7), line);
    canvas.drawLine(Offset.zero, Offset(s, s), line);
    canvas.drawLine(Offset(s, 0), Offset(0, s), line);
    final diamond = Path()
      ..moveTo(s / 2, 0)
      ..lineTo(s, s / 2)
      ..lineTo(s / 2, s)
      ..lineTo(0, s / 2)
      ..close();
    canvas.drawPath(diamond, line);

    final byHouse = List.generate(12, (_) => <String>[]);
    byHouse[0].add('Asc');
    planets.forEach((key, p) {
      if (p is! Map) return;
      final h = (p['house'] as num?)?.toInt();
      if (h == null || h < 1 || h > 12) return;
      final retro = p['retro'] == true && key != 'Ra' && key != 'Ke';
      byHouse[h - 1].add('$key${retro ? '(R)' : ''}');
    });

    for (var h = 0; h < 12; h++) {
      final sign = (lagna + h) % 12 + 1;
      _text(canvas, '$sign', _signAt[h] * s, const TextStyle(fontSize: 11, color: Color(0xFF9A7B3C)));
      final names = byHouse[h];
      if (names.isEmpty) continue;
      final lines = <String>[];
      for (var i = 0; i < names.length; i += 2) {
        lines.add(names.sublist(i, math.min(i + 2, names.length)).join(' '));
      }
      _text(
        canvas,
        lines.join('\n'),
        _centre[h] * s,
        TextStyle(
            fontSize: s < 300 ? 10.5 : 12,
            height: 1.25,
            fontWeight: FontWeight.w700,
            color: h == 0 ? Js.red : const Color(0xFF3B2F6B)),
      );
    }
  }

  void _text(Canvas canvas, String text, Offset at, TextStyle style) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(NorthChartPainter old) => old.lagna != lagna || old.planets != planets;
}

// ---------------------------------------------------------------------------
// Kundli Matches: members whose kundli matches yours best (18+ gunas)
// ---------------------------------------------------------------------------

class KundliMatchesScreen extends StatefulWidget {
  const KundliMatchesScreen({super.key});

  @override
  State<KundliMatchesScreen> createState() => _KundliMatchesScreenState();
}

class _KundliMatchesScreenState extends State<KundliMatchesScreen> {
  final _items = <MemberCard>[];
  int _page = 1;
  int _total = 0;
  bool _hasMore = true;
  bool _loading = false;
  bool _needDetails = false;
  int? _kundliLeft;
  String? _error;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _loadLeft() async {
    try {
      final r = await MemberApi.instance.addonPacks();
      final left = (((r['balances'] as Map?) ?? const {})['kundliMatches'] as num?)?.toInt();
      if (mounted) setState(() => _kundliLeft = left);
    } catch (_) {}
  }

  Future<void> _reload() async {
    _items.clear();
    _page = 1;
    _hasMore = true;
    _error = null;
    _needDetails = false;
    _loadLeft();
    try {
      final k = await MemberApi.instance.kundli();
      _needDetails = k['available'] != true && k['declared'] == null;
    } catch (_) {}
    await _more();
  }

  Future<void> _more() async {
    if (_loading || !_hasMore) return;
    setState(() => _loading = true);
    try {
      final p = await MemberApi.instance.matches(list: 'kundli', page: _page, limit: 10);
      if (!mounted) return;
      setState(() {
        _items.addAll(p.items);
        _total = p.total;
        _hasMore = p.hasMore;
        _page++;
      });
    } catch (e) {
      if (mounted) setState(() => _error = _errText(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const JsAppBar(title: 'Kundli Matches'),
      body: RefreshIndicator(
        color: Js.red,
        onRefresh: _reload,
        child: NotificationListener<ScrollNotification>(
          onNotification: (n) {
            if (n.metrics.pixels > n.metrics.maxScrollExtent - 600) _more();
            return false;
          },
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 8, 20, 24), children: [
            if (_kundliLeft == 0 && !_needDetails) ...[
              const Text('Unlock these matches with Kundli Milan!',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: Js.ink)),
              const SizedBox(height: 6),
              const Text(
                  'Get detailed Kundli matching reports with Guna match score, Manglik & Bhakoot dosh analysis and more.',
                  style: TextStyle(fontSize: 13.5, color: Js.text, height: 1.35)),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  height: 36,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: Js.red,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
                    ),
                    onPressed: () async {
                      final bought = await context.push<bool>('/packs?type=kundli');
                      if (bought == true) _loadLeft();
                    },
                    child:
                        const Text('Get Kundli Milan', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
              const SizedBox(height: 16),
            ] else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(color: Js.lavender, borderRadius: BorderRadius.circular(14)),
                child: Row(children: [
                  const Icon(Icons.auto_awesome, color: Js.purple),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      _needDetails
                          ? 'Add your birth details to see members whose kundli matches yours.'
                          : 'Members from your matches with 18 or more of 36 gunas, best first.',
                      style: const TextStyle(fontSize: 14, color: Js.ink, height: 1.35),
                    ),
                  ),
                ]),
              ),
            if (_needDetails) ...[
              const SizedBox(height: 16),
              JsButton('Create Horoscope', onPressed: () async {
                await context.push('/edit-horoscope?for=kundli');
                if (mounted) _reload();
              }),
            ],
            const SizedBox(height: 12),
            if (_items.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text('$_total ${_total == 1 ? 'match' : 'matches'}', style: Js.small),
              ),
            for (var i = 0; i < _items.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: SizedBox(
                  height: 560,
                  child: PhotoCard(
                    key: ValueKey(_items[i].id),
                    m: _items[i],
                    onTap: () => openProfile(context, [for (final x in _items) x.id], i),
                    actions: CardActions(
                      m: _items[i],
                      onGone: () => setState(() => _items.removeAt(i)),
                    ),
                  ),
                ),
              ),
            if (_loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator(color: Js.red)),
              ),
            if (!_loading && _items.isEmpty && !_needDetails)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 40),
                child: Text(_error ?? 'No kundli matches yet. Members need birth details for a match.',
                    textAlign: TextAlign.center, style: Js.body),
              ),
          ]),
        ),
      ),
    );
  }
}
