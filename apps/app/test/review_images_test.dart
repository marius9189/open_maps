import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:open_maps/src/widgets/review_images.dart';
import 'package:open_maps_core/open_maps_core.dart';

void main() {
  testWidgets('externe Bilder nutzen das HTML-Bildelement statt XHR',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReviewImageView(
            image: ReviewImage(
              src: 'https://files.mangrove.reviews/beispiel',
            ),
          ),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    final provider = image.image;
    expect(provider, isA<NetworkImage>());
    // Der Dateidienst schickt keine CORS-Kopfzeile. Ohne diese Strategie
    // bleibt das Bild im Browser leer, weil CanvasKit die Bytes per XHR holt.
    expect(
      (provider as NetworkImage).webHtmlElementStrategy,
      WebHtmlElementStrategy.prefer,
    );
  });

  testWidgets('ein Bild aus data:-URI wird aus Bytes gezeichnet',
      (tester) async {
    const png =
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ'
        'AAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: ReviewImageView(image: ReviewImage(src: png)),
        ),
      ),
    );

    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<MemoryImage>());
  });
}
