import 'package:web/web.dart' as web;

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

  final value = interactive ? '' : 'none';
  map.style.pointerEvents = value;
  final nodes = map.querySelectorAll('*');
  for (var i = 0; i < nodes.length; i++) {
    final element = nodes.item(i) as web.HTMLElement?;
    if (element != null) element.style.pointerEvents = value;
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
