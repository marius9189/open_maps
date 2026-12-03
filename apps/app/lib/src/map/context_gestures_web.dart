import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Rechtsklick und langes Drücken auf der Karte.
///
/// Das Karten-Canvas ist ein DOM-Element und schluckt Flutter-Gestenerkennung;
/// deshalb hängen die Ereignisse am Dokument. Koordinaten kommen als
/// Viewport-Pixel zurück und werden vom Aufrufer in Kartenkoordinaten
/// umgerechnet.
///
/// Gibt eine Funktion zurück, die alle Zuhörer wieder abnimmt: sonst bliebe
/// nach einem geschlossenen `MapPage` ein Satz Klammern am Dokument hängen.
void Function() installContextGestures({
  required bool Function() isActive,
  required void Function(double x, double y) onPoint,
  bool Function(double x, double y)? isOverPanel,
}) {
  final document = web.document;

  Timer? hold;
  var startX = 0.0;
  var startY = 0.0;

  bool overPanel(double x, double y) => isOverPanel?.call(x, y) ?? false;

  void cancelHold() {
    hold?.cancel();
    hold = null;
  }

  void onContextMenu(web.Event event) {
    // Ein Eingabefeld behält sein eigenes Kontextmenü (Einfügen,
    // Rechtschreibung) – auch für Passwortmanager.
    if (_fromEditable(event)) return;
    if (!isActive()) return;
    final mouse = event as web.MouseEvent;
    final x = mouse.clientX.toDouble();
    final y = mouse.clientY.toDouble();
    // Auf einem Detail-Blatt gehört der Rechtsklick dem Blatt (Feld
    // kopieren), nicht der Karte.
    if (overPanel(x, y)) {
      event.preventDefault();
      return;
    }
    event.preventDefault();
    onPoint(x, y);
  }

  void onTouchStart(web.Event event) {
    // Wer ein Feld berührt, will tippen oder einfügen (langes Drücken öffnet
    // das Einfüge-Menü) – das ist keine Kartengeste.
    if (_fromEditable(event)) {
      cancelHold();
      return;
    }
    final touches = (event as web.TouchEvent).touches;
    if (touches.length != 1) {
      cancelHold();
      return;
    }
    final touch = touches.item(0);
    if (touch == null) return;
    startX = touch.clientX.toDouble();
    startY = touch.clientY.toDouble();
    cancelHold();
    hold = Timer(const Duration(milliseconds: 550), () {
      hold = null;
      if (!isActive()) return;
      if (overPanel(startX, startY)) return;
      onPoint(startX, startY);
    });
  }

  void onTouchMove(web.Event event) {
    if (hold == null) return;
    final touch = (event as web.TouchEvent).touches.item(0);
    if (touch == null) return;
    final dx = (touch.clientX.toDouble() - startX).abs();
    final dy = (touch.clientY.toDouble() - startY).abs();
    // Wer die Karte zieht, will nicht speichern.
    if (dx + dy > 12) cancelHold();
  }

  void onTouchEnd(web.Event _) => cancelHold();
  void onTouchCancel(web.Event _) => cancelHold();

  final contextMenu = onContextMenu.toJS;
  final touchStart = onTouchStart.toJS;
  final touchMove = onTouchMove.toJS;
  final touchEnd = onTouchEnd.toJS;
  final touchCancel = onTouchCancel.toJS;

  document.addEventListener('contextmenu', contextMenu);
  document.addEventListener('touchstart', touchStart);
  document.addEventListener('touchmove', touchMove);
  document.addEventListener('touchend', touchEnd);
  document.addEventListener('touchcancel', touchCancel);

  return () {
    cancelHold();
    document.removeEventListener('contextmenu', contextMenu);
    document.removeEventListener('touchstart', touchStart);
    document.removeEventListener('touchmove', touchMove);
    document.removeEventListener('touchend', touchEnd);
    document.removeEventListener('touchcancel', touchCancel);
  };
}

/// Ob das Ereignis aus einem Eingabefeld kommt.
///
/// Nicht nur das Ziel prüfen: Flutter-Web legt für die fokussierte Eingabe
/// eigene DOM-Knoten an und schickt Ereignisse auch auf das Karten-Canvas,
/// obwohl ein Feld den Fokus hat. Zwei Wege, die zusammen greifen:
/// der ganze Pfad des Ereignisses und das gerade fokussierte Element.
bool _fromEditable(web.Event event) {
  for (final node in event.composedPath().toDart) {
    if (node.isA<web.Element>() && _isEditable(node as web.Element)) {
      return true;
    }
  }
  final focused = web.document.activeElement;
  return focused != null && _isEditable(focused);
}

/// Eingabefelder behalten ihr eigenes Kontextmenü (Einfügen, Rechtschreibung).
bool _isEditable(web.EventTarget? target) {
  if (target == null) return false;
  // `is` funktioniert für JS-Interop-Typen nicht (unter Wasm prüft es nicht den
  // dahinterliegenden JS-Typ); `isA` entspricht `instanceof`.
  if (!target.isA<web.Element>()) return false;
  final element = target as web.Element;
  final tag = element.tagName.toUpperCase();
  if (tag == 'INPUT' || tag == 'TEXTAREA' || tag == 'SELECT') return true;
  final editable = element.getAttribute('contenteditable');
  return editable != null && editable != 'false';
}
