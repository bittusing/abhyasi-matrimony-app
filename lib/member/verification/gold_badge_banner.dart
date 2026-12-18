import 'package:flutter/material.dart';

import '../../theme/js.dart';
import 'gold_badge_icon.dart';
import 'verification_screen.dart';
import 'verification_service.dart';

/// The "Get a verified Gold Badge, stand out, and connect with more genuine profiles." card of Edit Profile.
/// It loads the member's request itself and changes its text while the request is checked, rejected or approved.
/// Tapping it opens [VerificationScreen]; [onChanged] runs when the member comes back from it.
class GoldBadgeBanner extends StatefulWidget {
  final EdgeInsetsGeometry margin;
  final VoidCallback? onChanged;
  const GoldBadgeBanner({super.key, this.margin = EdgeInsets.zero, this.onChanged});

  @override
  State<GoldBadgeBanner> createState() => _GoldBadgeBannerState();
}

class _GoldBadgeBannerState extends State<GoldBadgeBanner> {
  BadgeStatus? _status;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final s = await VerificationService.instance.status();
      if (mounted) setState(() => _status = s);
    } catch (_) {
      // Offline or an older server: show the invitation.
      if (mounted) setState(() => _status = const BadgeStatus());
    }
  }

  Future<void> _open() async {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const VerificationScreen()));
    await _load();
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final s = _status ?? const BadgeStatus();
    const grey = TextStyle(fontSize: 15, color: Color(0xFF4B5160), height: 1.4);
    const link = TextStyle(fontSize: 15, color: Js.red, fontWeight: FontWeight.w500, height: 1.4);
    final InlineSpan text = switch (s.status) {
      'pending' => const TextSpan(children: [
          TextSpan(text: 'Your ID proof is being checked', style: link),
          TextSpan(text: '. You will get the Gold Badge once it is approved.', style: grey),
        ]),
      'verified' => const TextSpan(children: [
          TextSpan(text: 'You have the verified Gold Badge', style: link),
          TextSpan(text: '. Members see it next to your name.', style: grey),
        ]),
      'rejected' => const TextSpan(children: [
          TextSpan(text: 'Your ID proof was not approved', style: link),
          TextSpan(text: '. Tap to see why and send it again.', style: grey),
        ]),
      _ => const TextSpan(children: [
          TextSpan(text: 'Get a verified Gold Badge', style: link),
          TextSpan(text: ', stand out, and connect with more genuine profiles.', style: grey),
        ]),
    };
    return Padding(
      padding: widget.margin,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: _open,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
            child: Row(
              children: [
                Expanded(child: Text.rich(text)),
                const SizedBox(width: 14),
                const GoldBadgeIcon(size: 38),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
