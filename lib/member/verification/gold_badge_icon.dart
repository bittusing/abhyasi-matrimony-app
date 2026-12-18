import 'package:flutter/material.dart';

import '../../theme/js.dart';

/// The verified Gold Badge shown next to a member's name (cards, profile, Edit Profile).
class GoldBadgeIcon extends StatelessWidget {
  final double size;
  const GoldBadgeIcon({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Verified Gold Badge',
        child: Icon(Icons.verified, size: size, color: Js.gold),
      );
}
