import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/places/poi_info.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Kein Kopierknopf je Zeile mehr: langes Drücken oder Rechtsklick öffnet
/// „Feld kopieren".
void main() {
  Future<void> pump(WidgetTester tester) => tester.pumpWidget(
    MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: PoiInfoSection(
          source: _Details(),
          point: const GeoPoint(52.37, 9.73),
          name: 'Café',
        ),
      ),
    ),
  );

  testWidgets('kein Kopierknopf in der Zeile', (tester) async {
    await pump(tester);
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.copy), findsNothing);
  });

  testWidgets('langes Drücken bietet Kopieren an', (tester) async {
    await pump(tester);
    await tester.pumpAndSettle();

    await tester.longPress(find.textContaining('Lister Meile'));
    await tester.pumpAndSettle();

    expect(find.text('Adresse kopieren'), findsOneWidget);
  });

  testWidgets('Rechtsklick bietet Kopieren an', (tester) async {
    await pump(tester);
    await tester.pumpAndSettle();

    await tester.tapAt(
      tester.getCenter(find.text('https://cafe.example')),
      buttons: kSecondaryButton,
    );
    await tester.pumpAndSettle();

    expect(find.text('Website kopieren'), findsOneWidget);
  });
}

class _Details implements PoiDetailsSource {
  @override
  Future<PoiDetails?> forPoi({
    required GeoPoint point,
    String? name,
    String? sourceRef,
  }) async => const PoiDetails(
    street: 'Lister Meile',
    houseNumber: '12',
    postcode: '30159',
    city: 'Hannover',
    website: 'https://cafe.example',
  );
}
