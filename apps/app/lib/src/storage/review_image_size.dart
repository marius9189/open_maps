import 'dart:ui' show Size;

import 'review_image_size_stub.dart'
    if (dart.library.js_interop) 'review_image_size_web.dart' as platform;

/// Ermittelt die natürliche Größe eines Bildes über ein HTML-`<img>`.
///
/// Bewusst nicht über `NetworkImage`: Mangroves Dateidienst schickt keine
/// CORS-Kopfzeile, deshalb scheitert das Laden von Bytes im Browser. Ein
/// `<img>`-Element umgeht die Regel und kennt trotzdem `naturalWidth` und
/// `naturalHeight`. Ohne Browser gibt es `null`.
Future<Size?> reviewImageSize(String src) => platform.reviewImageSize(src);
