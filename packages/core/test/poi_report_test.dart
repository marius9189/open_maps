import 'package:open_maps_core/open_maps_core.dart';
import 'package:test/test.dart';

PoiReport _report({
  PoiReportKind kind = PoiReportKind.hours,
  String title = 'Bäckerei Meier',
  String? osmRef = 'osm:node/123',
  String? categoryId,
  String? newValue,
  String? message,
}) =>
    PoiReport(
      id: 'r',
      kind: kind,
      title: title,
      point: const GeoPoint(52.3712, 9.7321),
      osmRef: osmRef,
      categoryId: categoryId,
      newValue: newValue,
      message: message,
      createdAt: DateTime.utc(2026, 11, 28),
      updatedAt: DateTime.utc(2026, 11, 28),
    );

void main() {
  group('OsmNoteText', () {
    test('neuer Ort nennt Name, OSM-Tag und Position', () {
      final text = OsmNoteText.build(
        _report(
          kind: PoiReportKind.newPlace,
          title: 'Café Kranz',
          osmRef: null,
          categoryId: 'cafe',
        ),
        locale: 'de',
      );

      expect(text, contains('Neuer Ort'));
      expect(text, contains('Café Kranz'));
      expect(text, contains('amenity=cafe'));
      expect(text, contains('52.37120, 9.73210'));
      expect(text, isNot(contains('OSM:')));
    });

    test('Korrektur nennt das Objekt und den Grund', () {
      final text = OsmNoteText.build(_report(), locale: 'de');

      expect(text, contains('Korrektur an einem Ort'));
      expect(text, contains('node/123'));
      expect(text, contains('Öffnungszeiten stimmen nicht'));
    });

    test('englische Fassung für die englische Oberfläche', () {
      final text = OsmNoteText.build(
        _report(newValue: 'Mon-Fri 07:00-18:00'),
        locale: 'en',
      );

      expect(text, contains('Correction to a place'));
      expect(text, contains('New opening hours'));
      expect(text, contains('Mon-Fri 07:00-18:00'));
    });

    test('Freitext wird auf eine Zeile gebracht', () {
      final text = OsmNoteText.build(
        _report(message: 'Erste Zeile\n\nZweite\tZeile\u0007'),
        locale: 'de',
      );

      expect(text, contains('Hinweis: Erste Zeile Zweite Zeile'));
      expect(text.split('\n').where((l) => l.startsWith('Hinweis')), hasLength(1));
    });

    test('Richtungs- und Nullbreitenzeichen werden entfernt', () {
      // U+202E dreht den sichtbaren Text; U+200B ist unsichtbar. In einer
      // öffentlichen Notiz haben beide nichts zu suchen.
      final text = OsmNoteText.build(
        _report(message: 'Bäckerei\u202e umgezogen\u200b'),
        locale: 'de',
      );

      expect(text.contains('\u202e'), isFalse);
      expect(text.contains('\u200b'), isFalse);
      expect(text, contains('Bäckerei umgezogen'));
    });

    test('bleibt unter der Obergrenze', () {
      final text = OsmNoteText.build(
        _report(message: 'x' * 5000),
        locale: 'de',
      );

      expect(text.length, lessThanOrEqualTo(OsmNoteText.maxLength));
    });

    test('eine Schließung braucht keine Kategorie', () {
      final text = OsmNoteText.build(
        _report(kind: PoiReportKind.closed),
        locale: 'de',
      );

      expect(text, isNot(contains('Kategorie')));
      expect(text, contains('geschlossen'));
    });

    test('eine unvollständige OSM-Kennung wird nicht genannt', () {
      // Der Kachel-Layer liefert teils nur `osm:12345`; ohne Node/Way wäre die
      // Zeile für Mapper irreführend.
      final text = OsmNoteText.build(
        _report(osmRef: 'osm:12345'),
        locale: 'de',
      );

      expect(text, isNot(contains('OSM:')));
      expect(text, contains('Position:'));
    });

    test('eine Neuanlage nimmt die weiteren Angaben mit', () {
      final text = OsmNoteText.build(
        _report(
          kind: PoiReportKind.newPlace,
          title: 'Café Kranz',
          osmRef: null,
          categoryId: 'cafe',
        ).copyWith(
          attributes: {
            'addr': 'Lister Meile 12, 30159 Hannover',
            'website': 'https://cafe-kranz.example',
            'opening_hours': 'Mo–Fr 09:00–18:00',
          },
        ),
        locale: 'de',
      );

      expect(text, contains('Adresse: Lister Meile 12, 30159 Hannover'));
      expect(text, contains('Website: https://cafe-kranz.example'));
      expect(text, contains('Öffnungszeiten: Mo–Fr 09:00–18:00'));
      // Nicht ausgefüllt, also keine leere Zeile.
      expect(text, isNot(contains('Telefon')));
    });

    test('englische Fassung der weiteren Angaben', () {
      final text = OsmNoteText.build(
        _report(kind: PoiReportKind.newPlace, osmRef: null).copyWith(
          attributes: {'phone': '+49 511 123'},
        ),
        locale: 'en',
      );

      expect(text, contains('Phone: +49 511 123'));
    });
  });
}
