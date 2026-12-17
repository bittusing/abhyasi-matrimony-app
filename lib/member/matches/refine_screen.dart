import 'dart:async';
import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';

/// "Refine": categories on the left, options with their counts on the right, APPLY at the bottom.
/// Returns the new filters, or null when closed.
class RefineScreen extends StatefulWidget {
  final String list;
  final Map<String, dynamic> filters;
  const RefineScreen({super.key, required this.list, required this.filters});

  @override
  State<RefineScreen> createState() => _RefineScreenState();
}

class _RefineScreenState extends State<RefineScreen> {
  final _api = MemberApi.instance;
  late Map<String, dynamic> _filters = _copy(widget.filters);
  FilterFacets? _facets;
  String? _selected;
  String? _error;
  bool _counting = false;
  Timer? _debounce;
  int _request = 0;

  static Map<String, dynamic> _copy(Map<String, dynamic> f) => {
        for (final e in f.entries)
          e.key: e.value is List
              ? [...e.value as List]
              : e.value is Map
                  ? {...e.value as Map}
                  : e.value
      };

  @override
  void initState() {
    super.initState();
    _count();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _count() async {
    final request = ++_request;
    setState(() => _counting = true);
    try {
      final f = await _api.matchFilters(list: widget.list, filters: _clean());
      if (!mounted || request != _request) return;
      setState(() {
        _facets = f;
        _error = null;
        _selected ??= f.groups.isEmpty ? null : f.groups.first.key;
      });
    } on ApiException catch (e) {
      if (mounted && request == _request) setState(() => _error = e.message);
    } finally {
      if (mounted && request == _request) setState(() => _counting = false);
    }
  }

  void _changed() {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), _count);
  }

  Map<String, dynamic> _clean() => {
        for (final e in _filters.entries)
          if (e.value is List ? (e.value as List).isNotEmpty : e.value is Map ? (e.value as Map).isNotEmpty : e.value != null)
            e.key: e.value
      };

  bool _isSet(FilterGroup g) {
    if (g.isRange) return g.fields.any((f) => _filters[f.key] is Map);
    final v = _filters[g.key];
    if (v is List) return v.isNotEmpty;
    if (v is Map) return v.values.any((x) => x != null);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final facets = _facets;
    final group = facets?.groups.where((g) => g.key == _selected).firstOrNull;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        elevation: 0,
        leading: IconButton(icon: const Icon(Icons.close), onPressed: () => Navigator.pop(context)),
        titleSpacing: 0,
        title: Row(children: [
          const Text('Refine', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: Js.ink)),
          const SizedBox(width: 12),
          if (facets != null)
            Text('${facets.total} ${facets.total == 1 ? 'Match' : 'Matches'}', style: const TextStyle(fontSize: 14.5, color: Js.muted)),
          if (_counting) ...[
            const SizedBox(width: 10),
            const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          ],
        ]),
      ),
      body: facets == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator(color: Js.red)
                  : TextButton(onPressed: _count, child: Text('$_error\nTap to try again', textAlign: TextAlign.center)))
          : Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Container(
                width: 134,
                color: const Color(0xFFEDEEF0),
                child: ListView(padding: const EdgeInsets.only(bottom: 90), children: [
                  for (final g in facets.groups) _railItem(g),
                ]),
              ),
              Expanded(child: group == null ? const SizedBox() : _pane(group)),
            ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: () => Navigator.pop(context, _clean()),
              style: FilledButton.styleFrom(
                  backgroundColor: Js.red,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4))),
              child: const Text('APPLY', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, letterSpacing: 0.6)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _railItem(FilterGroup g) {
    final sel = g.key == _selected;
    return InkWell(
      onTap: () => setState(() => _selected = g.key),
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(
          color: sel ? Colors.white : null,
          border: const Border(bottom: BorderSide(color: Color(0xFFDCDEE2), width: 0.8)),
        ),
        child: Row(children: [
          Expanded(
            child: Text(g.title,
                style: TextStyle(
                    fontSize: 13.5,
                    height: 1.25,
                    color: const Color(0xFF34495E),
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
          ),
          if (_isSet(g))
            Container(width: 8, height: 8, decoration: const BoxDecoration(color: Js.red, shape: BoxShape.circle)),
        ]),
      ),
    );
  }

  Widget _pane(FilterGroup g) {
    final reset = Align(
      alignment: Alignment.centerRight,
      child: TextButton(
        onPressed: _isSet(g)
            ? () {
                _filters.remove(g.key);
                _changed();
              }
            : null,
        child: Text(g.isRange ? 'RESET' : 'CLEAR',
            style: const TextStyle(fontSize: 14, color: Js.muted, fontWeight: FontWeight.w500, letterSpacing: 0.6)),
      ),
    );
    if (g.isRange) {
      // Each field is its own filter: {"age": {"min": 25, "max": 30}}
      Widget select(FilterRangeField f, String name) {
        final range = Map<String, dynamic>.from((_filters[f.key] as Map?) ?? const {});
        final min = (range['min'] as num?)?.toInt();
        final max = (range['max'] as num?)?.toInt();
        final options = f.options.where((o) {
          final v = int.tryParse(o.value);
          if (v == null) return true;
          return name == 'min' ? max == null || v <= max : min == null || v >= min;
        });
        return DropdownButtonFormField<String>(
          key: ValueKey('${f.key}-$name-${range[name]}'),
          initialValue: range[name]?.toString(),
          isExpanded: true,
          decoration: InputDecoration(
            labelText: name == 'min' ? 'Minimum ${f.title.toLowerCase()}' : 'Maximum ${f.title.toLowerCase()}',
            labelStyle: const TextStyle(color: Js.muted),
            focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Js.red)),
          ),
          items: [
            const DropdownMenuItem<String>(value: null, child: Text('Any')),
            for (final o in options) DropdownMenuItem(value: o.value, child: Text(o.label)),
          ],
          onChanged: (v) {
            range[name] = v == null ? null : num.tryParse(v);
            range.removeWhere((_, x) => x == null);
            if (range.isEmpty) {
              _filters.remove(f.key);
            } else {
              _filters[f.key] = range;
            }
            _changed();
          },
        );
      }

      return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 90), children: [
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: g.fields.any((f) => _filters[f.key] != null)
                ? () {
                    for (final f in g.fields) {
                      _filters.remove(f.key);
                    }
                    _changed();
                  }
                : null,
            child: const Text('RESET',
                style: TextStyle(fontSize: 14, color: Js.muted, fontWeight: FontWeight.w500, letterSpacing: 0.6)),
          ),
        ),
        for (final f in g.fields) ...[
          if (g.fields.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(f.title, style: Js.h3),
            ),
          select(f, 'min'),
          const SizedBox(height: 12),
          select(f, 'max'),
          const SizedBox(height: 22),
        ],
      ]);
    }
    final chosen = ((_filters[g.key] as List?) ?? const []).map((e) => '$e').toSet();
    String? lastGroup;
    return ListView(padding: const EdgeInsets.only(bottom: 90), children: [
      reset,
      _optionRow('All', null, chosen.isEmpty, () {
        _filters.remove(g.key);
        _changed();
      }),
      for (final o in g.options) ...[
        if (o.group != null && o.group != lastGroup) ...[
          Builder(builder: (_) {
            lastGroup = o.group;
            return Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Text(o.group!, style: const TextStyle(fontWeight: FontWeight.w700, color: Js.muted)),
            );
          }),
        ],
        _optionRow(o.label, o.count, chosen.contains(o.value), () {
          final list = [...chosen];
          list.contains(o.value) ? list.remove(o.value) : list.add(o.value);
          _filters[g.key] = list;
          _changed();
        }),
      ],
    ]);
  }

  Widget _optionRow(String label, int? count, bool checked, VoidCallback onTap) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 9, 14, 9),
          child: Row(children: [
            Expanded(
              child: Text.rich(TextSpan(children: [
                TextSpan(text: label, style: const TextStyle(fontSize: 15, color: Color(0xFF3A3F47))),
                if (count != null)
                  TextSpan(text: '  $count', style: const TextStyle(fontSize: 14, color: Color(0xFF8A9099))),
              ])),
            ),
            SizedBox(
              width: 22,
              height: 22,
              child: Checkbox(
                value: checked,
                onChanged: (_) => onTap(),
                activeColor: Js.red,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.compact,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(3)),
                side: const BorderSide(color: Color(0xFF9EA4AE), width: 1.4),
              ),
            ),
          ]),
        ),
      );
}
