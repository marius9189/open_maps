import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/categories.dart';
import 'package:open_maps/src/places/own_review.dart';
import 'package:open_maps_core/open_maps_core.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every stored category has its own translation', () async {
    for (final locale in const [Locale('de'), Locale('en')]) {
      final l10n = await AppLocalizations.delegate.load(locale);
      final other = l10n.categoryOther;
      for (final category in placeCategories) {
        final label = categoryName(l10n, category.id);
        expect(label, isNotEmpty, reason: '${locale.languageCode}/${category.id}');
        if (category.id != 'other') {
          expect(
            label,
            isNot(other),
            reason: '${locale.languageCode}/${category.id} fällt auf Sonstiges',
          );
        }
      }
    }
  });

  testWidgets('englische Oberfläche nutzt englische Texte', (tester) async {
    final saved = <Place>[];
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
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

    expect(find.text('Private'), findsOneWidget);
    expect(find.text('Save privately'), findsOneWidget);
    expect(find.byTooltip('1 star'), findsOneWidget);
    // Unbewertet steht neben den Sternen nichts; die Zahl kommt mit den Sternen.
    expect(find.text('4 of 5'), findsNothing);

    await tester.tap(find.byTooltip('4 stars'));
    await tester.pump();
    expect(find.text('4 of 5'), findsOneWidget);
    expect(saved, isEmpty);
  });
}
