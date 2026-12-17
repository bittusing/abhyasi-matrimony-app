import 'package:flutter/material.dart';
import '../../theme/js.dart';
import '../auth/auth_ui.dart';

/// The profile steps after sign up, in the same style as the sign up pages:
/// back arrow and red progress bar, big heading, the fields, and a red button at the bottom.
class OnboardingFrame extends StatelessWidget {
  final int step;
  final int of;
  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final VoidCallback? onNext;
  final String nextLabel;
  final bool busy;
  final bool loading;
  final List<Widget> children;

  /// Shown above the red button, for example a "Skip for now" link.
  final Widget? aboveButton;

  /// Replaces the red button, for pages with their own buttons.
  final Widget? bottom;

  final GlobalKey<FormState>? formKey;

  const OnboardingFrame({
    super.key,
    required this.step,
    this.of = 7,
    required this.title,
    this.subtitle,
    this.onBack,
    this.onNext,
    this.nextLabel = 'Continue',
    this.busy = false,
    this.loading = false,
    required this.children,
    this.aboveButton,
    this.bottom,
    this.formKey,
  });

  @override
  Widget build(BuildContext context) {
    Widget body = SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800, color: Js.ink, height: 1.2)),
        if (subtitle != null) ...[
          const SizedBox(height: 10),
          Text(subtitle!, style: const TextStyle(fontSize: 16, color: Js.text, height: 1.35)),
        ],
        const SizedBox(height: 24),
        ...children,
      ]),
    );
    if (formKey != null) body = Form(key: formKey, child: body);

    return Theme(
      data: onboardingTheme(Theme.of(context)),
      child: Scaffold(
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
                Expanded(child: StepBar(step, of)),
                const SizedBox(width: 12),
                Text('$step/$of', style: const TextStyle(fontSize: 14, color: Js.muted, fontWeight: FontWeight.w600)),
                const SizedBox(width: 20),
              ]),
            ),
            Expanded(child: loading ? const Center(child: CircularProgressIndicator(color: Js.red)) : body),
            if (!loading)
              Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Js.line)),
                ),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  if (aboveButton != null) ...[aboveButton!, const SizedBox(height: 10)],
                  bottom ?? JsButton(nextLabel, onPressed: onNext, busy: busy),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

/// Text boxes inside the steps look like the sign up boxes.
ThemeData onboardingTheme(ThemeData base) {
  return base.copyWith(
    colorScheme: base.colorScheme.copyWith(primary: Js.red),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      hintStyle: const TextStyle(color: Color(0xFFA0A6B1), fontSize: 16),
      border: AuthField.border(Js.line),
      enabledBorder: AuthField.border(const Color(0xFFD7DBE2)),
      focusedBorder: AuthField.border(Js.red, 1.6),
      errorBorder: AuthField.border(Colors.red.shade400),
      focusedErrorBorder: AuthField.border(Colors.red.shade400, 1.6),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Js.red : null),
    ),
    textSelectionTheme: const TextSelectionThemeData(cursorColor: Js.red),
  );
}

/// One group of fields: a small grey heading and the fields under it, with no box around them.
class OSection extends StatelessWidget {
  final String? title;
  final List<Widget> children;
  const OSection({super.key, this.title, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (title != null) ...[
          Text(title!.toUpperCase(),
              style: const TextStyle(fontSize: 13, letterSpacing: 1.2, fontWeight: FontWeight.w700, color: Js.muted)),
          const SizedBox(height: 14),
        ],
        ...children,
      ]),
    );
  }
}

/// Field name above a field: grey, with a red star when the field must be filled.
class OLabel extends StatelessWidget {
  final String text;
  final bool required;
  const OLabel(this.text, {super.key, this.required = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text.rich(TextSpan(
        text: text,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: Js.muted),
        children: required ? const [TextSpan(text: ' *', style: TextStyle(color: Js.red))] : null,
      )),
    );
  }
}

/// A row of round choices (for example Male / Female, Yes / No), as Jeevansathi shows short choices.
class OChoice extends StatelessWidget {
  final List<String> options;
  final String? value;
  final ValueChanged<String> onChanged;

  /// Labels shown for the values, when they differ.
  final Map<String, String>? labels;

  const OChoice({super.key, required this.options, required this.value, required this.onChanged, this.labels});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 10, runSpacing: 10, children: [
      for (final o in options) JsChip(labels?[o] ?? o, selected: value == o, onTap: () => onChanged(o)),
    ]);
  }
}

/// A box that looks like a text box and opens something when tapped (date picker and so on).
class OTapField extends StatelessWidget {
  final String? text;
  final String hint;
  final IconData icon;
  final VoidCallback? onTap;
  const OTapField({super.key, this.text, required this.hint, this.icon = Icons.calendar_today_outlined, this.onTap});

  @override
  Widget build(BuildContext context) {
    final has = text != null && text!.isNotEmpty;
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFD7DBE2), width: 1.2)),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Row(children: [
            Expanded(
              child: Text(has ? text! : hint,
                  style: TextStyle(fontSize: 16, color: has ? Js.ink : const Color(0xFFA0A6B1))),
            ),
            Icon(icon, size: 20, color: Js.muted),
          ]),
        ),
      ),
    );
  }
}

/// Space between two fields.
const oGap = SizedBox(height: 18);
