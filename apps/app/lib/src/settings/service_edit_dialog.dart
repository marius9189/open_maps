import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import '../config/service_overrides.dart';
import '../config/service_probe.dart';
import 'service_messages.dart';

/// Ein Eingabefeld im Adressdialog.
class ServiceField {
  const ServiceField({
    required this.label,
    required this.initial,
    this.hint,
    this.multiline = false,
  });

  final String label;
  final String initial;
  final String? hint;
  final bool multiline;
}

/// Was der Dialog zurückgibt: eine bereits geprüfte Adresse.
class ServiceEditResult {
  const ServiceEditResult(this.overrides, {this.warning});

  final ServiceOverrides overrides;

  /// Ein Hinweis, der die Übernahme nicht verhindert hat.
  final ServiceProbeWarning? warning;
}

/// Bearbeitet die Adressen einer Quelle. Gespeichert wird erst, wenn die
/// Prüfung bestanden ist – der Dialog schließt sich nur dann mit einem
/// Ergebnis.
class ServiceEditDialog extends StatefulWidget {
  const ServiceEditDialog({
    super.key,
    required this.title,
    required this.fields,
    required this.build,
    required this.probe,
  });

  final String title;
  final List<ServiceField> fields;

  /// Prüft die Eingaben und liefert den Satz Adressen; wirft
  /// [ServiceInputException], wenn etwas nicht passt.
  final ServiceOverrides Function(List<String> values) build;

  final Future<ServiceProbeResult> Function(ServiceOverrides candidate) probe;

  @override
  State<ServiceEditDialog> createState() => _ServiceEditDialogState();
}

class _ServiceEditDialogState extends State<ServiceEditDialog> {
  late final List<TextEditingController> _controllers = [
    for (final field in widget.fields) TextEditingController(text: field.initial),
  ];
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in _controllers) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ServiceOverrides candidate;
      try {
        candidate = widget.build(
          [for (final controller in _controllers) controller.text],
        );
      } on ServiceInputException catch (error) {
        if (!mounted) return;
        setState(() => _error = serviceInputErrorText(l10n, error.error));
        return;
      }
      final result = await widget.probe(candidate);
      if (!mounted) return;
      if (!result.ok) {
        setState(() => _error = serviceProbeErrorText(l10n, result));
        return;
      }
      Navigator.pop(
        context,
        ServiceEditResult(candidate, warning: result.warning),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 560),
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < widget.fields.length; i++) ...[
              if (i > 0) const SizedBox(height: 12),
              TextField(
                controller: _controllers[i],
                readOnly: _busy,
                minLines: widget.fields[i].multiline ? 3 : 1,
                maxLines: widget.fields[i].multiline ? 6 : 1,
                keyboardType: widget.fields[i].multiline
                    ? TextInputType.multiline
                    : TextInputType.url,
                autocorrect: false,
                enableSuggestions: false,
                decoration: InputDecoration(
                  labelText: widget.fields[i].label,
                  hintText: widget.fields[i].hint,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (_busy) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  Text(l10n.serviceTesting, style: theme.textTheme.bodySmall),
                ],
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(l10n.serviceTestAndSave),
        ),
      ],
    );
  }
}
