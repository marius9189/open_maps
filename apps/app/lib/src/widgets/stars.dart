import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../l10n/generated/app_localizations.dart';

/// Kleine, wiederverwendbare Anzeige für Sterne. Kein Icon-Paket, keine
/// Bewertungslogik – nur Darstellung.
class Stars extends StatelessWidget {
  const Stars({
    super.key,
    required this.value,
    this.size = 16,
    this.color,
  });

  final double value;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final paint = color ?? const Color(0xFFF59E0B);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = value >= i + 0.75;
        final half = !filled && value >= i + 0.25;
        return Icon(
          half ? Icons.star_half : (filled ? Icons.star : Icons.star_border),
          size: size,
          color: paint,
        );
      }),
    );
  }
}

/// Eingabe von 1–5 Sternen. Nochmal auf denselben Stern tippen löscht die
/// Bewertung.
class StarsInput extends StatelessWidget {
  const StarsInput({
    super.key,
    required this.value,
    required this.onChanged,
    this.size = 24,
    this.color,
    this.enabled = true,
  });

  final int? value;
  final ValueChanged<int?> onChanged;
  final double size;
  final Color? color;

  /// Aus: die Sterne sind nur zu lesen. Sie zeigen die abgegebene Bewertung in
  /// Gold, sind aber nicht mehr anzutippen.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final paint = color ?? const Color(0xFFF59E0B);
    // Aus: die Sterne sind nur zu lesen. Sie behalten ihre Farbe, damit die
    // abgegebene Bewertung erkennbar bleibt; nur tippen lässt sich nicht mehr.
    if (!enabled) {
      final empty = Theme.of(context).colorScheme.outline;
      return Semantics(
        // Nur lesbar: ohne Label sagt der Screenreader zu den fünf Symbolen
        // nichts Brauchbares.
        label: value == null
            ? null
            : AppLocalizations.of(context).ratingOfFive(value!),
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(5, (i) {
            final filled = i < (value ?? 0);
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: size * 0.12),
              child: Icon(
                filled ? Icons.star : Icons.star_border,
                color: filled ? paint : empty,
                size: size,
              ),
            );
          }),
        ),
      );
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < (value ?? 0);
        return IconButton(
          tooltip: AppLocalizations.of(context).starsTooltip(i + 1),
          visualDensity: VisualDensity.compact,
          onPressed: () => onChanged(value == i + 1 ? null : i + 1),
          icon: Icon(
            filled ? Icons.star : Icons.star_border,
            color: paint,
            size: size,
          ),
        );
      }),
    );
  }
}

/// Grobe Distanzangabe, wie sie in Suchlisten nützlich ist.
String formatDistance(BuildContext context, double meters) {
  final locale = Localizations.localeOf(context).toString();
  if (meters < 100) {
    return '${NumberFormat.decimalPattern(locale).format(meters.round())} m';
  }
  if (meters < 1000) {
    return '${NumberFormat.decimalPattern(locale).format((meters / 10).round() * 10)} m';
  }
  final km = NumberFormat.decimalPatternDigits(
    locale: locale,
    decimalDigits: 1,
  ).format(meters / 1000);
  return '$km km';
}
