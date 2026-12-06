import 'dart:math';

const _alphabet = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

/// Erzeugt eine ULID: 48 Bit Zeit, 80 Bit Zufall, Crockford-Base32.
///
/// Monoton sortierbar, kollisionsfrei genug für private Daten und ohne
/// Abhängigkeit. GERS steht daneben als Herkunftsangabe, nicht als Ersatz.
String newId({DateTime? now, Random? random}) {
  var millis = (now ?? DateTime.now()).toUtc().millisecondsSinceEpoch;
  final rnd = random ?? Random.secure();
  final buffer = StringBuffer();
  // Keine Bitverschiebung: dart2js rechnet auf 32 Bit, `millis >> 35` wäre
  // dort `millis >> 3` – auf dem Web trüge jede ID dann eine falsche Zeit.
  // Division durch 32 ist auf VM und Web dasselbe.
  final time = List<int>.filled(10, 0);
  for (var i = 9; i >= 0; i--) {
    time[i] = millis % 32;
    millis ~/= 32;
  }
  for (final digit in time) {
    buffer.write(_alphabet[digit]);
  }
  for (var i = 0; i < 16; i++) {
    buffer.write(_alphabet[rnd.nextInt(32)]);
  }
  return buffer.toString();
}

/// ULID-artig: 26 Zeichen aus Crockford-Base32.
bool isValidId(String id) =>
    id.length == 26 && id.split('').every(_alphabet.contains);
