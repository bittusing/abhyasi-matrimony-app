import 'package:flutter/material.dart';

import '../../services/member_api.dart';
import '../../theme/js.dart';
import 'prompts_screen.dart';

/// The "Prompts!" card of Edit Profile: an invitation to add prompts, or the member's answers with Edit links.
class PromptsCard extends StatefulWidget {
  /// Called with the saved prompts after a change.
  final ValueChanged<List<Prompt>>? onChanged;

  /// Prompts already loaded; when null the card loads them itself.
  final PromptsData? initial;

  const PromptsCard({super.key, this.onChanged, this.initial});

  @override
  State<PromptsCard> createState() => _PromptsCardState();
}

class _PromptsCardState extends State<PromptsCard> {
  late PromptsData? _data = widget.initial;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    if (_data == null) _load();
  }

  Future<void> _load() async {
    try {
      final data = await MemberApi.instance.prompts();
      if (mounted) {
        setState(() {
          _data = data;
          _failed = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  Future<void> _open({String? editKey}) async {
    var data = _data;
    if (data == null) {
      await _load();
      data = _data;
      if (data == null) {
        if (mounted) jsToast(context, 'Could not load prompts. Please try again.');
        return;
      }
    }
    if (!mounted) return;
    final saved = await PromptsScreen.open(context, data, editKey: editKey);
    if (saved == null || !mounted) return;
    setState(() => _data = PromptsData(data!.questions, data.max, saved));
    widget.onChanged?.call(saved);
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null && !_failed) {
      return const SizedBox(
          height: 120, child: Center(child: CircularProgressIndicator(strokeWidth: 2.4, color: Js.red)));
    }
    final prompts = data?.prompts ?? const <Prompt>[];
    return Container(
      decoration: Js.card(radius: 18),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: prompts.isEmpty ? _invite() : _answers(prompts, data!),
    );
  }

  Widget _invite() {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: Js.redSoft, borderRadius: BorderRadius.circular(4)),
              child: const Text('New', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Js.red)),
            ),
            const SizedBox(height: 8),
            const Text('Prompts!', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: Js.ink)),
            const SizedBox(height: 4),
            const Text('Share fun facts, opinions, & so much more…',
                style: TextStyle(fontSize: 14.5, color: Js.text, height: 1.35)),
          ]),
        ),
        const SizedBox(width: 10),
        const SizedBox(width: 86, height: 78, child: CustomPaint(painter: _BubblesPainter())),
      ]),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        height: 46,
        child: FilledButton(
          onPressed: _open,
          style: FilledButton.styleFrom(
            backgroundColor: Js.red,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
          child: const Row(mainAxisSize: MainAxisSize.min, children: [
            Text('Add now', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
            SizedBox(width: 6),
            Icon(Icons.add_rounded, size: 20),
          ]),
        ),
      ),
    ]);
  }

  Widget _answers(List<Prompt> prompts, PromptsData data) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        const Expanded(
          child: Text('Prompts', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Js.ink)),
        ),
        if (prompts.length < data.max)
          TextButton.icon(
            onPressed: _open,
            style: TextButton.styleFrom(foregroundColor: Js.red, padding: const EdgeInsets.symmetric(horizontal: 6)),
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Add', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
      ]),
      for (var i = 0; i < prompts.length; i++) ...[
        if (i > 0) const Divider(height: 22, color: Js.line),
        if (i == 0) const SizedBox(height: 6),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(prompts[i].question.isEmpty ? (data.questions[prompts[i].key] ?? '') : prompts[i].question,
                  style: const TextStyle(fontSize: 13, color: Js.muted)),
              const SizedBox(height: 4),
              Text(prompts[i].answer, style: const TextStyle(fontSize: 15, color: Js.ink, height: 1.35)),
            ]),
          ),
          InkWell(
            onTap: () => _open(editKey: prompts[i].key),
            child: const Padding(
              padding: EdgeInsets.fromLTRB(10, 0, 2, 6),
              child: Text('Edit', style: Js.link),
            ),
          ),
        ]),
      ],
    ]);
  }
}

/// Two speech bubbles: the drawing of the prompts card.
class _BubblesPainter extends CustomPainter {
  const _BubblesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final back = Paint()..color = Color.lerp(Js.gold, Colors.white, 0.65)!;
    final front = Paint()..color = Js.redSoft;
    final edge = Paint()
      ..color = Js.red
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final dot = Paint()..color = Js.red;

    // Back bubble, top right
    final b = RRect.fromLTRBR(w * 0.38, 0, w, h * 0.5, const Radius.circular(12));
    canvas.drawRRect(b, back);
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.82, h * 0.48)
          ..lineTo(w * 0.92, h * 0.64)
          ..lineTo(w * 0.7, h * 0.48),
        back);
    final lines = Paint()
      ..color = Colors.white
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.5, h * 0.17), Offset(w * 0.88, h * 0.17), lines);
    canvas.drawLine(Offset(w * 0.5, h * 0.32), Offset(w * 0.76, h * 0.32), lines);

    // Front bubble, bottom left, with three dots
    final f = RRect.fromLTRBR(0, h * 0.34, w * 0.66, h * 0.86, const Radius.circular(12));
    final tail = Path()
      ..moveTo(w * 0.12, h * 0.84)
      ..lineTo(w * 0.06, h)
      ..lineTo(w * 0.28, h * 0.86)
      ..close();
    canvas.drawPath(tail, front);
    canvas.drawRRect(f, front);
    canvas.drawRRect(f, edge);
    for (var i = 0; i < 3; i++) {
      canvas.drawCircle(Offset(w * (0.18 + i * 0.15), h * 0.6), 3.6, dot);
    }
  }

  @override
  bool shouldRepaint(_BubblesPainter old) => false;
}
