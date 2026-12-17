import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../../theme/colors.dart';
import '../../utils/profile_utils.dart';

/// A button under a profile
class CardAction {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool highlighted;

  const CardAction(this.icon, this.label, this.onTap,
      {this.highlighted = false});
}

/// The photo of a member, or a drawing while there is none.
class MemberPhoto extends StatelessWidget {
  final String? url;
  final String? gender;

  const MemberPhoto({super.key, this.url, this.gender});

  @override
  Widget build(BuildContext context) {
    final placeholder =
        Image.asset(getGenderPlaceholder(gender), fit: BoxFit.cover);
    if (url == null) return placeholder;
    return CachedNetworkImage(
      imageUrl: url!,
      fit: BoxFit.cover,
      alignment: Alignment.topCenter,
      fadeInDuration: const Duration(milliseconds: 150),
      placeholder: (_, __) => placeholder,
      errorWidget: (_, __, ___) => placeholder,
    );
  }
}

/// One profile in a list of matches. [profile] comes from transformProfile.
class MatchCard extends StatelessWidget {
  final Map<String, dynamic> profile;
  final List<CardAction> actions;
  final VoidCallback onTap;

  const MatchCard({
    super.key,
    required this.profile,
    required this.onTap,
    this.actions = const [],
  });

  String _line(List<String> keys) => keys
      .map((key) => profile[key]?.toString() ?? '')
      .where((text) => text.isNotEmpty)
      .join('  •  ');

  @override
  Widget build(BuildContext context) {
    final age = profile['age'] ?? 0;
    final lines = [
      _line(['height', 'caste']),
      _line(['occupation', 'income']),
      _line(['qualification', 'maritalStatus']),
      _line(['location']),
    ].where((line) => line.isNotEmpty);

    return Card(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 14),
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AspectRatio(
              aspectRatio: 0.92,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MemberPhoto(
                      url: profile['imageUrl'], gender: profile['gender']),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.45, 1],
                        colors: [Colors.transparent, Color(0xD9000000)],
                      ),
                    ),
                  ),
                  if (profile['isPaid'] == true)
                    const Positioned(top: 12, left: 12, child: _PaidBadge()),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Flexible(
                            child: Text(
                              age > 0
                                  ? '${profile['name']}, $age'
                                  : '${profile['name']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (profile['isVerified'] == true) ...[
                            const SizedBox(width: 6),
                            const Icon(Icons.verified,
                                color: Color(0xFF60A5FA), size: 19),
                          ],
                        ]),
                        for (final line in lines)
                          Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(
                              line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Color(0xFFF1F5F9), fontSize: 13.5),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (actions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    for (final action in actions)
                      Expanded(child: _ActionButton(action)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaidBadge extends StatelessWidget {
  const _PaidBadge();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
            color: AppColors.accent, borderRadius: BorderRadius.circular(20)),
        child: const Text('Member',
            style: TextStyle(
                color: Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w700)),
      );
}

class _ActionButton extends StatelessWidget {
  final CardAction action;

  const _ActionButton(this.action);

  @override
  Widget build(BuildContext context) {
    final color = action.highlighted
        ? AppColors.primary
        : action.onTap == null
            ? AppColors.success
            : AppColors.lightTextSecondary;
    return InkWell(
      onTap: action.onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(action.icon, color: color, size: 25),
          const SizedBox(height: 3),
          Text(
            action.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: color, fontSize: 11.5, fontWeight: FontWeight.w600),
          ),
        ]),
      ),
    );
  }
}
