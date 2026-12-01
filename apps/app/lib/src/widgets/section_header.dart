import 'package:flutter/material.dart';

/// Überschrift eines Abschnitts im Blatt: Symbol, Name, Trennlinie.
///
/// Ein Muster für **alle** Abschnitte: vorher wechselten nackte Überschriften
/// ohne Symbol, Symbolzeilen und Abschnitte ganz ohne Kopf einander ab. Die
/// Linie trennt den Abschnitt vom vorigen, ohne dass jede Stelle ihren eigenen
/// Abstand erfindet.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.label, {super.key, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 6),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: theme.colorScheme.primary),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: theme.textTheme.labelLarge?.copyWith(
              color: theme.colorScheme.primary,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Divider(
              height: 1,
              color: theme.colorScheme.outlineVariant,
            ),
          ),
        ],
      ),
    );
  }
}
