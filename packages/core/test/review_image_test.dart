import 'package:open_maps_core/open_maps_core.dart';
import 'package:test/test.dart';

void main() {
  group('ReviewImage', () {
    test('liest Objekte, alte Zeichenketten und überspringt Unbrauchbares', () {
      final images = ReviewImage.listFromJson([
        {'src': 'https://files.mangrove.reviews/a', 'label': ' Eingang '},
        'https://files.mangrove.reviews/b',
        {'src': ''},
        {'label': 'ohne Adresse'},
        42,
      ]);

      expect(images, [
        const ReviewImage(
          src: 'https://files.mangrove.reviews/a',
          label: 'Eingang',
        ),
        const ReviewImage(src: 'https://files.mangrove.reviews/b'),
      ]);
    });

    test('begrenzt auf fünf Bilder', () {
      final images = ReviewImage.listFromJson([
        for (var i = 0; i < ReviewImage.maxCount + 3; i++)
          {'src': 'https://files.mangrove.reviews/$i'},
      ]);
      expect(images, hasLength(ReviewImage.maxCount));
    });

    test('unterscheidet lokale von öffentlichen Adressen', () {
      expect(
        const ReviewImage(src: 'data:image/jpeg;base64,AAAA').isLocal,
        isTrue,
      );
      expect(
        const ReviewImage(src: 'https://files.mangrove.reviews/a').isLocal,
        isFalse,
      );
    });
  });

  group('Ort mit Bildern', () {
    test('nimmt private Bilder in JSON auf und liest sie zurück', () {
      final now = DateTime.utc(2026, 1, 2);
      final place = Place(
        id: 'p1',
        lat: 52.37,
        lon: 9.73,
        name: 'Café',
        createdAt: now,
        updatedAt: now,
        images: const [
          ReviewImage(src: 'data:image/jpeg;base64,AAAA'),
          ReviewImage(
            src: 'https://files.mangrove.reviews/b',
            label: 'Terrasse',
          ),
        ],
      );

      final copy = Place.tryFromJson(place.toJson());

      expect(copy, isNotNull);
      expect(copy!.images, place.images);
      expect(copy.copyWith(images: const []).images, isEmpty);
    });

    test('veröffentlichte Bewertung trägt ihre Bilder', () {
      final review = PublishedReview(
        subject: 'geo:0,0?q=Test&u=25',
        signature: 'sig',
        rating: 4,
        publishedAt: DateTime.utc(2026, 1, 2),
        images: const [
          ReviewImage(src: 'https://files.mangrove.reviews/a'),
        ],
      );

      final copy = PublishedReview.tryFromJson(review.toJson());

      expect(copy, isNotNull);
      expect(copy!.images, review.images);
      expect(
        review.differsFrom(
          rating: 4,
          images: const [],
        ),
        isTrue,
      );
    });
  });
}
