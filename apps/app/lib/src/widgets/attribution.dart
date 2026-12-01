import 'package:flutter/material.dart';

import '../../l10n/generated/app_localizations.dart';
import 'section_header.dart';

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

/// Alle Quellen- und Lizenzzeilen eines Blattes an einer Stelle.
///
/// Vorher stand jede Zeile mitten in ihrem Abschnitt und unterbrach ihn: die
/// OSM-Zeile zwischen den Angaben, die Wikipedia-Zeile zwischen den Artikeln,
/// die Mangrove-Zeilen zwischen den Bewertungen. Hier stehen sie gebündelt am
/// Ende; sichtbar bleiben sie, denn die Lizenz verlangt die Nennung.
class SourcesSection extends StatelessWidget {
  const SourcesSection(this.lines, {super.key});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(l10n.sources, icon: Icons.description_outlined),
        for (final line in lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: AttributionText(line),
          ),
      ],
    );
  }
}

