import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../models/profile_models.dart';
import '../../providers/lookup_provider.dart';
import '../../services/api_client.dart';
import '../../services/profile_service.dart';
import '../../services/settings_service.dart';
import '../../theme/js.dart';

/// "Tell us what you're looking for": partner preferences in sections that open and close,
/// one page per field, and a Search button that saves them and shows the matches.
/// The search bar on the Matches tab opens this same page, as in the reference app.
/// Data: GET partner preferences, PATCH /preference (same as the website).
class PartnerPrefsScreen extends StatefulWidget {
  const PartnerPrefsScreen({super.key});

  @override
  State<PartnerPrefsScreen> createState() => _PartnerPrefsScreenState();
}

/// One field: a range (min/max) or a list of choices.
class _Field {
  final String key;
  final String label;
  final IconData icon;
  final String section;
  final List<LookupOption> Function(LookupProvider) options;
  final bool range;
  final String unit;
  const _Field(this.key, this.label, this.icon, this.section, this.options, {this.range = false, this.unit = ''});
}

final _fields = <_Field>[
  _Field('age', 'Age range', Icons.cake_outlined, 'Basic Details', (l) => l.ageOptions, range: true, unit: 'years'),
  _Field('height', 'Height range', Icons.straighten, 'Basic Details', (l) => l.heightOptions, range: true),
  _Field('country', 'Current Location', Icons.location_on_outlined, 'Basic Details', (l) => l.countries),
  _Field('residentialStatus', 'Residential Status', Icons.home_outlined, 'Basic Details', (l) => l.residentialStatuses),
  _Field('maritalStatus', 'Marital Status', Icons.favorite_border, 'Basic Details', (l) => l.maritalStatuses),
  _Field('education', 'Education', Icons.school_outlined, 'Education & Occupation', (l) => l.highestEducation),
  _Field('occupation', 'Occupation', Icons.work_outline, 'Education & Occupation', (l) => l.occupations),
  _Field('income', 'Income range', Icons.currency_rupee, 'Education & Occupation', (l) => l.incomeOptions, range: true),
  _Field('religion', 'Religion', Icons.temple_hindu_outlined, 'Religion and Ethnicity', (l) => l.religions),
  _Field('caste', 'Caste', Icons.people_outline, 'Religion and Ethnicity', (l) => l.castes),
  _Field('motherTongue', 'Mother Tongue', Icons.translate, 'Religion and Ethnicity', (l) => l.motherTongues),
  _Field('manglik', 'Manglik Status', Icons.brightness_5_outlined, 'Religion and Ethnicity', (l) => l.manglik),
  _Field('horoscope', 'Horoscope', Icons.auto_awesome_outlined, 'Religion and Ethnicity', (l) => l.horoscopes),
];

const _sections = ['Basic Details', 'Education & Occupation', 'Religion and Ethnicity'];

class _PartnerPrefsScreenState extends State<PartnerPrefsScreen> {
  final _profile = ProfileService();
  final _api = ApiClient();

