import '../core/localization.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/brand.dart';
import '../core/formatting.dart';

class ScreenList extends StatelessWidget {
  const ScreenList({
    super.key,
    required this.children,
    this.keepSectionsMounted = false,
  });
  final List<Widget> children;
  final bool keepSectionsMounted;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ListView(
      padding: EdgeInsets.fromLTRB(
        constraints.maxWidth > 720 ? (constraints.maxWidth - 688) / 2 : 16,
        12,
        constraints.maxWidth > 720 ? (constraints.maxWidth - 688) / 2 : 16,
        32,
      ),
      children: keepSectionsMounted ? [Column(children: children)] : children,
    ),
  );
}

class Section extends StatelessWidget {
  const Section({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.children,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 14),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (trailing case final action?)
            Row(
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                action,
              ],
            )
          else
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          if (subtitle != null) ...[const SizedBox(height: 4), Text(subtitle!)],
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    ),
  );
}

class FormFieldText extends StatelessWidget {
  const FormFieldText(
    this.controller,
    this.label, {
    super.key,
    this.required = false,
    this.keyboard,
    this.validator,
    this.minLines,
    this.maxLines = 1,
    this.onChanged,
  });
  final TextEditingController controller;
  final String label;
  final bool required;
  final TextInputType? keyboard;
  final String? Function(String)? validator;
  final int? minLines;
  final int maxLines;
  final void Function(String)? onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      keyboardType: keyboard,
      minLines: minLines,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        alignLabelWithHint: maxLines > 1,
      ),
      onChanged: onChanged,
      validator: (input) {
        final value = input?.trim() ?? '';
        if (required && value.isEmpty) return tr("Complete this field.");
        return validator?.call(value);
      },
    ),
  );
}

const decimalKeyboard = TextInputType.numberWithOptions(decimal: true);
String? numberRange(
  String value, {
  double min = 0,
  double max = 100,
  bool optional = false,
}) {
  if (optional && value.isEmpty) return null;
  final number = parseNumber(value);
  return number == null || number < min || number > max
      ? tr("Enter a value between {0} and {1}.", [numeric(min), numeric(max)])
      : null;
}

Future<bool> confirm(
  BuildContext context,
  String title,
  String message,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr("Cancel")),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(action),
          ),
        ],
      ),
    ) ??
    false;

Future<void> openLink(BuildContext context, String url) async {
  if (isWebUrl(url)) {
    try {
      if (await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (_) {}
  }
  if (context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(tr("Could not open the link."))));
  }
}

Future<DateTime?> pickDay(BuildContext context, DateTime initial) =>
    showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );

class DateControl extends StatelessWidget {
  const DateControl(this.label, this.date, this.onChanged, {super.key});
  final String label;
  final DateTime date;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: OutlinedButton.icon(
      onPressed: () async {
        final selected = await pickDay(context, date);
        if (selected != null && context.mounted) onChanged(selected);
      },
      icon: const Icon(Icons.event),
      label: Text('$label · ${readableDate(date)}'),
    ),
  );
}

Future<bool?> editForm(
  BuildContext context, {
  required String title,
  required List<TextEditingController> controllers,
  required List<Widget> Function(StateSetter) fields,
  required Future<bool> Function() save,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (context) => _EditForm(
    title: title,
    controllers: controllers,
    fields: fields,
    save: save,
  ),
);

class _EditForm extends StatefulWidget {
  const _EditForm({
    required this.title,
    required this.controllers,
    required this.fields,
    required this.save,
  });
  final String title;
  final List<TextEditingController> controllers;
  final List<Widget> Function(StateSetter) fields;
  final Future<bool> Function() save;

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  final form = GlobalKey<FormState>();
  bool saving = false;
  String? error;

  @override
  void dispose() {
    for (final controller in widget.controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !saving,
    child: AlertDialog(
      title: Text(widget.title),
      scrollable: true,
      content: SizedBox(
        width: 460,
        child: Form(
          key: form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              ...widget.fields(setState),
              if (error != null)
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: saving ? null : () => Navigator.pop(context),
          child: Text(tr("Cancel")),
        ),
        FilledButton(
          onPressed: saving
              ? null
              : () async {
                  if (!(form.currentState?.validate() ?? false)) return;
                  setState(() {
                    saving = true;
                    error = null;
                  });
                  try {
                    if (await widget.save() && context.mounted) {
                      Navigator.pop(context, true);
                    } else if (mounted) {
                      setState(() => saving = false);
                    }
                  } on FormatException catch (failure) {
                    if (mounted) {
                      setState(() {
                        saving = false;
                        error = failure.message;
                      });
                    }
                  }
                },
          child: Text(saving ? tr("Saving…") : tr("Save")),
        ),
      ],
    ),
  );
}

class EmptyMessage extends StatelessWidget {
  const EmptyMessage(this.icon, this.message, {super.key});
  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Row(
      children: [
        Icon(icon, color: deepTeal),
        const SizedBox(width: 12),
        Expanded(child: Text(message)),
      ],
    ),
  );
}
