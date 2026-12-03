import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/l10n/generated/app_localizations.dart';
import 'package:open_maps/src/widgets/reviews_section.dart';
import 'package:open_maps_core/open_maps_core.dart';

class _FakeSource implements ReviewSource {
  _FakeSource(this.reviews);

  final List<Review> reviews;

  @override
  DateTime? get lastFetchedAt => null;

  @override
  Future<List<Review>> forSubject(String geoUri) async => reviews;

  @override
  Future<List<Review>> inBounds(GeoBounds bounds) async => reviews;
}

void main() {
  testWidgets('ohne Nickname steht Anonym an der Bewertung', (tester) async {
    final source = _FakeSource([
      Review(
        id: 'a',
        subject: 'geo:52.37,9.73',
        rating: 4,
        createdAt: DateTime.utc(2026, 1, 1),
      ),
    ]);

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('de'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: ReviewsSection(subject: 'geo:52.37,9.73', source: source),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Anonym'), findsOneWidget);
  });
}
