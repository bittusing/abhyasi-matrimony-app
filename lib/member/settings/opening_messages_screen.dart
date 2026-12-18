import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../theme/js.dart';

/// Opening Messages: a message that goes with every interest you send, and one with every interest
/// you accept. Laid out like the reference app: light blue top, paper plane, two cards with a switch.
class OpeningMessagesScreen extends StatefulWidget {
  const OpeningMessagesScreen({super.key});

  @override
  State<OpeningMessagesScreen> createState() => _OpeningMessagesScreenState();
}

class _OpeningMessagesScreenState extends State<OpeningMessagesScreen> {
  final _api = ApiClient();
  Map<String, Map<String, dynamic>>? _data;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Map<String, Map<String, dynamic>> _read(Map<String, dynamic> j) => {
        for (final e in ((j['data'] as Map?) ?? const {}).entries)
          if (e.value is Map) '${e.key}': (e.value as Map).cast<String, dynamic>()
      };

  Future<void> _load() async {
    try {
      final j = await _api.get<Map<String, dynamic>>('account/openingMessages');
      if (mounted) {
        setState(() {
          _data = _read(j);
          _error = null;
        });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  /// Saves one message; returns false (and shows why) when the server says no.
  Future<bool> _save(String kind, Map<String, dynamic> change) async {
    final old = _data;
    setState(() => _data = {
          ...?_data,
          kind: {...?_data?[kind], ...change},
        });
    try {
      final j = await _api.patch<Map<String, dynamic>>('account/openingMessages', body: {kind: change});
      if (mounted) setState(() => _data = _read(j));
      return true;
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _data = old);
        jsToast(context, e.message);
      }
      return false;
    }
  }

  Future<void> _edit(String kind) async {
    final saved = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => _MessageEditor(kind: kind, initial: '${_data?[kind]?['text'] ?? ''}'),
    ));
    if (saved == null || !mounted) return;
    if (await _save(kind, {'text': saved, 'on': saved.trim().isNotEmpty}) && mounted) {
      jsToast(context, saved.trim().isEmpty ? 'Message removed' : 'Message saved');
    }
  }

  Future<void> _toggle(String kind, bool on) async {
    final text = '${_data?[kind]?['text'] ?? ''}'.trim();
    if (on && text.isEmpty) return _edit(kind);
    await _save(kind, {'on': on});
  }

  @override
  Widget build(BuildContext context) {
    final d = _data;
    return Scaffold(
      backgroundColor: Colors.white,
      extendBodyBehindAppBar: true,
      appBar: AppBar(backgroundColor: Colors.transparent, surfaceTintColor: Colors.transparent, elevation: 0),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment(0, 0.1),
            colors: [Color(0xFFDCEBFB), Colors.white],
          ),
        ),
        child: SafeArea(
          child: ListView(padding: const EdgeInsets.fromLTRB(20, 56, 20, 30), children: [
            Transform.rotate(
              angle: -0.35,
              alignment: Alignment.centerLeft,
              child: const Align(
                alignment: Alignment.centerLeft,
                child: Icon(Icons.send_rounded, size: 46, color: Color(0xFF2FA8F0)),
              ),
            ),
            const SizedBox(height: 18),
            const Text('Opening Messages',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Js.ink, height: 1.2)),
            const SizedBox(height: 8),
            const Text('Send a message with every interest & acceptance - get more replies',
                style: TextStyle(fontSize: 16, color: Js.text, height: 1.4)),
            const SizedBox(height: 26),
            if (_error != null && d == null)
              Column(children: [
                Text(_error!, style: Js.body, textAlign: TextAlign.center),
                TextButton(onPressed: _load, child: const Text('Try again', style: TextStyle(color: Js.red))),
              ])
            else if (d == null)
              const Padding(padding: EdgeInsets.all(40), child: Center(child: CircularProgressIndicator(color: Js.red)))
            else ...[
              _card('interest', 'Message with Interest', 'This message will be sent along with all your interests', d),
              const SizedBox(height: 16),
              _card('acceptance', 'Message with Acceptance',
                  "This message will be sent when you accept someone's interest", d),
            ],
          ]),
        ),
      ),
    );
  }

  Widget _card(String kind, String title, String sub, Map<String, Map<String, dynamic>> d) {
    final on = d[kind]?['on'] == true;
    final text = '${d[kind]?['text'] ?? ''}'.trim();
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 12, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 14, offset: Offset(0, 4))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, color: Js.ink))),
          Switch(
            value: on,
            onChanged: (v) => _toggle(kind, v),
            activeThumbColor: Js.red,
            activeTrackColor: const Color(0xFFF7B9C2),
            inactiveThumbColor: Colors.white,
            inactiveTrackColor: const Color(0xFFD5D9DF),
            trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
          ),
        ]),
        Text(sub, style: const TextStyle(fontSize: 14.5, color: Js.text, height: 1.35)),
        if (text.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Js.greyBg, borderRadius: BorderRadius.circular(10)),
            child: Text(text,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 14, color: Js.ink, height: 1.4)),
          ),
        ],
        const SizedBox(height: 10),
        InkWell(
          onTap: () => _edit(kind),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(text.isEmpty ? 'Create Now' : 'Edit',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Js.red)),
              const SizedBox(width: 6),
              const Icon(Icons.arrow_forward, size: 16, color: Js.red),
            ]),
          ),
        ),
      ]),
    );
  }
}

