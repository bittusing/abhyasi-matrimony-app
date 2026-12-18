import 'dart:io';

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../services/api_client.dart';
import '../../theme/js.dart';
import '../widgets/js_form.dart' show JsAppBar;
import 'gold_badge_icon.dart';
import 'verification_service.dart';

/// "Verify your profile": the member sends a photo of an ID proof (and a selfie if they like) and gets the
/// verified Gold Badge once an admin approves it. Shows the request's state: waiting, approved or rejected.
class VerificationScreen extends StatefulWidget {
  const VerificationScreen({super.key});

  @override
  State<VerificationScreen> createState() => _VerificationScreenState();
}

class _VerificationScreenState extends State<VerificationScreen> {
  final _service = VerificationService.instance;
  BadgeStatus? _status;
  String? _error;
  String? _docType;
  File? _docFile;
  File? _selfieFile;
  String? _uploading; // "doc" or "selfie" while it uploads
  bool _docSent = false; // an ID proof is stored on the server for the next request
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final s = await _service.status();
      if (!mounted) return;
      setState(() {
        _status = s;
        _docType ??= s.docType ?? (s.docTypes.isNotEmpty ? s.docTypes.first.value : null);
        // After a rejection the old proof is still stored, so it can be sent again unchanged.
        _docSent = s.docUrl != null && !s.isVerified;
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  Future<void> _pick(String kind) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const SizedBox(height: 10),
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined, color: Js.ink),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: Js.ink),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (source == null) return;
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2000,
      maxHeight: 2000,
      imageQuality: 88,
      preferredCameraDevice: kind == 'selfie' ? CameraDevice.front : CameraDevice.rear,
    );
    if (picked == null || !mounted) return;
    final file = File(picked.path);
    setState(() => _uploading = kind);
    try {
      await _service.upload(kind, file);
      if (!mounted) return;
      setState(() {
        if (kind == 'doc') {
          _docFile = file;
          _docSent = true;
        } else {
          _selfieFile = file;
        }
      });
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    } finally {
      if (mounted) setState(() => _uploading = null);
    }
  }

  Future<void> _submit() async {
    if (_docType == null) return jsToast(context, 'Please choose which ID proof you are sending.');
    if (!_docSent) return jsToast(context, 'Please add a photo of your ID proof first.');
    setState(() => _sending = true);
    try {
      final s = await _service.submit(_docType!);
      if (!mounted) return;
      setState(() => _status = s);
      jsToast(context, 'Sent. We will check it soon.');
    } on ApiException catch (e) {
      if (mounted) jsToast(context, e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return Scaffold(
      backgroundColor: Js.greyBg,
      appBar: const JsAppBar(title: 'Verify your profile'),
      body: s == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator(color: Js.red)
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_error!, textAlign: TextAlign.center, style: Js.body),
                      const SizedBox(height: 12),
                      TextButton(onPressed: _load, child: const Text('Try again')),
                    ]),
            )
          : RefreshIndicator(
              color: Js.red,
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 28),
                children: [
                  _header(s),
                  const SizedBox(height: 12),
                  if (s.isPending) _pending(s) else if (s.isVerified) _verified() else _form(s),
                ],
              ),
            ),
    );
  }

  Widget _card({required Widget child}) => Container(
        padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
        child: child,
      );

  Widget _header(BadgeStatus s) {
    Widget point(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 21, color: Js.text),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 15, color: Js.text, height: 1.35))),
          ]),
        );
    return _card(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Row(children: [
          Expanded(
            child: Text('Get a verified Gold Badge',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600, color: Js.ink)),
          ),
          GoldBadgeIcon(size: 40),
        ]),
        const SizedBox(height: 4),
        const Text('Stand out, and connect with more genuine profiles.',
            style: TextStyle(fontSize: 15, color: Js.muted, height: 1.35)),
        point(Icons.workspace_premium_outlined, 'A gold badge next to your name on your profile and in matches'),
        point(Icons.handshake_outlined, 'Members trust and respond more to verified profiles'),
        point(Icons.lock_outline, 'Your ID proof is only seen by our team, never by other members'),
      ]),
    );
  }

  Widget _pending(BadgeStatus s) => _card(
        child: Column(children: [
          const Icon(Icons.hourglass_top_rounded, size: 44, color: Js.gold),
          const SizedBox(height: 12),
          const Text('Your ID proof is being checked',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Js.ink)),
          const SizedBox(height: 6),
          const Text(
            'We usually check it within 1–2 working days. You will get a notification and an email when it is done.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: Js.muted, height: 1.4),
          ),
          if (s.docTypeLabel != null) ...[
            const SizedBox(height: 14),
            Text('Sent: ${s.docTypeLabel}', style: const TextStyle(fontSize: 14.5, color: Js.text)),
          ],
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            _thumb(network: s.docUrl, label: 'ID proof'),
            if (s.selfieUrl != null) ...[const SizedBox(width: 12), _thumb(network: s.selfieUrl, label: 'Selfie')],
          ]),
        ]),
      );

  Widget _verified() => _card(
        child: const Column(children: [
          GoldBadgeIcon(size: 56),
          SizedBox(height: 10),
          Text('You are verified',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600, color: Js.ink)),
          SizedBox(height: 6),
          Text('Members now see the Gold Badge next to your name.',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Js.muted, height: 1.4)),
        ]),
      );

  Widget _form(BadgeStatus s) {
    final busy = _uploading != null || _sending;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (s.isRejected) ...[
        Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(color: Js.redSoft, borderRadius: BorderRadius.circular(14)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.info_outline, color: Js.red, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(
                        text: 'Your ID proof was not approved. ',
                        style: TextStyle(fontWeight: FontWeight.w600, color: Js.ink)),
                    TextSpan(
                        text: (s.reason ?? '').isEmpty ? 'Please send a clear photo again.' : 'Reason: ${s.reason}'),
                  ]),
                  style: const TextStyle(fontSize: 14.5, color: Js.text, height: 1.4)),
            ),
          ]),
        ),
        const SizedBox(height: 12),
      ],
      _card(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('1. Choose your ID proof',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Js.ink)),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final d in s.docTypes)
              ChoiceChip(
                label: Text(d.label),
                selected: _docType == d.value,
                onSelected: busy ? null : (_) => setState(() => _docType = d.value),
                showCheckmark: false,
                selectedColor: Js.redSoft,
                backgroundColor: Colors.white,
                side: BorderSide(color: _docType == d.value ? Js.red : Js.chipLine),
                labelStyle:
                    TextStyle(fontSize: 14, color: _docType == d.value ? Js.red : Js.text, fontWeight: FontWeight.w500),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              ),
          ]),
          const SizedBox(height: 22),
          const Text('2. Add a photo of it',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: Js.ink)),
          const SizedBox(height: 4),
          const Text('The name and photo on the card should be easy to read.',
              style: TextStyle(fontSize: 14, color: Js.muted)),
          const SizedBox(height: 12),
          Row(children: [
            _slot('doc', 'ID proof', _docFile, _docFile == null && _docSent ? s.docUrl : null),
            const SizedBox(width: 12),
            _slot('selfie', 'Selfie (optional)', _selfieFile, _selfieFile == null ? s.selfieUrl : null),
          ]),
          const SizedBox(height: 22),
          JsButton('Send for verification', busy: _sending, onPressed: busy ? null : _submit),
        ]),
      ),
    ]);
  }

  /// A tile to add (or change) one photo.
  Widget _slot(String kind, String label, File? local, String? network) {
    final has = local != null || network != null;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _uploading != null || _sending ? null : () => _pick(kind),
        child: Container(
          height: 140,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: has ? Colors.white : const Color(0xFFF4F4F6),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Js.line),
          ),
          child: Stack(fit: StackFit.expand, children: [
            if (local != null)
              Image.file(local, fit: BoxFit.cover)
            else if (network != null)
              Image.network(network, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const SizedBox())
            else
              Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(kind == 'doc' ? Icons.badge_outlined : Icons.face_retouching_natural_outlined,
                    size: 32, color: Js.muted),
                const SizedBox(height: 8),
                Text(label, style: const TextStyle(fontSize: 13.5, color: Js.text, fontWeight: FontWeight.w500)),
              ]),
            if (has)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: Container(
                  color: const Color(0x99000000),
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: const Text('Change',
                      textAlign: TextAlign.center, style: TextStyle(color: Colors.white, fontSize: 12.5)),
                ),
              ),
            if (_uploading == kind)
              Container(
                color: const Color(0x88FFFFFF),
                child: const Center(child: CircularProgressIndicator(color: Js.red, strokeWidth: 2.5)),
              ),
          ]),
        ),
      ),
    );
  }

  Widget _thumb({String? network, required String label}) => Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Container(
            width: 110,
            height: 90,
            color: const Color(0xFFF4F4F6),
            child: network == null
                ? const Icon(Icons.description_outlined, color: Js.muted)
                : Image.network(network,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const Icon(Icons.description_outlined, color: Js.muted)),
          ),
        ),
        const SizedBox(height: 4),
        Text(label, style: const TextStyle(fontSize: 12.5, color: Js.muted)),
      ]);
}
