import 'package:flutter/material.dart';
import '../../models/profile_models.dart';
import '../../theme/js.dart';

/// Edit forms of the member area, modelled on the reference app's section editor:
/// white app bar with back arrow and the section name, underline fields with the
/// field name above the value, choices in a centred dialog with round radio
/// buttons, and a red SAVE bar at the bottom.

const _lineColor = Color(0xFF9AA1AC);
const _labelStyle = TextStyle(fontSize: 13.5, color: Color(0xFF5F6673));
const _valueStyle = TextStyle(fontSize: 18, color: Js.ink, height: 1.3);
const _hintStyle = TextStyle(fontSize: 18, color: Color(0xFF8A919C), height: 1.3);

class JsEditFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback? onSave;
  final bool saving;
  final bool loading;
  final String saveLabel;
  final List<Widget>? actions;
  final GlobalKey<FormState>? formKey;
  final VoidCallback? onBack;

  const JsEditFrame({
    super.key,
    required this.title,
    required this.children,
    this.onSave,
    this.saving = false,
    this.loading = false,
    this.saveLabel = 'SAVE',
    this.actions,
    this.formKey,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    Widget body = ListView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
      children: children,
    );
    if (formKey != null) body = Form(key: formKey, child: body);
    return Theme(
      data: jsFormTheme(Theme.of(context)),
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: JsAppBar(title: title, actions: actions, onBack: onBack),
        body: loading ? const Center(child: CircularProgressIndicator(color: Js.red)) : body,
        bottomNavigationBar: loading || onSave == null
            ? null
            : SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                  child: SizedBox(
                    height: 48,
                    child: FilledButton(
                      onPressed: saving ? null : onSave,
                      style: FilledButton.styleFrom(
                        backgroundColor: Js.red,
                        disabledBackgroundColor: Js.red.withValues(alpha: 0.6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, letterSpacing: 0.4),
                      ),
                      child: saving
                          ? const SizedBox(
                              width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
                          : Text(saveLabel, style: const TextStyle(color: Colors.white)),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// White app bar with a thin line under it, back arrow and a title (reference: 22dp, medium).
class JsAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final VoidCallback? onBack;
  const JsAppBar({super.key, required this.title, this.actions, this.onBack});

  @override
  Size get preferredSize => const Size.fromHeight(57);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleSpacing: 0,
      leading: IconButton(
        tooltip: 'Back',
        icon: const Icon(Icons.arrow_back_ios_new, size: 20, color: Js.ink),
        onPressed: onBack ?? () => Navigator.of(context).maybePop(),
      ),
      title: Text(title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: Js.ink)),
      actions: actions,
      bottom: const PreferredSize(preferredSize: Size.fromHeight(1), child: Divider(height: 1, color: Js.line)),
    );
  }
}

ThemeData jsFormTheme(ThemeData base) => base.copyWith(
      colorScheme: base.colorScheme.copyWith(primary: Js.red),
      textSelectionTheme: const TextSelectionThemeData(cursorColor: Js.red),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Js.red : null),
      ),
      inputDecorationTheme: const InputDecorationTheme(
        filled: false,
        isDense: true,
        contentPadding: EdgeInsets.only(top: 6, bottom: 8),
        floatingLabelBehavior: FloatingLabelBehavior.auto,
        labelStyle: _hintStyle,
        floatingLabelStyle: _labelStyle,
        hintStyle: _hintStyle,
        border: UnderlineInputBorder(borderSide: BorderSide(color: _lineColor)),
        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: _lineColor)),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: Js.red, width: 1.6)),
      ),
    );

/// Space between two fields in a form.
const jsFieldGap = SizedBox(height: 26);

/// Text field with the field name above it and a line under it.
class JsTextField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final int? maxLines;
  final int? maxLength;
  final TextInputType? keyboardType;
  final FormFieldValidator<String>? validator;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final TextCapitalization capitalization;

  const JsTextField({
    super.key,
    required this.controller,
    required this.label,
    this.hint,
    this.maxLines = 1,
    this.maxLength,
    this.keyboardType,
    this.validator,
    this.onChanged,
    this.enabled = true,
    this.capitalization = TextCapitalization.sentences,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      minLines: 1,
      maxLength: maxLength,
      keyboardType: maxLines == 1 ? keyboardType : TextInputType.multiline,
      validator: validator,
      onChanged: onChanged,
      enabled: enabled,
      textCapitalization: capitalization,
      style: _valueStyle,
      decoration: InputDecoration(labelText: label, hintText: hint == label ? null : hint),
    );
  }
}

/// A field that shows its choice and opens a picker when tapped.
class _PickBox extends StatelessWidget {
  final String label;
  final String? text;
  final String hint;
  final bool enabled;
  final VoidCallback onTap;
  const _PickBox({required this.label, this.text, required this.hint, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final has = text != null && text!.isNotEmpty;
    return InkWell(
      onTap: enabled ? onTap : null,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.only(bottom: 8),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: _lineColor))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: _labelStyle),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(
              child: Text(has ? text! : hint,
                  style: has ? _valueStyle : _hintStyle.copyWith(color: enabled ? null : const Color(0xFFC0C4CA))),
            ),
            Icon(Icons.keyboard_arrow_down, color: enabled ? const Color(0xFF8A919C) : const Color(0xFFC0C4CA)),
          ]),
        ]),
      ),
    );
  }
}

