import 'package:flutter/widgets.dart';

/// Wächst und schrumpft weich, wenn sich der Inhalt ändert.
///
/// Modale Blätter nehmen die Höhe ihres Inhalts; ein Seitenwechsel (Übersicht →
/// Unterseite, Ordner → Liste) würde sonst springen. Oben verankert, damit der
/// Kopf stehen bleibt und nur die Unterkante wandert.
class SmoothSize extends StatelessWidget {
  const SmoothSize({
    super.key,
    required this.child,
    this.alignment = Alignment.topCenter,
  });

  static const duration = Duration(milliseconds: 220);

  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: duration,
      curve: Curves.easeInOutCubic,
      alignment: alignment,
      child: child,
    );
  }
}
