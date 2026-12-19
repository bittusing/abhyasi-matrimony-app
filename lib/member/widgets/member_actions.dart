import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../models/member_card.dart';
import '../../providers/member_provider.dart';
import '../../services/api_client.dart';
import '../../services/member_api.dart';
import '../../theme/js.dart';
import '../member_shell.dart';
import 'report_sheet.dart';

/// How a report ended: not sent, sent, or sent and the member was blocked too.
enum ReportOutcome { cancelled, reported, blocked }

/// What a member can do with another member, the same rules as on the website.
class MemberActions {
  static final _api = MemberApi.instance;

  static Future<bool> _run(BuildContext context, Future<void> Function() action, {String? done}) async {
    try {
      await action();
      if (done != null && context.mounted) jsToast(context, done);
      if (context.mounted) context.read<MemberProvider>().refreshCounts();
      return true;
    } on ApiException catch (e) {
      if (!context.mounted) return false;
      final d = e.details;
      if (d is Map && (d['upgradeRequired'] == true || d['redirectToMembership'] == true)) {
        await showUpgrade(context, '${d['msg'] ?? e.message}');
      } else {
        jsToast(context, e.message);
      }
      return false;
    }
  }

  static Future<bool> sendInterest(BuildContext context, MemberCard m) async {
    final ok = await _run(context, () => _api.sendInterest(m.id), done: 'Interest sent');
    if (ok) m.sentInterest = 'new';
    return ok;
  }

  static Future<bool> cancelInterest(BuildContext context, MemberCard m) async {
    final ok = await _run(context, () => _api.cancelInterest(m.id), done: 'Interest cancelled');
    if (ok) m.sentInterest = null;
    return ok;
  }

  /// Uses one Super Interest from the plan after the member agrees.
  static Future<bool> sendSuperInterest(BuildContext context, MemberCard m) async {
    final member = context.read<MemberProvider>();
    // What is left in the plan and in bought packs together.
    int left;
    try {
      final r = await _api.addonPacks();
      left = (((r['balances'] as Map?) ?? const {})['superInterests'] as num?)?.toInt() ?? 0;
    } on ApiException catch (e) {
      if (context.mounted) jsToast(context, e.message);
      return false;
    }
    if (!context.mounted) return false;
    if (left <= 0) {
      final buy = await context.push<bool>('/packs?type=superInterest');
      if (buy != true || !context.mounted) return false;
      return sendSuperInterest(context, m);
    }
    final yes = await confirmSpend(context,
        title: 'Send a Super Interest?',
        text: 'Your interest is shown first to ${m.displayName}, with a special badge.',
        left: '$left Super ${left == 1 ? 'Interest' : 'Interests'} left');
    if (yes != true || !context.mounted) return false;
    final ok = await _run(context, () => _api.sendInterest(m.id, superInterest: true), done: 'Super Interest sent');
    if (ok) {
      m.sentInterest = 'new';
      m.isSuperSent = true;
      member.refreshPlan();
    }
    return ok;
  }

  /// Reminds the member about an interest they have not answered yet (once a day; free 1, plan 3 per interest).
  static Future<bool> remind(BuildContext context, MemberCard m) async {
    final next = m.nextReminderAt;
    if ((m.remindersLeft ?? 1) > 0 && next != null && next.isAfter(DateTime.now())) {
      jsToast(context, 'You can send the next reminder after ${DateFormat('d MMM, h:mm a').format(next.toLocal())}');
      return false;
    }
    Map<String, dynamic>? r;
    final ok = await _run(context, () async => r = await _api.remind(m.id));
    if (ok && r != null) {
      m.remindersLeft = (r!['remindersLeft'] as num?)?.toInt() ?? 0;
      m.nextReminderAt = DateTime.tryParse('${r!['nextReminderAt']}');
      m.reminderCount = (r!['reminderCount'] as num?)?.toInt() ?? m.reminderCount + 1;
      if (context.mounted) jsToast(context, '${r!['message'] ?? 'Reminder sent'}');
    }
    return ok;
  }

  static Future<bool> answer(BuildContext context, MemberCard m, {required bool accept}) async {
    final ok = await _run(context, () => _api.answerInterest(m.id, accept: accept),
        done: accept ? 'Interest accepted. You can now chat.' : 'Interest declined');
    if (ok) m.receivedInterest = accept ? 'accept' : 'reject';
    return ok;
  }

  static Future<bool> toggleShortlist(BuildContext context, MemberCard m) async {
    final on = !m.isShortlisted;
    final ok = await _run(context, () => _api.shortlist(m.id, on),
        done: on ? 'Added to your shortlist' : 'Removed from your shortlist');
    if (ok) m.isShortlisted = on;
    return ok;
  }