  /// key -> {min, max} for ranges, key -> List<String> for choices.
  final Map<String, Map<String, String?>> _ranges = {};
  final Map<String, List<String>> _lists = {};
  String _open = _sections.first;
  bool _loading = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final lookup = context.read<LookupProvider>();
    try {
      await lookup.loadLookupData();
      final res = await _profile.getPartnerPreferences();
      if (res['status'] == 'success' && res['data'] is Map) {
        final d = Map<String, dynamic>.from(res['data'] as Map);
        for (final k in ['age', 'height', 'income']) {
          if (d[k] is Map) _ranges[k] = {'min': d[k]['min']?.toString(), 'max': d[k]['max']?.toString()};
        }
        _lists['country'] = _multi(d['countries'] ?? d['country']);
        _lists['residentialStatus'] = _multi(d['residentialStatus']);
        _lists['occupation'] = _multi(d['occupation']);
        _lists['motherTongue'] = _multi(d['motherTongue']);
        _lists['religion'] = _multi(d['religions'] ?? d['religion']);
        _lists['maritalStatus'] = _multi(d['maritalStatuses'] ?? d['maritalStatus']);
        _lists['caste'] = _multi(d['caste'] ?? d['casts']);
        _lists['education'] = _multi(d['education'] ?? d['educations']);
        _lists['horoscope'] = _multi(d['horoscope'] ?? d['horoscopes']);
        _lists['manglik'] = _multi(d['manglik']);
      }
    } catch (_) {
      // No preferences yet: start empty.
    }
    if (mounted) setState(() => _loading = false);
  }

  static List<String> _multi(dynamic v) {
    if (v == null) return [];
    if (v is List) return v.map((e) => e?.toString() ?? '').where((e) => e.isNotEmpty).toList();
    if (v is String) return v.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    return [v.toString()];
  }

  String _labelOf(List<LookupOption> opts, String? v) {
    if (v == null) return '';
    for (final o in opts) {
      if (o.value.toString() == v) return o.label;
    }
    return v;
  }

  String? _summary(_Field f, LookupProvider l) {
    final opts = f.options(l);
    if (f.range) {
      final r = _ranges[f.key];
      if (r == null || (r['min'] == null && r['max'] == null)) return null;
      final a = _labelOf(opts, r['min']), b = _labelOf(opts, r['max']);
      if (a.isEmpty) return 'Up to $b';
      if (b.isEmpty) return 'From $a';
      return f.key == 'age' ? '$a-$b Years' : '$a - $b';
    }
    final list = _lists[f.key] ?? const [];
    if (list.isEmpty) return null;
    return list.map((v) => _labelOf(opts, v)).join(', ');
  }

  bool get _casteOn => SettingsService.settings.value.castePreference;

  Map<String, dynamic> _payload() {
    final p = <String, dynamic>{};
    _ranges.forEach((k, r) {
      final m = <String, num>{};
      final a = num.tryParse(r['min'] ?? ''), b = num.tryParse(r['max'] ?? '');
      if (a != null) m['min'] = a;
      if (b != null) m['max'] = b;
      if (m.isNotEmpty) p[k] = m;
    });
    // Empty list = "Open to All": send [] so a cleared selection is cleared on the server too.
    _lists.forEach((k, v) => p[k] = v);
    // Caste preference can be switched off in the admin panel: then no caste is asked for or sent.
    if (!_casteOn) p.remove('caste');
    return p;
  }

  Future<void> _search() async {
    final body = _payload();
    if (body.isEmpty) {
      jsToast(context, 'Please set at least one preference');
      return;
    }
    setState(() => _saving = true);
    try {
      final res = await _api.patch<Map<String, dynamic>>('/preference', body: body);
      final ok = res['status'] == 'success' || res['code'] == 'CH200';
      if (!mounted) return;
      if (!ok) {
        jsToast(context, res['message']?.toString() ?? 'Could not save your preferences');
      } else if (context.canPop()) {
        context.pop(true);
      } else {
        context.go('/');
      }
    } catch (e) {
      if (mounted) jsToast(context, e.toString().replaceAll(RegExp(r'^(Exception|ApiException):\s*'), ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _edit(_Field f) async {
    final l = context.read<LookupProvider>();
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => _FieldEditor(
        field: f,
        options: f.options(l),
        range: Map.of(_ranges[f.key] ?? {'min': null, 'max': null}),
        selected: List.of(_lists[f.key] ?? const []),
        onDone: (range, list) {
          if (f.range) {
            _ranges[f.key] = range;
          } else {
            _lists[f.key] = list;
          }
        },
      ),
    ));
    if (changed == true && mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final l = context.watch<LookupProvider>();
    return Scaffold(
      backgroundColor: Colors.white,
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFEDE6FB), Color(0xFFF7F3FD), Colors.white],
            stops: [0, 0.45, 1],
          ),
        ),
        child: SafeArea(
          child: Stack(children: [
            if (_loading)
              const Center(child: CircularProgressIndicator(color: Js.red))
            else
              ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 110), children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: IconButton(
                    padding: EdgeInsets.zero,
                    tooltip: 'Back',
                    icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Js.ink),
                    onPressed: () => context.canPop() ? context.pop() : context.go('/'),
                  ),
                ),
                const SizedBox(height: 4),
                const Text("Tell us what you're\nlooking for",
                    style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Js.ink, height: 1.25)),
                const SizedBox(height: 22),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Js.redSoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Js.red.withValues(alpha: 0.7)),
                    ),
                    child: const Text('Current Preferences',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: Js.ink)),
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(children: [
                    for (final s in _sections) _section(s, l),
                  ]),
                ),
              ]),
            if (!_loading)
              Positioned(
                left: 20,
                right: 20,
                bottom: 16,
                child: SizedBox(
                  height: 54,
                  child: FilledButton(
                    onPressed: _saving ? null : _search,
                    style: FilledButton.styleFrom(
                      backgroundColor: Js.red,
                      disabledBackgroundColor: Js.red.withValues(alpha: 0.6),
                      shape: const StadiumBorder(),
                      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                        : const Text('Search', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _section(String name, LookupProvider l) {
    final open = _open == name;
    final rows = _fields.where((f) => f.section == name && (f.key != 'caste' || _casteOn)).toList();
    return Column(children: [
      InkWell(
        onTap: () => setState(() => _open = open ? '' : name),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(children: [
            Expanded(
                child: Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Js.ink))),
            Icon(open ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down, color: Js.ink, size: 28),
          ]),
        ),
      ),
      if (open)
        for (var i = 0; i < rows.length; i++) ...[
          const Divider(height: 1, color: Js.line),
          _row(rows[i], l),
        ],
      if (name != _sections.last) const Divider(height: 1, color: Js.line),
    ]);
  }

  Widget _row(_Field f, LookupProvider l) {
    final v = _summary(f, l);
    return InkWell(
      onTap: () => _edit(f),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(f.icon, size: 22, color: const Color(0xFF4A505C)),
                const SizedBox(width: 8),
                Text(f.label, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: Js.ink)),
              ]),
              const SizedBox(height: 6),
              Text(v ?? 'Not set',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 16, color: v == null ? Js.muted : Js.text)),
            ]),
          ),
          const Icon(Icons.chevron_right, color: Js.ink, size: 26),
        ]),
      ),
    );
  }
}

