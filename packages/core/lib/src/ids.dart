import 'dart:math';

const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// Erzeugt eine ULID: 48 Bit Zeit, 80 Bit Zufall, Crockford-Base32.
///
/// Monoton sortierbar, kollisionsfrei genug für private Daten und ohne
/// Abhängigkeit. Wird später durch GERS ergänzt, nicht ersetzt.
String newId({DateTime? now, Random? random}) {
  final millis = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
  final rnd = random ?? Random.secure();
  final buffer = StringBuffer();
  for (var i = 9; i >= 0; i--) {
    buffer.write(_alphabet[(millis >> (i * 5)) & 31]);
  }
  for (var i = 0; i < 16; i++) {
    buffer.write(_alphabet[rnd.nextInt(32)]);
  }
  return buffer.toString();
}

/// ULID-artig: 26 Zeichen aus Crockford-Base32.
bool isValidId(String id) =>
    id.length == 26 && id.split('').every(_alphabet.contains);
