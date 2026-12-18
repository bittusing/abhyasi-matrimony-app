import 'package:flutter/material.dart';

import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../widgets/js_form.dart';

/// Pick up to three questions, answer each one, save. Pops with the saved prompts.
class PromptsScreen extends StatefulWidget {
  final PromptsData data;

  /// Open straight on this question's answer, as the "Edit" link of one prompt does.
  final String? editKey;

  const PromptsScreen({super.key, required this.data, this.editKey});

  /// Opens the screen and returns the saved prompts, or null when the member went back.
  static Future<List<Prompt>?> open(BuildContext context, PromptsData data, {String? editKey}) => Navigator.of(context)
      .push<List<Prompt>>(MaterialPageRoute(builder: (_) => PromptsScreen(data: data, editKey: editKey)));

  @override
  State<PromptsScreen> createState() => _PromptsScreenState();
}

class _PromptsScreenState extends State<PromptsScreen> {
  static const _maxLength = 200;

  late final List<String> _picked = widget.data.prompts.map((p) => p.key).toList();
  late final Map<String, TextEditingController> _answers = {
    for (final p in widget.data.prompts) p.key: TextEditingController(text: p.answer),
  };

  /// -1 is the question list; 0.. is the answer page of `_picked[_step]`.
  int _step = -1;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final i = widget.editKey == null ? -1 : _picked.indexOf(widget.editKey!);
    if (i >= 0) _step = i;
  }

  @override
  void dispose() {
    for (final c in _answers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controller(String key) => _answers.putIfAbsent(key, TextEditingController.new);

  void _toggle(String key) {
    setState(() {
      if (_picked.remove(key)) return;
      if (_picked.length >= widget.data.max) {
        jsToast(context, 'You can pick up to ${widget.data.max} questions');
        return;
      }
      _picked.add(key);
    });
  }

  void _back() {
    if (_step >= 0 && widget.editKey == null) {
      setState(() => _step--);
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _next() async {
    if (_step >= 0) {
      final text = _controller(_picked[_step]).text.trim();
      if (text.length < 2) {
        jsToast(context, 'Please write at least 2 characters');
        return;
      }
    }
    // Editing one prompt saves right away; otherwise go through every picked question.
    final last = widget.editKey != null || _step == _picked.length - 1;
    if (!last) {
      setState(() => _step++);
      return;
    }
    await _save();
  }

  Future<void> _save() async {
    final missing = _picked.indexWhere((k) => _controller(k).text.trim().length < 2);
    if (missing >= 0) {
      setState(() => _step = missing);
      jsToast(context, 'Please answer this one too');
      return;
    }
    setState(() => _saving = true);
    try {
      final saved = await MemberApi.instance.savePrompts([
        for (final k in _picked) Prompt(k, widget.data.questions[k] ?? '', _controller(k).text.trim()),
      ]);
      if (!mounted) return;
      jsToast(context, saved.isEmpty ? 'Prompts removed' : 'Prompts saved');
      Navigator.of(context).pop(saved);
    } catch (e) {
      if (mounted) {
        jsToast(context, e is ApiException ? e.message : 'Could not save your prompts. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final answering = _step >= 0;
    return PopScope(
      canPop: !answering || widget.editKey != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: JsAppBar(title: answering ? 'Answer prompt' : 'Prompts', onBack: _back),
        body: answering ? _answerPage(_picked[_step]) : _questionList(),
        bottomNavigationBar: SafeArea(
          minimum: const EdgeInsets.fromLTRB(18, 8, 18, 14),
          child: JsButton(
            answering
                ? (widget.editKey != null || _step == _picked.length - 1 ? 'Save' : 'Next')
                : (_picked.isEmpty ? 'Save' : 'Next'),
            busy: _saving,
            onPressed: !answering && _picked.isEmpty && widget.data.prompts.isEmpty
                ? null
                : (!answering && _picked.isEmpty ? _save : _next),
          ),
        ),
      ),
    );
  }

  Widget _questionList() {
    final max = widget.data.max;
    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 24), children: [
      Text('Pick up to $max questions', style: Js.h2),
      const SizedBox(height: 4),
      Text('${_picked.length} of $max picked. Your answers show on your profile.', style: Js.small),
      const SizedBox(height: 14),
      for (final entry in widget.data.questions.entries) ...[
        _QuestionTile(
          text: entry.value,
          order: _picked.indexOf(entry.key) + 1,
          onTap: () => _toggle(entry.key),
        ),
        const SizedBox(height: 10),
      ],
    ]);
  }

  Widget _answerPage(String key) {
    final controller = _controller(key);
    return ListView(padding: const EdgeInsets.fromLTRB(18, 12, 18, 24), children: [
      if (widget.editKey == null)
        Text('Prompt ${_step + 1} of ${_picked.length}', style: Js.small.copyWith(fontWeight: FontWeight.w600)),
      const SizedBox(height: 8),
      Text(widget.data.questions[key] ?? '', style: Js.h2),
      const SizedBox(height: 16),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: controller,
        builder: (context, value, _) => TextField(
          controller: controller,
          autofocus: true,
          minLines: 4,
          maxLines: 7,
          maxLength: _maxLength,
          textCapitalization: TextCapitalization.sentences,
          style: const TextStyle(fontSize: 16, color: Js.ink, height: 1.4),
          decoration: InputDecoration(
            hintText: 'Write your answer',
            hintStyle: const TextStyle(color: Js.muted),
            counterText: '${value.text.length}/$_maxLength',
            counterStyle: TextStyle(color: value.text.length >= _maxLength ? Js.red : Js.muted),
            filled: true,
            fillColor: Colors.white,
            contentPadding: const EdgeInsets.all(14),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Js.chipLine)),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Js.red, width: 1.4)),
          ),
        ),
      ),
      const SizedBox(height: 6),
      const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline_rounded, size: 16, color: Js.muted),
        SizedBox(width: 6),
        Expanded(
          child: Text('Please do not share phone numbers, email or links here.', style: Js.small),
        ),
      ]),
    ]);
  }
}

class _QuestionTile extends StatelessWidget {
  final String text;

  /// 1, 2 or 3 when picked, 0 when not
  final int order;
  final VoidCallback onTap;
  const _QuestionTile({required this.text, required this.order, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final on = order > 0;
    return Material(
      color: on ? Js.redSoft : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: on ? Js.red : Js.line, width: on ? 1.4 : 1),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          child: Row(children: [
            Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: 15, color: Js.ink, fontWeight: on ? FontWeight.w600 : FontWeight.w500)),
            ),
            const SizedBox(width: 10),
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? Js.red : Colors.white,
                border: Border.all(color: on ? Js.red : Js.chipLine, width: 1.6),
              ),
              child: on
                  ? Text('$order',
                      style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700))
                  : null,
            ),
          ]),
        ),
      ),
    );
  }
}