const _templates = {
  'interest': [
    'Namaste! I came across your profile and liked it. I would be happy to know more about you and your family.',
    'Hello! Our values and interests seem to match. If you feel the same, please accept my interest.',
    'Hi! I am also an abhyasi and liked your profile. Looking forward to hearing from you.',
  ],
  'acceptance': [
    'Thank you for your interest. I would be happy to know more about you. Let us talk.',
    'Namaste! Thank you for reaching out. Please tell me a little about yourself and your family.',
    'Hi! I liked your profile too. Looking forward to talking with you.',
  ],
};

/// Write or pick the message. Pops with the text (empty removes it), or null when nothing changed.
class _MessageEditor extends StatefulWidget {
  const _MessageEditor({required this.kind, required this.initial});
  final String kind, initial;

  @override
  State<_MessageEditor> createState() => _MessageEditorState();
}

class _MessageEditorState extends State<_MessageEditor> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final interest = widget.kind == 'interest';
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: ListView(padding: const EdgeInsets.fromLTRB(20, 0, 20, 24), children: [
        Text(interest ? 'Message with Interest' : 'Message with Acceptance',
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, color: Js.ink, height: 1.2)),
        const SizedBox(height: 6),
        Text(
            interest
                ? 'This message is sent in chat with every interest you send.'
                : 'This message is sent in chat when you accept an interest.',
            style: const TextStyle(fontSize: 14.5, color: Js.text, height: 1.35)),
        const SizedBox(height: 18),
        TextField(
          controller: _text,
          maxLength: 500,
          minLines: 5,
          maxLines: 8,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(fontSize: 16, color: Js.ink, height: 1.4),
          decoration: InputDecoration(
            hintText: 'Write your message',
            filled: true,
            fillColor: Js.greyBg,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 14),
        const Text('Or pick one', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Js.ink)),
        const SizedBox(height: 10),
        for (final t in _templates[widget.kind]!)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Material(
              color: _text.text == t ? Js.redSoft : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: _text.text == t ? Js.red : Js.line),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _text.text = t),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Text(t, style: const TextStyle(fontSize: 14.5, color: Js.text, height: 1.4)),
                ),
              ),
            ),
          ),
      ]),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: JsButton('Save', onPressed: () => Navigator.of(context).pop(_text.text.trim())),
        ),
      ),
    );
  }
}
