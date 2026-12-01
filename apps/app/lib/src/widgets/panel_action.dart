import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

/// Aktionsknopf im Blatt: Symbol im abgerundeten Quadrat.
///
/// Statt einer Beschriftung trägt er einen Kurzhinweis – der nennt das Wort und
/// ist zugleich die Vorlese-Beschriftung. Als eigene Reihe stehen diese Knöpfe
/// neben den Etiketten (Chips) und sind von ihnen zu unterscheiden.
class PanelActionButton extends StatelessWidget {
  const PanelActionButton({
    super.key,
    required this.tooltip,
    required this.icon,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.outlined(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        padding: EdgeInsets.zero,
        // Das sichtbare Quadrat ist der ganze Knopf: sonst umgibt ihn die
        // größere Tippfläche (`MaterialTapTargetSize.padded`) mit vier Punkten
        // unsichtbarem Rand, und er stünde nicht bündig am Blattrand.
        minimumSize: const Size(40, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    );
  }
}

/// Derselbe Knopf als Menü: die drei Punkte öffnen ihre [entries] darüber.
///
/// `MenuAnchor` statt `PopupMenuButton`: dessen Menü landet im Overlay **hinter**
/// dem Detail-Blatt, das selbst ein Overlay-Eintrag ist, und wäre unsichtbar.
/// Jeder Eintrag wird – wie in `CopyMenu` – von einem `PointerInterceptor`
/// umschlossen, sonst geht der Tipp durch das Menü hindurch an die Karte.
///
/// Ohne Einträge verschwindet der Knopf: ein Menü, das nichts anbietet, wäre
/// nur ein leeres Versprechen.
class PanelActionMenu extends StatefulWidget {
  const PanelActionMenu({
    super.key,
    required this.tooltip,
    required this.entries,
  });

  final String tooltip;
  final List<Widget> entries;

  @override
  State<PanelActionMenu> createState() => _PanelActionMenuState();
}

class _PanelActionMenuState extends State<PanelActionMenu> {
  final _controller = MenuController();

  @override
  Widget build(BuildContext context) {
    if (widget.entries.isEmpty) return const SizedBox.shrink();
    return MenuAnchor(
      controller: _controller,
      menuChildren: [
        for (final entry in widget.entries)
          PointerInterceptor(child: entry),
      ],
      builder: (context, controller, _) => PanelActionButton(
        tooltip: widget.tooltip,
        icon: Icons.more_horiz,
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}
