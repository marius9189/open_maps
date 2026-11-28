import 'package:web/web.dart' as web;

/// Nimmt `code` und `state` aus der Adresszeile, nachdem der Rücksprung
/// eingelöst wurde. Sonst löst ein Neuladen denselben, bereits verbrauchten
/// Code noch einmal ein.
void cleanOsmRedirect() {
  final uri = Uri.base;
  final params = Map<String, String>.of(uri.queryParameters)
    ..remove('code')
    ..remove('state');
  final next = uri.replace(queryParameters: params.isEmpty ? null : params);
  web.window.history.replaceState(null, '', next.toString());
}
