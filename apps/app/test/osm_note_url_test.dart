import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/reports/osm_note_url.dart';

void main() {
  group('osmNoteUri', () {
    test('nimmt eine Notiz auf openstreetmap.org', () {
      expect(
        osmNoteUri('https://www.openstreetmap.org/note/4242')?.path,
        '/note/4242',
      );
    });

    test('weist fremde Schemata und Hosts ab', () {
      // Ein importierter Bestand könnte alles Mögliche enthalten; geöffnet
      // wird nur eine Notiz.
      expect(osmNoteUri('javascript:alert(1)'), isNull);
      expect(osmNoteUri('data:text/html,<script>alert(1)</script>'), isNull);
      expect(osmNoteUri('https://example.org/note/1'), isNull);
      expect(osmNoteUri('https://openstreetmap.org.evil.example/note/1'), isNull);
      expect(osmNoteUri('http://www.openstreetmap.org/note/1'), isNull);
    });

    test('weist Query, Fragment und andere Pfade ab', () {
      expect(
        osmNoteUri('https://www.openstreetmap.org/note/1?next=evil'),
        isNull,
      );
      expect(
        osmNoteUri('https://www.openstreetmap.org/note/1#x'),
        isNull,
      );
      expect(
        osmNoteUri('https://www.openstreetmap.org/user/ada'),
        isNull,
      );
      expect(
        osmNoteUri('https://www.openstreetmap.org/note/1/../../evil'),
        isNull,
      );
    });
  });
}
