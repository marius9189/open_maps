/// Rückfall für Strg+V, wenn die Taste nicht beim Flutter-Feld ankommt.
///
/// Nicht-Web: nichts zu tun.
void Function() installPasteFallback(void Function() onPaste) => () {};
