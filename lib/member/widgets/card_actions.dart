import 'package:flutter/material.dart';
import '../../models/member_card.dart';
import '../../theme/js.dart';
import 'member_actions.dart';
import 'photo_card.dart';

/// The row of round buttons under a match card. It changes with the state of the interest.
class CardActions extends StatefulWidget {
  final MemberCard m;

  /// Called when the card should leave the list (ignored, declined ...)
  final VoidCallback? onGone;

  /// In the "Sent" list a waiting interest gets Remind / Super Interest / Chat, like the reference app.
  final bool sentList;
  const CardActions({super.key, required this.m, this.onGone, this.sentList = false});

  @override
  State<CardActions> createState() => _CardActionsState();
}

class _CardActionsState extends State<CardActions> {
  bool _busy = false;

  Future<void> _do(Future<bool> Function() action, {bool removes = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final ok = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok && removes) widget.onGone?.call();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.m;
    final c = context;

    if (m.hasPendingInterestFromThem) {
      return Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        RoundAction(Icons.close, 'Decline',
            size: 60,
            color: const Color(0x88444444),
            onTap: () => _do(() => MemberActions.answer(c, m, accept: false), removes: true)),
        RoundAction(Icons.check, 'Accept Interest',
            size: 60, color: Js.green, onTap: () => _do(() => MemberActions.answer(c, m, accept: true))),
      ]);
    }

    final connected = m.isConnected;
    final sent = m.sentInterest == 'new';
    if (sent && widget.sentList) {
      final ready = m.canRemind;
      return Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
        RoundAction(ready ? Icons.notifications_none : Icons.notifications_paused_outlined,
            m.reminderCount > 0 && !ready ? 'Reminded' : 'Remind',
            color: ready ? const Color(0x66000000) : const Color(0x33000000),
            iconColor: ready ? Colors.white : Colors.white60,
            labelColor: ready ? Colors.white : Colors.white70,
            onTap: () => _do(() => MemberActions.remind(c, m))),
        RoundAction(Icons.favorite_border, m.isSuperSent ? 'Super Sent' : 'Super Interest',
            color: m.isSuperSent ? const Color(0x33000000) : const Color(0x66000000),
            onTap: m.isSuperSent ? null : () => _do(() => MemberActions.sendSuperInterest(c, m))),
        RoundAction(Icons.chat_bubble_outline, 'Chat', onTap: () => MemberActions.chat(c, m.id, m.displayName)),
      ]);
    }
    return Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
      if (connected)
        RoundAction(Icons.how_to_reg, 'Connected', color: Js.green, onTap: () {})
      else if (sent)
        RoundAction(Icons.done, m.isSuperSent ? 'Super Sent' : 'Interest Sent',
            color: const Color(0x66000000), onTap: () => _do(() => MemberActions.cancelInterest(c, m)))
      else
        RoundAction(Icons.forward_to_inbox_outlined, 'Interest',
            color: Js.red, onTap: () => _do(() => MemberActions.sendInterest(c, m))),
      RoundAction(m.isShortlisted ? Icons.star : Icons.star_border, 'Shortlist',
          iconColor: m.isShortlisted ? Js.gold : Colors.white,
          onTap: () => _do(() => MemberActions.toggleShortlist(c, m))),
      RoundAction(Icons.close, 'Ignore', onTap: () => _do(() => MemberActions.ignore(c, m), removes: true)),
      RoundAction(Icons.chat_bubble_outline, 'Chat',
          color: connected ? Js.green : const Color(0x66000000),
          onTap: () => MemberActions.chat(c, m.id, m.displayName)),
    ]);
  }
}
