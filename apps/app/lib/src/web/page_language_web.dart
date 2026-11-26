import 'package:web/web.dart' as web;

/// Setzt das `lang`-Attribut der Web-Seite, damit Screenreader und
/// Suchmaschinen die gewählte Sprache sehen.
void setPageLanguage(String languageCode) {
  web.document.documentElement?.setAttribute('lang', languageCode);
}
