import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:open_maps/src/places/own_review.dart';
import 'package:open_maps/src/storage/review_image_files.dart';
import 'package:open_maps/src/widgets/review_images.dart';

/// Ein winziges PNG, damit die Vorschau ohne Netz auskommt.
const _png =
    'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ'
    'AAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

class _FakeImageFiles implements ReviewImageFiles {
  _FakeImageFiles(this._images);

  final List<ReviewImage> _images;

  @override
  bool get supported => true;

  @override
  Future<List<ReviewImage>?> pick({
    int max = ReviewImage.maxCount,
    Future<void>? abort,
  }) async =>
      _images.take(max).toList();
}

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

  testWidgets('Bilder der veröffentlichten Bewertung lassen sich übernehmen',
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
              publishedImages: const [ReviewImage(src: _png, label: 'Theke')],
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Bilder hinzufügen'));
    await tester.pump();
    final transfer = find.text('Aus veröffentlichter Bewertung übernehmen (1)');
    expect(transfer, findsOneWidget);

    await tester.tap(transfer);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'Privat speichern'));
    await tester.pump();

    expect(saved.single.images, const [
      ReviewImage(src: _png, label: 'Theke'),
    ]);
  });

  testWidgets('ein Bild öffnet sich groß und schließt über das X',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('de'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: SingleChildScrollView(
            child: OwnReviewSection(
              place: Place.create(lat: 52.37, lon: 9.73, name: 'Café')
                  .copyWith(images: const [ReviewImage(src: _png)]),
              onSave: (place) async {},
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(ReviewImageView));
    // Kein pumpAndSettle: solange das Bild noch dekodiert, dreht der
    // Ladekreis und die Oberfläche käme nie zur Ruhe.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Dialog), findsOneWidget);
    expect(find.byTooltip('Schließen'), findsOneWidget);

    await tester.tap(find.byTooltip('Schließen'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(Dialog), findsNothing);
  });

  testWidgets('ein eigenes Bild landet in der privaten Bewertung',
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
              imageFiles: _FakeImageFiles(const [ReviewImage(src: _png)]),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Bilder hinzufügen'));
    await tester.pump();
    await tester.tap(find.text('Eigenes Bild auswählen'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Privat speichern'));
    await tester.pump();

    expect(saved.single.images, const [ReviewImage(src: _png)]);
  });
}