/// One field on its own page: a range slider or a set of chips, and an Okay button.
class _FieldEditor extends StatefulWidget {
  final _Field field;
  final List<LookupOption> options;
  final Map<String, String?> range;
  final List<String> selected;
  final void Function(Map<String, String?> range, List<String> list) onDone;

  const _FieldEditor(
      {required this.field, required this.options, required this.range, required this.selected, required this.onDone});

  @override
  State<_FieldEditor> createState() => _FieldEditorState();
}

class _FieldEditorState extends State<_FieldEditor> {
  late final List<LookupOption> _opts = _sorted();
  late RangeValues _rv;
  late final Set<String> _sel = widget.selected.toSet();
  String _q = '';

  List<LookupOption> _sorted() {
    final o = List.of(widget.options);
    if (widget.field.range) {
      o.sort((a, b) => (num.tryParse(a.value.toString()) ?? 0).compareTo(num.tryParse(b.value.toString()) ?? 0));
    }
    return o;
  }

  @override
  void initState() {
    super.initState();
    if (widget.field.range && _opts.isNotEmpty) {
      int idx(String? v, int fallback) {
        final i = _opts.indexWhere((o) => o.value.toString() == v);
        return i < 0 ? fallback : i;
      }

      _rv = RangeValues(idx(widget.range['min'], 0).toDouble(), idx(widget.range['max'], _opts.length - 1).toDouble());
    } else {
      _rv = const RangeValues(0, 0);
    }
  }

