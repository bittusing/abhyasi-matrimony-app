import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/member_provider.dart';
import '../../theme/js.dart';
import '../member_shell.dart';

/// Own photo (opens the menu), the tab's title and the bell.
class MemberHeader extends StatelessWidget {
  final String title;
  final List<Widget> actions;
  const MemberHeader(this.title, {super.key, this.actions = const []});

  @override
  Widget build(BuildContext context) {
    final m = context.watch<MemberProvider>();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 8),
      child: Row(children: [
        GestureDetector(
          onTap: MemberShell.openDrawer,
          child: Stack(clipBehavior: Clip.none, children: [
            MemberAvatar(url: m.photoUrl(), size: 32, name: m.name),
            Positioned(
              right: -3,
              bottom: -3,
              child: Container(
                width: 17,
                height: 17,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Js.line),
                ),
                child: const Icon(Icons.menu, size: 12, color: Js.muted),
              ),
            ),
          ]),
        ),
        const SizedBox(width: 16),
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontSize: 21.5, fontWeight: FontWeight.w700, color: Js.ink, letterSpacing: -0.2))),
        ...actions,
        IconButton(
          tooltip: 'Notifications',
          onPressed: () => context.push('/notifications'),
          icon: Badge(
            isLabelVisible: m.counts.bell > 0,
            label: Text(m.counts.bell > 99 ? '99+' : '${m.counts.bell}',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
            backgroundColor: Js.red,
            textColor: Colors.white,
            offset: const Offset(4, -4),
            child: const Icon(Icons.notifications_none_outlined, size: 27, color: Js.ink),
          ),
        ),
      ]),
    );
  }
}

/// A round photo, or the first letter when there is none.
class MemberAvatar extends StatelessWidget {
  final String? url;
  final double size;
  final String name;
  final bool online;
  const MemberAvatar({super.key, this.url, this.size = 48, this.name = '', this.online = false});

  @override
  Widget build(BuildContext context) {
    final letter = Container(
      color: Js.redSoft,
      alignment: Alignment.center,
      child: Text(name.isEmpty ? '' : name[0].toUpperCase(),
          style: TextStyle(color: Js.red, fontWeight: FontWeight.w700, fontSize: size * 0.4)),
    );
    return Stack(children: [
      ClipOval(
        child: SizedBox(
          width: size,
          height: size,
          child: url == null
              ? letter
              : CachedNetworkImage(
                  imageUrl: url!,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => Container(color: Js.greyBg),
                  errorWidget: (_, __, ___) => letter,
                ),
        ),
      ),
      if (online)
        Positioned(
          right: size * 0.02,
          bottom: size * 0.02,
          child: Container(
            width: size * 0.26,
            height: size * 0.26,
            decoration: BoxDecoration(
              color: const Color(0xFF22B14C),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
          ),
        ),
    ]);
  }
}
