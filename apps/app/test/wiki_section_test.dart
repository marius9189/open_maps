import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/places/wiki_section.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Die Artikel stehen als Liste im Blatt: die ersten drei sofort, der Rest
/// hinter „Weitere Artikel". Keine Slideshow, keine Pfeile mehr.
void main() {
  WikiArticle article(String title, {String? extract}) => WikiArticle(
    title: title,
    extract: extract ?? 'Einleitung zu $title.',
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

  testWidgets('zeigt die drei nächsten Artikel als Liste', (tester) async {
    await pump(tester);

    expect(find.text('Wikipedia in der Nähe'), findsOneWidget);
    expect(find.text('Rathaus'), findsOneWidget);
    expect(find.text('Altes Rathaus'), findsOneWidget);
    expect(find.text('Rathausplatz'), findsOneWidget);
    expect(find.text('Nachbargebäude A'), findsNothing);
    expect(find.text('2 weitere Artikel'), findsOneWidget);
    // Auch ohne Bild steht der Bildplatz da, damit alle Überschriften auf
    // derselben Höhe beginnen.
    expect(find.byIcon(Icons.article_outlined), findsNWidgets(3));
  });

  testWidgets('keine Slideshow mehr', (tester) async {
    await pump(tester);

    expect(find.byType(PageView), findsNothing);
    expect(find.byIcon(Icons.chevron_left), findsNothing);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
  });

  testWidgets('„Weitere Artikel" nimmt die Nachbarn dazu', (tester) async {
    await pump(tester);

    await tester.tap(find.text('2 weitere Artikel'));
    await tester.pumpAndSettle();

    expect(find.text('Nachbargebäude A'), findsOneWidget);
    expect(find.text('Nachbargebäude B'), findsOneWidget);
    expect(find.text('2 weitere Artikel'), findsNothing);
    expect(find.text('Weniger anzeigen'), findsOneWidget);
  });

  testWidgets('„Weniger anzeigen" reduziert wieder auf drei Artikel',
      (tester) async {
    await pump(tester);

    await tester.tap(find.text('2 weitere Artikel'));
    await tester.pumpAndSettle();
    expect(find.text('Nachbargebäude B'), findsOneWidget);

    await tester.tap(find.text('Weniger anzeigen'));
    await tester.pumpAndSettle();

    expect(find.text('Rathausplatz'), findsOneWidget);
    expect(find.text('Nachbargebäude A'), findsNothing);
    expect(find.text('Nachbargebäude B'), findsNothing);
    expect(find.text('2 weitere Artikel'), findsOneWidget);
    expect(find.text('Weniger anzeigen'), findsNothing);
  });

  testWidgets('lange Einleitung lässt sich auf- und wieder zuklappen',
      (tester) async {
    final long = 'Die Ludwigskirche ist eine neugotische Kirche, ' * 12;
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: WikiSection(
              source: _FakeWiki([article('Rathaus', extract: long)]),
              point: const GeoPoint(52.37, 9.73),
              name: 'Rathaus',
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Zugeklappt: zwei Zeilen, dazu der Weg zum Aufklappen mit Pfeil nach unten.
    expect(tester.widget<Text>(find.text(long)).maxLines, 2);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    await tester.tap(find.text('mehr'));
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.text(long)).maxLines, isNull);
    expect(find.byIcon(Icons.expand_less), findsOneWidget);
    expect(find.text('weniger'), findsOneWidget);

    await tester.tap(find.text('weniger'));
    await tester.pumpAndSettle();

    expect(tester.widget<Text>(find.text(long)).maxLines, 2);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    expect(find.text('mehr'), findsOneWidget);
    expect(find.text('weniger'), findsNothing);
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
  }) async => _articles.take(limit).toList();
}
