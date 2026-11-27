import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../l10n/generated/app_localizations.dart';

/// Langes Drücken (Touch) oder Rechtsklick (Desktop) öffnet
/// „<label> kopieren".
///
/// `MenuAnchor` statt `showMenu`: sein Menü landet im Overlay hinter dem
/// Detail-Blatt, das selbst ein Overlay-Eintrag ist – mit `showMenu` wäre es
/// unsichtbar darüber.
class CopyMenu extends StatefulWidget {
  const CopyMenu({
    super.key,
    required this.value,
    required this.label,
    required this.child,
  });

  /// Was in die Zwischenablage geht.
  final String value;

  /// Name des Feldes für Menü und Rückmeldung („Adresse kopieren").
  final String label;

  final Widget child;

  @override
  State<CopyMenu> createState() => _CopyMenuState();
}

class _CopyMenuState extends State<CopyMenu> {
  final _menu = MenuController();

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).copied(widget.label))),
    );
  }

  void _openAt(MenuController controller, Offset globalPosition) {
    final box = context.findRenderObject() as RenderBox?;
    controller.open(position: box?.globalToLocal(globalPosition));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return MenuAnchor(
      controller: _menu,
      menuChildren: [
        // Das Menü ist ein eigener Overlay-Eintrag über der HTML-Karte.
        PointerInterceptor(
          child: MenuItemButton(
            onPressed: _copy,
            child: Text(l10n.copyLabel(widget.label)),
          ),
        ),
      ],
      builder: (context, controller, child) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onLongPressStart: (details) =>
            _openAt(controller, details.globalPosition),
        onSecondaryTapDown: (details) =>
            _openAt(controller, details.globalPosition),
        child: child!,
      ),
      child: widget.child,
    );
  }
}
