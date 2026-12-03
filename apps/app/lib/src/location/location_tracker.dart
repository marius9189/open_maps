import 'dart:async';

import 'package:geolocator/geolocator.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Standortbezug der App. Eigene Schnittstelle, damit der Puck nicht am
/// Tracking-Modus der Karte hängt: der Punkt bleibt sichtbar, auch wenn die
/// Karte woanders hinspringt.
abstract interface class LocationTracker {
  /// Einmalige Position; fragt beim ersten Mal die Berechtigung ab.
  Future<GeoPoint> current();

  /// Laufende Position, sobald die Berechtigung steht.
  Stream<GeoPoint> watch();
}

class GeolocatorLocationTracker implements LocationTracker {
  const GeolocatorLocationTracker();

  static const _settings = LocationSettings(
    accuracy: LocationAccuracy.high,
    distanceFilter: 5,
  );

  @override
  Future<GeoPoint> current() async {
    await _ensurePermission();
    final position = await Geolocator.getCurrentPosition(
      locationSettings: _settings,
    );
    return GeoPoint(position.latitude, position.longitude);
  }

  @override
  Stream<GeoPoint> watch() async* {
    await _ensurePermission();
    yield* Geolocator.getPositionStream(locationSettings: _settings)
        .map((p) => GeoPoint(p.latitude, p.longitude));
  }

  Future<void> _ensurePermission() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationUnavailable('Standortdienst ist aus.');
    }
    // Safari beantwortet `navigator.permissions.query({name: 'geolocation'})`
    // nicht (oder immer mit „prompt"). Der Fehler darf die eigentliche Anfrage
    // nicht verhindern – erst `getCurrentPosition` löst die Nachfrage aus.
    LocationPermission permission;
    try {
      permission = await Geolocator.checkPermission();
    } catch (_) {
      permission = LocationPermission.unableToDetermine;
    }
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw const LocationUnavailable('Standort nicht erlaubt.');
    }
  }
}

/// Bereits erteilt? Dann darf die App ohne Nachfrage mitlaufen.
Future<bool> locationAlreadyGranted() async {
  try {
    final permission = await Geolocator.checkPermission();
    return permission == LocationPermission.always ||
        permission == LocationPermission.whileInUse;
  } catch (_) {
    return false;
  }
}

class LocationUnavailable implements Exception {
  const LocationUnavailable(this.message);

  final String message;

  @override
  String toString() => message;
}
