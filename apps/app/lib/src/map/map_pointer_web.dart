import 'package:web/web.dart' as web;

/// Die Inline-Werte, die vor dem Abschalten galten. Nur sie werden
/// zurückgeschrieben: die Karte setzt `pointer-events: none` an manchen
/// Bedienelementen absichtlich selbst, und ein pauschales `''` würde das
/// löschen.
final Map<web.HTMLElement, String> _savedPointerEvents = {};

/// Schaltet die Karte als Zeigerziel ab oder wieder an.
///
/// Die Karte ist ein HTML-Element **unter** der Flutter-Ebene. Flutter zeichnet
/// Blätter und Dialoge darüber, aber der Browser schickt Zeigerereignisse an
/// das oberste DOM-Element – ohne diesen Riegel bekommt die Karte die Wisch-
/// und Mausrad-Gesten ab, die eigentlich der Oberfläche gelten, und bewegt sich
/// beim Scrollen und Tippen mit.
///
/// [interactive] `false` setzt `pointer-events: none` auf den Kartencontainer
/// **und alle seine Kinder**: die Bedienelemente der Karte (Zoom, Attribution)
/// schalten sich per CSS selbst wieder an und würden sonst weiter fangen.
void setMapInteractive(bool interactive) {
  final map = _mapElement();
  if (map == null) return;

  if (interactive) {
    _savedPointerEvents.forEach((element, value) {
      element.style.pointerEvents = value;
    });
    _savedPointerEvents.clear();
    return;
  }

  void disable(web.HTMLElement element) {
    _savedPointerEvents.putIfAbsent(
      element,
      () => element.style.pointerEvents,
    );
    element.style.pointerEvents = 'none';
  }

  disable(map);
  final nodes = map.querySelectorAll('*');
  for (var i = 0; i < nodes.length; i++) {
    final element = nodes.item(i) as web.HTMLElement?;
    if (element != null) disable(element);
  }
}

/// Der Kartencontainer. MapLibre setzt die Klasse selbst; als Rückfall dient
/// das Canvas, von dem aus der Container gesucht wird.
web.HTMLElement? _mapElement() {
  final map = web.document.querySelector('.maplibregl-map');
  if (map != null) return map as web.HTMLElement;
  final canvas = web.document.querySelector('canvas.maplibregl-canvas');
  return canvas?.parentElement as web.HTMLElement?;
}
