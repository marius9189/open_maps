import 'package:flutter/widgets.dart' show Locale;

/// Die Sprache, in der die Quellen antworten sollen.
///
/// Ein Wert für die ganze App: `app.dart` setzt ihn auf die *aufgelöste*
/// Sprache (auch wenn die Einstellung der Systemsprache folgt); Photon,
/// Nominatim und Wikipedia lesen ihn bei jeder Anfrage. Ohne das antworteten
/// sie in einer englischen Oberfläche weiter auf Deutsch.
class Language {
  Language._();

  static String code = 'de';

  static void setFrom(Locale locale) {
    code = locale.languageCode == 'en' ? 'en' : 'de';
  }
}
