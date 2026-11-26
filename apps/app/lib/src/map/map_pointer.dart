import 'package:flutter/widgets.dart';

import 'map_pointer_stub.dart'
    if (dart.library.js_interop) 'map_pointer_web.dart' as platform;

/// Ob gerade eine Route über der Karte liegt (Blatt, Dialog, Editor).
///
/// Die Karte ist ein HTML-Element unter der Flutter-Ebene und bekäme sonst die
/// Gesten ab, die der Oberfläche darüber gelten.
final routesAboveMap = ValueNotifier<bool>(false);

/// Schaltet die Karte ab, solange eine Route über ihr liegt.
///
/// **Einmal zentral, nicht je Blatt.** Ein `PointerInterceptor` an jedem
/// einzelnen Blatt wurde schon mehrfach vergessen; der Beobachter sieht jede
/// Route und gilt damit auch für später hinzugefügte Blätter und Dialoge.
class MapPointerObserver extends NavigatorObserver {
  int _depth = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _depth++;
    _apply();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_depth > 0) _depth--;
    _apply();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (_depth > 0) _depth--;
    _apply();
  }

  /// Die Kartenseite selbst ist die erste Route; erst darüber wird abgeschaltet.
  void _apply() {
    final interactive = _depth <= 1;
    routesAboveMap.value = !interactive;
    platform.setMapInteractive(interactive);
  }
}

/// Einmal angelegt und bei `MaterialApp.navigatorObservers` angemeldet.
final mapPointerObserver = MapPointerObserver();