String? _labelOf(List<LookupOption> options, dynamic value) {
  if (value == null) return null;
  for (final o in options) {
    if (o.value.toString() == value.toString()) return o.label;
  }
  return value.toString().isEmpty ? null : value.toString();
}

/// Single choice. Same arguments as SearchableDropdown, shown as an underline field
/// that opens a centred radio dialog.
class JsSelect extends StatelessWidget {
  final String label;
  final String? value;
  final List<LookupOption> options;
  final ValueChanged<String?> onChanged;
  final bool enabled;
  final String? hint;

  const JsSelect({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.enabled = true,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    return _PickBox(
      label: label,
      text: _labelOf(options, value),
      hint: hint ?? 'Select',
      enabled: enabled,
      onTap: () async {
        final picked = await showJsRadioDialog(context, title: label, options: options, selected: value);
        if (picked != null) onChanged(picked);
      },
    );
  }
}

/// Several choices. Same arguments as SearchableMultiSelect.
class JsMultiSelect extends StatelessWidget {
  final String label;
  final List<String> values;
  final List<LookupOption> options;
  final ValueChanged<List<String>> onChanged;
  final bool enabled;
  final String? hint;

  const JsMultiSelect({
    super.key,
    required this.label,
    required this.values,
    required this.options,
    required this.onChanged,
    this.enabled = true,
    this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final names = values.map((v) => _labelOf(options, v) ?? v).toList();
    return _PickBox(
      label: label,
      text: names.isEmpty ? null : names.join(', '),
      hint: hint ?? 'Select',
      enabled: enabled,
      onTap: () async {
        final picked = await showJsCheckDialog(context, title: label, options: options, selected: values);
        if (picked != null) onChanged(picked);
      },
    );
  }
}

/// Yes / No (or any two to four short choices) as round radio buttons in a row.
class JsRadioRow extends StatelessWidget {
  final String label;
  final String? value;
  final List<LookupOption> options;
  final ValueChanged<String> onChanged;
  const JsRadioRow({super.key, required this.label, required this.value, required this.options, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: _labelStyle),
      const SizedBox(height: 4),
      Row(children: [
        for (final o in options)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(o.value.toString()),
              child: Row(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 12, 10, 12),
                  child: Icon(
                    value == o.value.toString() ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                    color: value == o.value.toString() ? Js.red : _lineColor,
                  ),
                ),
                Flexible(child: Text(o.label, style: const TextStyle(fontSize: 16, color: Js.text))),
              ]),
            ),
          ),
      ]),
    ]);
  }
}

/// Centred dialog with a title and a radio list. Long lists get a search box.
Future<String?> showJsRadioDialog(BuildContext context,
    {required String title, required List<LookupOption> options, String? selected}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _ChoiceDialog(title: title, options: options, selected: {if (selected != null) selected}, multi: false),
  ).then((v) => v);
}

/// Centred dialog with check boxes and an OK button.
Future<List<String>?> showJsCheckDialog(BuildContext context,
    {required String title, required List<LookupOption> options, List<String> selected = const []}) {
  return showDialog<List<String>>(
    context: context,
    builder: (_) => _ChoiceDialog(title: title, options: options, selected: selected.toSet(), multi: true),
  );
}

class _ChoiceDialog extends StatefulWidget {
  final String title;
  final List<LookupOption> options;
  final Set<String> selected;
  final bool multi;
  const _ChoiceDialog({required this.title, required this.options, required this.selected, required this.multi});

  @override
  State<_ChoiceDialog> createState() => _ChoiceDialogState();
}

class _ChoiceDialogState extends State<_ChoiceDialog> {
  late final Set<String> _sel = {...widget.selected};
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final list = widget.options.where((o) => _q.isEmpty || o.label.toLowerCase().contains(_q.toLowerCase())).toList();
    final searchable = widget.options.length > 12;
    return Dialog(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 60),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(22, 22, 22, 10),
          child: Text(widget.title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, color: Js.ink)),
        ),
        if (searchable)
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 6),
            child: TextField(
              autofocus: false,
              onChanged: (v) => setState(() => _q = v),
              decoration: const InputDecoration(
                prefixIcon: Icon(Icons.search, size: 20),
                hintText: 'Search',
                isDense: true,
                border: UnderlineInputBorder(),
              ),
            ),
          ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 8),
            itemCount: list.length,
            itemBuilder: (_, i) {
              final o = list[i];
              final v = o.value.toString();
              final on = _sel.contains(v);
              return InkWell(
                onTap: () {
                  if (!widget.multi) return Navigator.pop(context, v);
                  setState(() => on ? _sel.remove(v) : _sel.add(v));
                },
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 13, 18, 13),
                  child: Row(children: [
                    Expanded(child: Text(o.label, style: const TextStyle(fontSize: 16.5, color: Color(0xFF4A505C)))),
                    Icon(
                      widget.multi
                          ? (on ? Icons.check_box : Icons.check_box_outline_blank)
                          : (on ? Icons.radio_button_checked : Icons.radio_button_unchecked),
                      color: on ? Js.red : _lineColor,
                    ),
                  ]),
                ),
              );
            },
          ),
        ),
        if (widget.multi)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL', style: TextStyle(color: Js.muted))),
              TextButton(
                onPressed: () => Navigator.pop(context, _sel.toList()),
                child: const Text('OK', style: TextStyle(color: Js.red, fontWeight: FontWeight.w700)),
              ),
            ]),
          ),
      ]),
    );
  }
}