  void _okay() {
    if (widget.field.range && _opts.isNotEmpty) {
      widget.onDone({
        'min': _opts[_rv.start.round()].value.toString(),
        'max': _opts[_rv.end.round()].value.toString(),
      }, const []);
    } else {
      widget.onDone(const {}, _sel.toList());
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.field;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Js.ink),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(f.section.toUpperCase(),
            style: const TextStyle(
                fontSize: 13.5, letterSpacing: 2.2, fontWeight: FontWeight.w600, color: Color(0xFF5F6673))),
      ),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 4, 20, 24), children: [
        Text(f.range ? f.label.replaceFirst(' range', ' Range') : f.label,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: Js.ink)),
        const SizedBox(height: 14),
        if (f.range) ..._rangeBody(f) else ..._chipsBody(),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            height: 54,
            child: FilledButton(
              onPressed: _okay,
              style: FilledButton.styleFrom(
                backgroundColor: Js.red,
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              child: const Text('Okay', style: TextStyle(color: Colors.white)),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _rangeBody(_Field f) {
    if (_opts.length < 2) return [const Text('No options available', style: Js.small)];
    final a = _opts[_rv.start.round()].label, b = _opts[_rv.end.round()].label;
    return [
      Text('Selected ${f.label.toLowerCase()}', style: const TextStyle(fontSize: 16, color: Js.text)),
      const SizedBox(height: 6),
      Text('$a to $b${f.unit.isEmpty ? '' : ' ${f.unit}'}',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: Js.ink)),
      const SizedBox(height: 24),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          activeTrackColor: Js.red,
          inactiveTrackColor: const Color(0xFFE3E5E9),
          thumbColor: Colors.white,
          overlayColor: Js.red.withValues(alpha: 0.12),
          trackHeight: 6,
          rangeThumbShape: const RoundRangeSliderThumbShape(enabledThumbRadius: 12, elevation: 2),
        ),
        child: RangeSlider(
          values: _rv,
          min: 0,
          max: (_opts.length - 1).toDouble(),
          divisions: _opts.length - 1,
          onChanged: (v) => setState(() => _rv = v),
        ),
      ),
    ];
  }

  List<Widget> _chipsBody() {
    final long = _opts.length > 15;
    final shown = _opts.where((o) => _q.isEmpty || o.label.toLowerCase().contains(_q.toLowerCase())).toList();
    Widget chip(String label, bool on, VoidCallback tap) => Material(
          color: on ? Js.redSoft : Colors.white,
          shape: StadiumBorder(
              side: BorderSide(color: on ? Js.red.withValues(alpha: 0.6) : const Color(0xFFD3D7DE), width: 1.2)),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: tap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Flexible(child: Text(label, style: const TextStyle(fontSize: 16, color: Js.text))),
                const SizedBox(width: 6),
                Icon(on ? Icons.check : Icons.add, size: 20, color: on ? Js.red : const Color(0xFF6B7280)),
              ]),
            ),
          ),
        );
    return [
      if (long) ...[
        TextField(
          onChanged: (v) => setState(() => _q = v),
          decoration: InputDecoration(
            hintText: 'Search',
            prefixIcon: const Icon(Icons.search),
            isDense: true,
            filled: true,
            fillColor: Js.greyBg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 14),
      ],
      Wrap(spacing: 8, runSpacing: 10, children: [
        if (_q.isEmpty) chip('Open to All', _sel.isEmpty, () => setState(_sel.clear)),
        for (final o in shown)
          chip(o.label, _sel.contains(o.value.toString()), () {
            final v = o.value.toString();
            setState(() => _sel.contains(v) ? _sel.remove(v) : _sel.add(v));
          }),
      ]),
    ];
  }
}
