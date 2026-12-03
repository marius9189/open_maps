import 'package:open_maps_core/open_maps_core.dart';
import 'package:test/test.dart';

void main() {
  group('isCompleteOsmRef', () {
    test('nimmt nur Typ und Kennung', () {
      expect(isCompleteOsmRef('osm:node/123'), isTrue);
      expect(isCompleteOsmRef('osm:way/123'), isTrue);
      expect(isCompleteOsmRef('osm:relation/123'), isTrue);
      expect(parseOsmRef('osm:node/123'), (type: 'node', id: 123));
    });

    test('weist die Zahl aus der Kachel ab', () {
      expect(isCompleteOsmRef('osm:123'), isFalse);
      expect(isCompleteOsmRef(null), isFalse);
      expect(isCompleteOsmRef('photon:node/123'), isFalse);
      expect(parseOsmRef('osm:123'), isNull);
    });
  });

  group('namesLikelySamePlace', () {
    test('erkennt Schreibweise und Zusatz', () {
      expect(namesLikelySamePlace('REWE', 'rewe'), isTrue);
      expect(namesLikelySamePlace('dm', 'dm-drogerie markt'), isTrue);
      expect(namesLikelySamePlace('Wilma Wunder', 'Wilma Wunder Hannover'),
          isTrue);
    });

    test('trennt andere Orte', () {
      expect(namesLikelySamePlace('Café A', 'Café B'), isFalse);
      expect(namesLikelySamePlace('Bäckerei Meyer', 'Metzgerei Meyer'), isFalse);
      expect(namesLikelySamePlace('', 'Café'), isFalse);
    });
  });
}
