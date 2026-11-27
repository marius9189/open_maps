/// Fremde JSON-Werte lesen, ohne zu werfen.
///
/// `json['note'] as String?` wirft einen `TypeError`, sobald dort eine Zahl
/// steht – und reißt damit den ganzen Lesevorgang mit. Ein falscher Typ ergibt
/// hier `null`; was fehlt, entscheidet der Aufrufer.
String? stringValue(Object? value) => value is String ? value : null;

int? intValue(Object? value) => value is num ? value.toInt() : null;

double? doubleValue(Object? value) => value is num ? value.toDouble() : null;

bool? boolValue(Object? value) => value is bool ? value : null;

List? listValue(Object? value) => value is List ? value : null;

Map? mapValue(Object? value) => value is Map ? value : null;

/// Ersatz für ein fehlendes Datum: fest, damit eine Zeile beim nächsten Laden
/// nicht stillschweigend neu datiert wird.
final DateTime epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
