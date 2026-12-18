import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../member/widgets/js_form.dart';
import '../../services/api_client.dart';
import '../../theme/js.dart';

/// Privacy Policy or Terms & Conditions, the same text admins edit in the admin panel and the website shows.
/// Loads GET /settings/legal/:key (Markdown), keeps the last good copy for offline use, and falls back to a
/// short built-in note with the support address when neither is available.
class LegalPageScreen extends StatefulWidget {
  final String keyName; // 'privacy' or 'terms'

  /// Loads the page from the server; replaceable in tests.
  final Future<Map<String, dynamic>> Function(String key)? fetch;
  const LegalPageScreen({super.key, required this.keyName, this.fetch});

  @override
  State<LegalPageScreen> createState() => _LegalPageScreenState();
}

class _LegalPageScreenState extends State<LegalPageScreen> {
  _LegalDoc? _doc;
  bool _loading = true;
  bool _offline = false;

  String get _cacheKey => 'legal_${widget.keyName}';
  String get _defaultTitle => widget.keyName == 'terms' ? 'Terms & Conditions' : 'Privacy Policy';

  @override
  void initState() {
    super.initState();
    _load();
  }

  static Future<Map<String, dynamic>> _fromServer(String key) =>
      ApiClient().get<Map<String, dynamic>>('/settings/legal/$key');

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    try {
      final res = await (widget.fetch ?? _fromServer)(widget.keyName);
      final data = (res['data'] ?? res) as Map<String, dynamic>;
      final doc = _LegalDoc.fromJson(data, _defaultTitle);
      if (doc.content.trim().isEmpty) throw StateError('empty');
      await prefs.setString(_cacheKey, jsonEncode(data));
      if (mounted) {
        setState(() {
          _doc = doc;
          _loading = false;
          _offline = false;
        });
      }
    } catch (_) {
      _LegalDoc? cached;
      try {
        final raw = prefs.getString(_cacheKey);
        if (raw != null) cached = _LegalDoc.fromJson(jsonDecode(raw) as Map<String, dynamic>, _defaultTitle);
      } catch (_) {}
      if (mounted) {
        setState(() {
          _doc = cached ?? _LegalDoc.builtIn(_defaultTitle);
          _loading = false;
          _offline = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final doc = _doc;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: JsAppBar(title: doc?.title ?? _defaultTitle),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: Js.red))
          : RefreshIndicator(
              color: Js.red,
              onRefresh: _load,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 36),
                children: [
                  if (doc!.updatedAt != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Text('Last updated on ${DateFormat('d MMM yyyy').format(doc.updatedAt!.toLocal())}',
                          style: const TextStyle(fontSize: 13, color: Js.muted)),
                    ),
                  if (_offline)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(color: Js.redSoft, borderRadius: BorderRadius.circular(8)),
                      child: const Text('You seem to be offline. Showing the last saved copy; pull down to refresh.',
                          style: TextStyle(fontSize: 13, color: Js.text, height: 1.35)),
                    ),
                  ..._MarkdownLite.render(doc.content),
                ],
              ),
            ),
    );
  }
}

class _LegalDoc {
  final String title;
  final String content;
  final DateTime? updatedAt;
  const _LegalDoc(this.title, this.content, this.updatedAt);

  factory _LegalDoc.fromJson(Map<String, dynamic> json, String fallbackTitle) => _LegalDoc(
        (json['title'] ?? '').toString().trim().isEmpty ? fallbackTitle : json['title'].toString(),
        (json['content'] ?? '').toString(),
        DateTime.tryParse((json['updatedAt'] ?? '').toString()),
      );

  factory _LegalDoc.builtIn(String title) => _LegalDoc(
        title,
        '## $title\n\nWe could not load the latest $title right now. Please check your internet connection and '
        'pull down to try again.\n\nYou can also read it at [abhyasimatrimony.com](https://www.abhyasimatrimony.com) '
        'or write to us at [abhyasihelpdesk@gmail.com](mailto:abhyasihelpdesk@gmail.com).',
        null,
      );
}

/// Renders the small Markdown subset the admin editor produces: ## and ### headings, "- " / "* " lists,
/// numbered lists, paragraphs, **bold** and [text](url) links (http, mailto, tel).
class _MarkdownLite {
  static const _h2 = TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: Js.ink, height: 1.3);
  static const _h3 = TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Js.ink, height: 1.35);
  static const _body = TextStyle(fontSize: 15, color: Js.text, height: 1.5);

  static List<Widget> render(String markdown) {
    final out = <Widget>[];
    final para = <String>[];
    void flush() {
      if (para.isEmpty) return;
      out.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text.rich(TextSpan(children: _inline(para.join(' '), _body))),
      ));
      para.clear();
    }

    for (final raw in markdown.replaceAll('\r\n', '\n').split('\n')) {
      final line = raw.trimRight();
      final t = line.trimLeft();
      if (t.isEmpty) {
        flush();
      } else if (t.startsWith('### ')) {
        flush();
        out.add(Padding(
          padding: const EdgeInsets.only(top: 6, bottom: 8),
          child: Text.rich(TextSpan(children: _inline(t.substring(4), _h3))),
        ));
      } else if (t.startsWith('## ') || t.startsWith('# ')) {
        flush();
        out.add(Padding(
          padding: EdgeInsets.only(top: out.isEmpty ? 0 : 12, bottom: 10),
          child: Text.rich(TextSpan(children: _inline(t.substring(t.indexOf(' ') + 1), _h2))),
        ));
      } else if (t.startsWith('- ') || t.startsWith('* ') || RegExp(r'^\d+[.)] ').hasMatch(t)) {
        flush();
        final numbered = RegExp(r'^(\d+)[.)] ').firstMatch(t);
        final bullet = numbered != null ? '${numbered.group(1)}.' : '•';
        final text = numbered != null ? t.substring(numbered.end) : t.substring(2);
        final indent = (line.length - t.length) >= 2 ? 18.0 : 0.0;
        out.add(Padding(
          padding: EdgeInsets.only(left: 4 + indent, bottom: 7),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(width: numbered != null ? 24 : 16, child: Text(bullet, style: _body)),
              Expanded(child: Text.rich(TextSpan(children: _inline(text, _body)))),
            ],
          ),
        ));
      } else {
        para.add(t);
      }
    }
    flush();
    return out;
  }

  /// **bold** and [text](url) inside one line.
  static List<InlineSpan> _inline(String text, TextStyle base) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|\[([^\]]+)\]\(([^)\s]+)\)');
    var i = 0;
    for (final m in re.allMatches(text)) {
      if (m.start > i) spans.add(TextSpan(text: text.substring(i, m.start), style: base));
      if (m.group(1) != null) {
        spans.addAll(_inline(m.group(1)!, base.copyWith(fontWeight: FontWeight.w700, color: Js.ink)));
      } else {
        final url = m.group(3)!;
        spans.add(TextSpan(
          text: m.group(2),
          style: base.copyWith(color: Js.red, fontWeight: FontWeight.w600, decoration: TextDecoration.underline),
          recognizer: TapGestureRecognizer()..onTap = () => _open(url),
        ));
      }
      i = m.end;
    }
    if (i < text.length) spans.add(TextSpan(text: text.substring(i), style: base));
    return spans;
  }

  static Future<void> _open(String url) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !const {'http', 'https', 'mailto', 'tel'}.contains(uri.scheme)) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication).catchError((_) => false);
  }
}
