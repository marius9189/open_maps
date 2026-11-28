import 'package:flutter/material.dart';

/// Quellen- und Lizenzzeile: klein, kursiv, in der Randfarbe.
///
/// Sie muss lesbar bleiben (Lizenzpflicht), darf aber nicht wie Inhalt
/// wirken – deshalb leiser als der Fließtext und ohne eigene Hervorhebung.
class AttributionText extends StatelessWidget {
  const AttributionText(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.outline,
        fontStyle: FontStyle.italic,
      ),
    );
  }
}
