/// Prüft einen Notiz-Link, bevor die App ihn öffnet.
///
/// Die URL kann aus einem importierten Datenbestand stammen. Ohne Prüfung
/// würde die App jedes Schema starten, das `url_launcher` kennt – auch eines,
/// das im Browser Code in der App-Herkunft ausführt. Erlaubt ist deshalb nur
/// eine Notiz auf openstreetmap.org über HTTPS.
Uri? osmNoteUri(String? value) {
  if (value == null) return null;
  final uri = Uri.tryParse(value.trim());
  if (uri == null) return null;
  if (uri.scheme != 'https') return null;
  if (!uri.hasAuthority) return null;
  if (uri.userInfo.isNotEmpty) return null;
  if (uri.host != 'www.openstreetmap.org' && uri.host != 'openstreetmap.org') {
    return null;
  }
  if (uri.hasQuery || uri.hasFragment) return null;
  if (!RegExp(r'^/note/\d+/?$').hasMatch(uri.path)) return null;
  return uri;
}
