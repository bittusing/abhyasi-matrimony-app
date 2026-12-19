import 'package:flutter/material.dart';
import '../../services/api_client.dart';
import '../../theme/js.dart';

/// Why a member is reported, with the server's value and the words the member sees.
enum ReportReason {
  abusive('abusive', 'Abusive or offensive'),
  fake('fake', 'Fake profile'),
  money('money', 'Asking for money'),
  inappropriatePhoto('inappropriate_photo', 'Inappropriate photo'),
  harassment('harassment', 'Harassment'),
  other('other', 'Something else');

  const ReportReason(this.value, this.label);
  final String value;
  final String label;
}

/// One report as POST /api/report takes it. [where] is `profile` or `chat`.
class ReportRequest {
  final String targetUserId;
  final ReportReason reason;
  final String details;
  final String where;
  final String? messageId;

  const ReportRequest(
      {required this.targetUserId, required this.reason, this.details = '', this.where = 'profile', this.messageId});

  Map<String, dynamic> toJson() => {
        'targetUserId': targetUserId,
        'reason': reason.value,
        if (details.trim().isNotEmpty) 'details': details.trim(),
        'context': where,
        if (messageId != null) 'messageId': messageId,
      };
}

/// Sends a report and returns the server's thank-you message.
typedef ReportSubmit = Future<String> Function(ReportRequest request);

/// What the member chose in the sheet once the report went through.
class ReportDone {
  final ReportReason reason;
  final String message;
  const ReportDone(this.reason, this.message);
}

/// The Report sheet: a reason, optional details, then Submit.
class ReportSheet extends StatefulWidget {
  static const maxDetails = 500;

  final String name;
  final String targetUserId;
  final String where;
  final String? messageId;
  final ReportSubmit submit;

  const ReportSheet(
      {super.key,
      required this.name,
      required this.targetUserId,
      required this.submit,
      this.where = 'profile',
      this.messageId});

  /// Opens the sheet; gives back the reason and the server's message when the report was sent.
  static Future<ReportDone?> show(BuildContext context,
          {required String name,
          required String targetUserId,
          required ReportSubmit submit,
          String where = 'profile',
          String? messageId}) =>
      showModalBottomSheet<ReportDone>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
        builder: (_) =>
            ReportSheet(name: name, targetUserId: targetUserId, submit: submit, where: where, messageId: messageId),
      );

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  final _details = TextEditingController();
  ReportReason? _reason;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _details.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final reason = _reason;
    if (reason == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final message = await widget.submit(ReportRequest(
          targetUserId: widget.targetUserId,
          reason: reason,
          details: _details.text,
          where: widget.where,
          messageId: widget.messageId));
      if (mounted) Navigator.pop(context, ReportDone(reason, message));
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Something went wrong. Please try again.');
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final message = widget.messageId != null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Report ${widget.name}', style: Js.h2),
            const SizedBox(height: 6),
            Text(
                message
                    ? 'Tell us what is wrong with this message. ${widget.name} will not know who reported it.'
                    : 'Tell us what is wrong. ${widget.name} will not know who reported them.',
                style: Js.small),
            const SizedBox(height: 10),
            for (final r in ReportReason.values)
              InkWell(
                key: ValueKey('reason-${r.value}'),
                borderRadius: BorderRadius.circular(10),
                onTap: _busy ? null : () => setState(() => _reason = r),
                child: Semantics(
                  selected: _reason == r,
                  inMutuallyExclusiveGroup: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(children: [
                      Icon(_reason == r ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                          color: _reason == r ? Js.red : Js.muted, size: 22),
                      const SizedBox(width: 14),
                      Expanded(child: Text(r.label, style: Js.body.copyWith(color: Js.ink))),
                    ]),
                  ),
                ),
              ),
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('report-details'),
              controller: _details,
              enabled: !_busy,
              minLines: 2,
              maxLines: 4,
              maxLength: ReportSheet.maxDetails,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Add details (optional)',
                hintStyle: const TextStyle(color: Js.muted),
                filled: true,
                fillColor: const Color(0xFFF1F3F6),
                contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 4),
              Text(_error!, style: const TextStyle(color: Js.red, fontSize: 13.5)),
            ],
            const SizedBox(height: 14),
            JsButton('Submit', busy: _busy, onPressed: _reason == null ? null : _submit),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                  onPressed: _busy ? null : () => Navigator.pop(context),
                  child: const Text('Cancel', style: TextStyle(color: Js.muted))),
            ),
          ]),
        ),
      ),
    );
  }
}
