import 'package:flutter/material.dart';
import '../../theme/js.dart';

/// One question per page, as in the Jeevansathi sign in flow: back arrow, big heading,
/// a short line under it, the fields, and a red button at the bottom.
class AuthPage extends StatelessWidget {
  final String heading;
  final String? subtitle;
  final List<Widget> children;
  final String buttonLabel;
  final VoidCallback? onButton;
  final bool busy;
  final VoidCallback? onBack;
  final Widget? footer;
  final Widget? progress;

  const AuthPage({
    super.key,
    required this.heading,
    this.subtitle,
    required this.children,
    required this.buttonLabel,
    this.onButton,
    this.busy = false,
    this.onBack,
    this.footer,
    this.progress,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Column(children: [
          SizedBox(
            height: 56,
            child: Row(children: [
              const SizedBox(width: 4),
              IconButton(
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Js.ink),
                onPressed: onBack ?? () => Navigator.of(context).maybePop(),
              ),
              if (progress != null)
                Expanded(child: Padding(padding: const EdgeInsets.only(right: 20), child: progress)),
            ]),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(heading,
                    style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: Js.ink, height: 1.2)),
                if (subtitle != null) ...[
                  const SizedBox(height: 10),
                  Text(subtitle!, style: const TextStyle(fontSize: 16, color: Js.text, height: 1.35)),
                ],
                const SizedBox(height: 28),
                ...children,
              ]),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              JsButton(buttonLabel, onPressed: onButton, busy: busy),
              if (footer != null) ...[const SizedBox(height: 14), footer!],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Rounded text box with a light border that turns red when in use.
class AuthField extends StatelessWidget {
  final TextEditingController controller;
  final String? hint;
  final String? label;
  final TextInputType? keyboardType;
  final bool obscure;
  final Widget? suffix;
  final TextCapitalization capitalization;
  final ValueChanged<String>? onChanged;
  final bool autofocus;
  final int? maxLength;
  final TextAlign textAlign;
  final TextStyle? style;
  final ValueChanged<String>? onSubmitted;
  final Iterable<String>? autofillHints;

  const AuthField({
    super.key,
    required this.controller,
    this.hint,
    this.label,
    this.keyboardType,
    this.obscure = false,
    this.suffix,
    this.capitalization = TextCapitalization.none,
    this.onChanged,
    this.autofocus = false,
    this.maxLength,
    this.textAlign = TextAlign.start,
    this.style,
    this.onSubmitted,
    this.autofillHints,
  });

  static OutlineInputBorder border(Color c, [double w = 1.2]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: c, width: w));

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      if (label != null) ...[
        Text(label!, style: const TextStyle(fontSize: 14, color: Js.muted, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
      ],
      TextField(
        controller: controller,
        keyboardType: keyboardType,
        obscureText: obscure,
        textCapitalization: capitalization,
        onChanged: onChanged,
        autofocus: autofocus,
        maxLength: maxLength,
        textAlign: textAlign,
        onSubmitted: onSubmitted,
        autofillHints: autofillHints,
        cursorColor: Js.red,
        style: style ?? const TextStyle(fontSize: 17, color: Js.ink),
        decoration: InputDecoration(
          hintText: hint,
          counterText: '',
          hintStyle: const TextStyle(color: Color(0xFFA0A6B1), fontSize: 16),
          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          suffixIcon: suffix,
          filled: true,
          fillColor: Colors.white,
          border: border(Js.line),
          enabledBorder: border(const Color(0xFFD7DBE2)),
          focusedBorder: border(Js.red, 1.6),
        ),
      ),
    ]);
  }
}

/// The "+91" box in front of the mobile number.
class CountryBox extends StatelessWidget {
  final String dialCode;
  final VoidCallback? onTap;
  const CountryBox(this.dialCode, {super.key, this.onTap});

  static String flag(String dial) {
    const m = {'+91': '🇮🇳', '+1': '🇺🇸', '+44': '🇬🇧', '+61': '🇦🇺', '+971': '🇦🇪', '+65': '🇸🇬', '+49': '🇩🇪'};
    return m[dial] ?? '🌐';
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFD7DBE2), width: 1.2)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 17),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(flag(dialCode), style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 8),
            Text(dialCode, style: const TextStyle(fontSize: 17, color: Js.ink, fontWeight: FontWeight.w500)),
            if (onTap != null) const Icon(Icons.keyboard_arrow_down, size: 18, color: Js.muted),
          ]),
        ),
      ),
    );
  }
}

/// Thin red bar that shows how far the sign up has come.
class StepBar extends StatelessWidget {
  final int step;
  final int of;
  const StepBar(this.step, this.of, {super.key});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: LinearProgressIndicator(
        value: step / of,
        minHeight: 5,
        backgroundColor: Js.redSoft,
        valueColor: const AlwaysStoppedAnimation(Js.red),
      ),
    );
  }
}

/// Eye button for password boxes.
class EyeButton extends StatelessWidget {
  final bool hidden;
  final VoidCallback onTap;
  const EyeButton(this.hidden, this.onTap, {super.key});

  @override
  Widget build(BuildContext context) => IconButton(
        icon: Icon(hidden ? Icons.visibility_off_outlined : Icons.visibility_outlined, color: Js.muted),
        onPressed: onTap,
      );
}
