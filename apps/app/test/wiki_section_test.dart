import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/places/wiki_section.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Die Slideshow zeigt drei Treffer, lässt sich wischen und per Pfeil
/// blättern; „Weitere laden" sitzt auf der letzten Kachel.
void main() {
  WikiArticle article(String title) => WikiArticle(
        title: title,
        extract: 'Einleitung zu $title.',
        url: 'https://example.org/$title',
      );

  final articles = [
    article('Rathaus'),
    article('Altes Rathaus'),
    article('Rathausplatz'),
    article('Nachbargebäude A'),
    article('Nachbargebäude B'),
  ];

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: WikiSection(
              source: _FakeWiki(articles),
              point: const GeoPoint(52.37, 9.73),
              name: 'Rathaus',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('zeigt drei Treffer mit rechtem Pfeil', (tester) async {
    await pump(tester);

    expect(find.text('Wikipedia in der Nähe'), findsOneWidget);
    expect(find.text('Rathaus'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.text('Weitere laden'), findsNothing);
  });

  testWidgets('Wischen mit der Maus geht', (tester) async {
    await pump(tester);

    await tester.drag(
      find.byType(PageView),
      const Offset(-600, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();

    expect(find.text('Altes Rathaus'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
  });

  testWidgets('Weitere laden auf der letzten Kachel füllt auf', (tester) async {
    await pump(tester);

    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byIcon(Icons.chevron_right));
      await tester.pumpAndSettle();
    }

    expect(find.text('Weitere laden'), findsOneWidget);
    await tester.tap(find.text('Weitere laden'));
    await tester.pumpAndSettle();

    // Der Nachbar rückt an dieselbe Stelle nach; weiter bis zur letzten Kachel.
    expect(find.text('Nachbargebäude A'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.chevron_right));
    await tester.pumpAndSettle();

    expect(find.text('Nachbargebäude B'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    expect(find.byIcon(Icons.chevron_left), findsOneWidget);
  });
}

class _FakeWiki implements WikiSource {
  _FakeWiki(this._articles);

  final List<WikiArticle> _articles;

  @override
  Future<List<WikiArticle>> near(
    GeoPoint point, {
    String? name,
    double radiusMeters = 600,
    int limit = 3,
    bool nameSearch = true,
    String? countryCode,
  }) async =>
      _articles.take(limit).toList();
}
