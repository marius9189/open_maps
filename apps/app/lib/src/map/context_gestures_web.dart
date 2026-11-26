import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Rechtsklick und langes Drücken auf der Karte.
///
/// Das Karten-Canvas ist ein DOM-Element und schluckt Flutter-Gestenerkennung;
/// deshalb hängen die Ereignisse am Dokument. Koordinaten kommen als
/// Viewport-Pixel zurück und werden vom Aufrufer in Kartenkoordinaten
/// umgerechnet.
void installContextGestures({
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

  document.addEventListener(
    'contextmenu',
    (web.Event event) {
      if (!isActive()) return;
      if (_isEditable(event.target)) return;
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
    }.toJS,
  );

  document.addEventListener(
    'touchstart',
    (web.Event event) {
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
    }.toJS,
  );

  document.addEventListener(
    'touchmove',
    (web.Event event) {
      if (hold == null) return;
      final touch = (event as web.TouchEvent).touches.item(0);
      if (touch == null) return;
      final dx = (touch.clientX.toDouble() - startX).abs();
      final dy = (touch.clientY.toDouble() - startY).abs();
      // Wer die Karte zieht, will nicht speichern.
      if (dx + dy > 12) cancelHold();
    }.toJS,
  );

  document.addEventListener(
    'touchend',
    ((web.Event _) {
      cancelHold();
    }).toJS,
  );
  document.addEventListener(
    'touchcancel',
    ((web.Event _) {
      cancelHold();
    }).toJS,
  );
}

/// Eingabefelder behalten ihr eigenes Kontextmenü (Einfügen, Rechtschreibung).
bool _isEditable(web.EventTarget? target) {
  if (target == null) return false;
  if (target is! web.Element) return false;
  final tag = target.tagName.toUpperCase();
  if (tag == 'INPUT' || tag == 'TEXTAREA' || tag == 'SELECT') return true;
  final editable = target.getAttribute('contenteditable');
  if (editable != null && editable != 'false') return true;
  // Flutter-Web rendert Texteingaben in eigene DOM-Knoten.
  return target.closest('input, textarea, [contenteditable]') != null;
}
