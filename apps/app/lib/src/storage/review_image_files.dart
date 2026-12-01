import 'package:open_maps_core/open_maps_core.dart';

import 'review_image_file_stub.dart'
    if (dart.library.js_interop) 'review_image_file_web.dart'
    as platform;

/// Bilder auswählen und für die App vorbereiten.
///
/// Die Auswahl läuft im Browser: Das Bild wird verkleinert und über ein
/// Canvas neu als JPEG geschrieben. Dabei fallen sämtliche Metadaten weg –
/// EXIF, GPS, Kameramodell und Zeitstempel –, bevor das Bild das Gerät
/// verlässt. Das gilt für private Bilder wie für die, die später zu Mangrove
/// hochgeladen werden.
abstract interface class ReviewImageFiles {
  /// Ohne Dateidialog gibt es nichts anzubieten.
  bool get supported;

  /// Öffnet den Dateidialog. Gibt `null` zurück, wenn nichts gewählt wurde.
  /// [abort] beendet ihn ohne Auswahl, wenn die Oberfläche den Vorgang
  /// abbricht.
  Future<List<ReviewImage>?> pick({
    int max = ReviewImage.maxCount,
    Future<void>? abort,
  });
}

/// Der richtige Weg im Browser.
class BrowserReviewImageFiles implements ReviewImageFiles {
  const BrowserReviewImageFiles();

  @override
  bool get supported => platform.reviewImageFilesSupported;

  @override
  Future<List<ReviewImage>?> pick({
    int max = ReviewImage.maxCount,
    Future<void>? abort,
  }) => platform.pickReviewImages(max: max, abort: abort);
}
