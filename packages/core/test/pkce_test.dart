import 'package:open_maps_core/open_maps_core.dart';
import 'package:test/test.dart';

void main() {
  group('Pkce', () {
    test('S256 stimmt mit dem Beispiel aus RFC 7636 überein', () {
      const verifier = 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk';

      expect(Pkce.challenge(verifier), 'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM');
    });

    test('Verifier sind zufällig und ohne Füllzeichen', () {
      final a = Pkce.verifier();
      final b = Pkce.verifier();

      expect(a, isNot(b));
      expect(a.contains('='), isFalse);
      expect(a.length, greaterThanOrEqualTo(43));
    });
  });
}
