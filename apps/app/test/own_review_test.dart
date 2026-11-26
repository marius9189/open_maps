import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/places/own_review.dart';

/// Eigene Bewertung: Sterne und Notiz werden über den Button gespeichert.
void main() {
  testWidgets('Bewertung speichern schreibt Sterne und Notiz', (tester) async {
    final saved = <Place>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: OwnReviewSection(
              place: Place.create(lat: 52.37, lon: 9.73, name: 'Café'),
              onSave: (place) async => saved.add(place),
            ),
          ),
        ),
      ),
    );

    final button = find.widgetWithText(FilledButton, 'Privat speichern');
    expect(button, findsOneWidget);
    expect(tester.widget<FilledButton>(button).onPressed, isNull);

    await tester.tap(find.byTooltip('4 Sterne'));
    await tester.pump();
    expect(saved, isEmpty);

    await tester.tap(button);
    await tester.pump();
    expect(saved.single.myRating, 4);

    await tester.enterText(find.byType(TextField), 'Guter Kaffee');
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    expect(saved.last.myRating, 4);
    expect(saved.last.note, 'Guter Kaffee');
  });

  testWidgets('begrenzt die Notiz auf die Länge, die Mangrove annimmt',
      (tester) async {
    final saved = <Place>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: OwnReviewSection(
              place: Place.create(lat: 52.37, lon: 9.73, name: 'Café'),
              onSave: (place) async => saved.add(place),
            ),
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextField), 'x' * 1400);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Privat speichern'));
    await tester.pump();

    expect(saved.single.note, hasLength(maxReviewTextLength));
  });
}
