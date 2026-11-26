// Der Flutter-Lader, unverändert bis auf eines: Flutters eigener Service
// Worker wird nicht mehr gestartet. Er ist abgekündigt, meldet sich beim ersten
// Aktivieren selbst ab – und teilt sich den Scope mit unserem Start-Cache
// (web/sw.js), würde ihn also verdrängen. Der Start-Cache übernimmt das.
//
// Die Platzhalter setzt `flutter build web` ein; die Datei bleibt so auch im
// Entwicklungsbetrieb gültig.

{{flutter_js}}
{{flutter_build_config}}

_flutter.loader.load();
