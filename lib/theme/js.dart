import 'package:flutter/material.dart';
import 'colors.dart';

/// Colours and text styles of the member area (Jeevansathi-like layout, Abhyasi colours).
class Js {
  static const red = AppColors.primary;
  static const redSoft = Color(0xFFFDECEE);
  static const ink = Color(0xFF1E2533);
  static const text = Color(0xFF344054);
  static const muted = Color(0xFF6B7280);
  static const line = Color(0xFFE6E8EC);
  static const chipLine = Color(0xFFCDD2DA);
  static const bg = Colors.white;
  static const greyBg = Color(0xFFF4F5F7);
  static const lavender = Color(0xFFF2EFFB);
  static const green = Color(0xFF2F8F4E);
  static const gold = Color(0xFFE2A93B);
  static const darkBar = Color(0xF0181A20);
  static const purpleSoft = Color(0xFFECE8FD);
  static const purple = Color(0xFF6B5BD6);
  static const orangeSoft = Color(0xFFFDF0E3);
  static const orange = Color(0xFFE0782E);

  static const title = TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: ink);
  static const h1 = TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: ink, height: 1.2);
  static const h2 = TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: ink);
  static const h3 = TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: ink);
  static const body = TextStyle(fontSize: 15, color: text, height: 1.35);
  static const small = TextStyle(fontSize: 13, color: muted);
  static const link = TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: red);

  static BoxDecoration card({double radius = 16, Color color = Colors.white}) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: const [
          BoxShadow(color: Color(0x14000000), blurRadius: 12, offset: Offset(0, 3)),
        ],
      );
}

/// Round outlined chip as on the match feed and in the settings.
class JsChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;
  final bool dense;

  const JsChip(this.label,
      {super.key, this.selected = false, this.onTap, this.leading, this.trailing, this.dense = false});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? Js.redSoft : Colors.white,
      shape: StadiumBorder(side: BorderSide(color: selected ? Js.red : Js.chipLine, width: 1.2)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: dense ? 12 : 14, vertical: dense ? 6 : 6.5),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (leading != null) ...[leading!, const SizedBox(width: 6)],
            Text(label,
                style: TextStyle(
                    fontSize: 15,
                    color: selected ? Js.red : Js.text,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500)),
            if (trailing != null) ...[const SizedBox(width: 6), trailing!],
          ]),
        ),
      ),
    );
  }
}

/// Full width red button at the bottom of a screen.
class JsButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  final bool outlined;

  const JsButton(this.label, {super.key, this.onPressed, this.busy = false, this.outlined = false});

  @override
  Widget build(BuildContext context) {
    final child = busy
        ? const SizedBox(
            width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
        : Text(label, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700));
    final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(28));
    if (outlined) {
      return SizedBox(
        height: 52,
        width: double.infinity,
        child: OutlinedButton(
          onPressed: busy ? null : onPressed,
          style: OutlinedButton.styleFrom(
              foregroundColor: Js.red, side: const BorderSide(color: Js.red, width: 1.4), shape: shape),
          child: child,
        ),
      );
    }
    return SizedBox(
      height: 52,
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
            backgroundColor: Js.red,
            disabledBackgroundColor: Js.red.withValues(alpha: 0.45),
            disabledForegroundColor: Colors.white,
            foregroundColor: Colors.white,
            shape: shape),
        child: child,
      ),
    );
  }
}

/// A short message at the bottom of the screen.
void jsToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      duration: const Duration(seconds: 2),
    ));
}