  static Future<bool> ignore(BuildContext context, MemberCard m) async {
    final ok = await _run(context, () => _api.ignore(m.id, true), done: 'You will not see ${m.displayName} again');
    if (ok) m.isIgnored = true;
    return ok;
  }

  static Future<bool> block(BuildContext context, String id, String name, bool on, {String? reason}) =>
      _run(context, () => _api.block(id, on, reason: reason), done: on ? '$name is blocked' : '$name is unblocked');

  /// What blocking does, said the same way everywhere.
  static const blockText =
      "They won't be able to see your profile or message you. You can unblock from Settings → Ignored & Blocked Profiles.";

  /// Asks before blocking: true when the member chose Block.
  static Future<bool> confirmBlock(BuildContext context, String name,
      {String? title, String yes = 'Block', String no = 'Cancel'}) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(title ?? 'Block $name?'),
        content: const Text(blockText),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(d, false), child: Text(no, style: const TextStyle(color: Js.muted))),
          TextButton(
              onPressed: () => Navigator.pop(d, true),
              child: Text(yes, style: const TextStyle(color: Js.red, fontWeight: FontWeight.w700))),
        ],
      ),
    );
    return ok == true;
  }

  /// Blocks [id] after the member agrees.
  static Future<bool> blockWithConfirm(BuildContext context, String id, String name, {String? reason}) async {
    if (!await confirmBlock(context, name) || !context.mounted) return false;
    return block(context, id, name, true, reason: reason);
  }

  /// Opens the Report sheet; after a report, offers to block too unless [canBlock] is false (already blocked).
  /// [where] is `profile` or `chat`; [messageId] is the reported chat message.
  static Future<ReportOutcome> report(BuildContext context, String id, String name,
      {String where = 'profile', String? messageId, bool canBlock = true}) async {
    final done = await ReportSheet.show(context,
        name: name, targetUserId: id, where: where, messageId: messageId, submit: (r) => _api.report(r.toJson()));
    if (done == null || !context.mounted) return ReportOutcome.cancelled;
    jsToast(context, done.message);
    if (!canBlock) return ReportOutcome.reported;
    final yes = await confirmBlock(context, name, title: 'Also block $name?', no: 'Not now');
    if (!yes || !context.mounted) return ReportOutcome.reported;
    return await block(context, id, name, true, reason: done.reason.value)
        ? ReportOutcome.blocked
        : ReportOutcome.reported;
  }

  static Future<bool> requestPhoto(BuildContext context, String id) =>
      _run(context, () => _api.requestPhoto(id), done: 'Photo requested');

  /// Opens the conversation when the plan or an accepted interest allows it.
  static Future<void> chat(BuildContext context, String id, String name) async {
    try {
      final r = await _api.canChat(id);
      if (!context.mounted) return;
      if (r['canChat'] == true || r['alreadyInitiated'] == true) {
        context.push('/chat/$id?name=${Uri.encodeComponent(name)}');
        return;
      }
      final reason = '${r['reason'] ?? ''}';
      if (reason == 'not_in_plan' || reason == 'membership_expired') {
        await showUpgrade(context, '${r['message'] ?? 'Upgrade to start a chat.'}');
      } else {
        jsToast(context, '${r['message'] ?? 'You cannot chat with this member.'}');
      }
    } on ApiException catch (e) {
      if (context.mounted) jsToast(context, e.message);
    }
  }

  static Future<bool?> confirmSpend(BuildContext context,
      {required String title, required String text, required String left}) {
    return showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: Js.h2),
            const SizedBox(height: 8),
            Text(text, style: Js.body),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: Js.lavender, borderRadius: BorderRadius.circular(10)),
              child: Text(left, style: const TextStyle(fontWeight: FontWeight.w600, color: Js.purple)),
            ),
            const SizedBox(height: 20),
            JsButton('Yes, continue', onPressed: () => Navigator.pop(context, true)),
            const SizedBox(height: 8),
            Center(
              child: TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Not now', style: TextStyle(color: Js.muted))),
            ),
          ]),
        ),
      ),
    );
  }

  static Future<void> showUpgrade(BuildContext context, String message) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(color: Js.redSoft, shape: BoxShape.circle),
              child: const Icon(Icons.workspace_premium_outlined, color: Js.red, size: 30),
            ),
            const SizedBox(height: 14),
            const Text('Upgrade your membership', style: Js.h2),
            const SizedBox(height: 8),
            Text(message, style: Js.body, textAlign: TextAlign.center),
            const SizedBox(height: 22),
            JsButton('View plans', onPressed: () {
              Navigator.pop(sheet);
              while (context.canPop()) {
                context.pop();
              }
              MemberShell.tab.value = 3;
            }),
            const SizedBox(height: 6),
            TextButton(
                onPressed: () => Navigator.pop(sheet), child: const Text('Not now', style: TextStyle(color: Js.muted))),
          ]),
        ),
      ),
    );
  }
}
