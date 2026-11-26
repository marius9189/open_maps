import 'package:flutter/material.dart';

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
  });

  final int? value;
  final ValueChanged<int?> onChanged;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final paint = color ?? const Color(0xFFF59E0B);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (i) {
        final filled = i < (value ?? 0);
        return IconButton(
          tooltip: '${i + 1} Sterne',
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
String formatDistance(double meters) {
  if (meters < 100) return '${meters.round()} m';
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  return '${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}
