import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../models/member_card.dart';
import '../../theme/js.dart';

/// One round button with its label, as on the cards and the profile page.
class RoundAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final Color iconColor;
  final double size;
  final Color labelColor;

  const RoundAction(this.icon, this.label,
      {super.key,
      this.onTap,
      this.color = const Color(0x66000000),
      this.iconColor = Colors.white,
      this.size = 56,
      this.labelColor = Colors.white});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(40),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white24),
          ),
          child: Icon(icon, color: iconColor, size: size * 0.45),
        ),
        const SizedBox(height: 6),
        Text(label,
            style: TextStyle(color: labelColor, fontSize: 13, fontWeight: FontWeight.w600)),
      ]),
    );
  }
}

/// A big photo card with the details on a dark fade and actions at the bottom.
class PhotoCard extends StatelessWidget {
  final MemberCard m;
  final VoidCallback? onTap;

  /// "Interest Received on 16 Dec" and similar, above the photo
  final String? header;
  final Widget actions;

  /// Extra line under the details, for example the phone number in a list
  final Widget? extra;
  final bool goldBorder;

  const PhotoCard(
      {super.key,
      required this.m,
      required this.actions,
      this.onTap,
      this.header,
      this.extra,
      this.goldBorder = false});

  @override
  Widget build(BuildContext context) {
    final url = m.photoUrl();
    final ribbon = m.isSpotlight
        ? 'Spotlight'
        : m.isNew
            ? 'Just Joined'
            : (m.gunas ?? 0) >= 18
                ? 'Kundli Match'
                : m.isCompatible
                ? 'Matches your preference'
                : null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          border: goldBorder ? Border.all(color: Js.gold, width: 3) : null,
          boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 14, offset: Offset(0, 4))],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(goldBorder ? 23 : 26),
          child: Stack(fit: StackFit.expand, children: [
            if (url != null)
              CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                // faces sit in the upper part of a portrait photo
                alignment: const Alignment(0, -0.4),
                placeholder: (_, __) => Container(color: const Color(0xFF2A2D35)),
                errorWidget: (_, __, ___) => _NoPhoto(m: m),
              )
            else
              _NoPhoto(m: m),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0, 0.18, 0.45, 1],
                  colors: [Color(0x66000000), Color(0x00000000), Color(0x00000000), Color(0xF2000000)],
                ),
              ),
            ),
            if (header != null)
              Positioned(
                left: 18,
                top: 16,
                right: 90,
                child: Text(header!,
                    style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            if (m.photoIds.length > 1 && !m.photosHidden)
              Positioned(
                right: 14,
                top: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: Colors.black45, borderRadius: BorderRadius.circular(20)),
                  child: Row(children: [
                    const Icon(Icons.photo_library_outlined, color: Colors.white, size: 18),
                    const SizedBox(width: 6),
                    Text('${m.photoIds.length}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                  ]),
                ),
              ),
            if (ribbon != null)
              Positioned(
                right: 0,
                top: 64,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  color: Colors.black54,
                  child: Text(ribbon,
                      style: const TextStyle(
                          color: Colors.white, fontStyle: FontStyle.italic, fontWeight: FontWeight.w600)),
                ),
              ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(18, 0, 18, 0),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      if (m.goldBadge) ...[const _Badge('Gold'), const SizedBox(width: 8)],
                      if (m.activityText != null)
                        Text(m.activityText!,
                            style: const TextStyle(color: Colors.white, fontSize: 15.5)),
                    ]),
                    const SizedBox(height: 6),
                    Row(children: [
                      Flexible(
                        child: Text(
                          '${m.displayName}${m.age == null ? '' : ', ${m.age}'}',
                          style: const TextStyle(
                              color: Colors.white, fontSize: 28, fontWeight: FontWeight.w700, letterSpacing: -0.3),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (m.isVerified) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.verified, color: Color(0xFF4FA3F7), size: 22),
                      ],
                    ]),
                    const SizedBox(height: 6),
                    if (m.line1.isNotEmpty) _line(m.line1),
                    if (m.line2.isNotEmpty) _line(m.line2),
                    if (m.labels['qualification'] != null || m.gunasText != null)
                      _line([m.labels['qualification'], m.gunasText].whereType<String>().join(' · ')),
                    if (extra != null) extra!,
                  ]),
                ),
                if (m.managedByText != null)
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(top: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 7),
                    color: Colors.white12,
                    child: Text(m.managedByText!,
                        style: const TextStyle(
                            color: Colors.white, fontStyle: FontStyle.italic, fontSize: 14)),
                  ),
                Padding(padding: const EdgeInsets.fromLTRB(10, 14, 10, 16), child: actions),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _line(String s) => Padding(
        padding: const EdgeInsets.only(top: 3),
        child: Text(s,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 17)),
      );
}

class _Badge extends StatelessWidget {
  final String text;
  const _Badge(this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: const Color(0xFFB8862B),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF3D27A)),
        ),
        child: Text(text,
            style: const TextStyle(color: Colors.white, fontSize: 12.5, fontWeight: FontWeight.w700)),
      );
}

class _NoPhoto extends StatelessWidget {
  final MemberCard m;
  const _NoPhoto({required this.m});

  @override
  Widget build(BuildContext context) => Container(
        color: const Color(0xFF3A3D46),
        alignment: const Alignment(0, -0.35),
        child: Icon(m.gender == 'M' ? Icons.person : Icons.person_2,
            size: 150, color: Colors.white.withValues(alpha: 0.18)),
      );
}
