import 'dart:js_interop';

import 'package:web/web.dart' as web;

/// Rückfall für Strg+V, wenn die Taste nicht beim Flutter-Feld ankommt.
///
/// Die Karte ist ein HTML-Element unter der Flutter-Ebene und hält den
/// DOM-Fokus auf ihrem Canvas. Dann schickt der Browser Strg+V dorthin statt an
/// Flutters verstecktes Eingabefeld, und das Feld bleibt leer – der eigene
/// „Einfügen"-Knopf ist bisher der einzige Weg.
///
/// Liegt der Fokus dagegen in einem Eingabefeld, bleibt alles beim Browser und
/// Flutter; nur ohne Feld wird das Ereignis abgefangen und [onPaste] gerufen.
///
/// Gibt eine Funktion zurück, die den Zuhörer wieder abnimmt.
void Function() installPasteFallback(void Function() onPaste) {
  final document = web.document;

  void onKeyDown(web.Event event) {
    final key = event as web.KeyboardEvent;
    if (!(key.ctrlKey || key.metaKey)) return;
    if (key.key.toLowerCase() != 'v') return;
    if (_isEditable(document.activeElement)) return;
    key.preventDefault();
    onPaste();
  }

  final listener = onKeyDown.toJS;
  document.addEventListener('keydown', listener);
  return () => document.removeEventListener('keydown', listener);
}

bool _isEditable(web.Element? element) {
  if (element == null) return false;
  final tag = element.tagName.toUpperCase();
  if (tag == 'INPUT' || tag == 'TEXTAREA' || tag == 'SELECT') return true;
  final editable = element.getAttribute('contenteditable');
  return editable != null && editable != 'false';
}
