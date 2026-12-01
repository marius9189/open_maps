import 'dart:async';
import 'dart:js_interop';
import 'dart:math' as math;

import 'package:open_maps_core/open_maps_core.dart';
import 'package:web/web.dart' as web;

const reviewImageFilesSupported = true;

/// Längste Kante des gespeicherten Bildes. Reicht für die Anzeige im Blatt
/// und hält die Ablage klein; Mangroves eigene App skaliert genauso.
const _maxEdge = 1000;

/// Öffnet den Dateidialog und gibt verkleinerte JPEG-Bilder als `data:`-URIs
/// zurück. Das Neuzeichnen über ein Canvas entfernt alle Metadaten des
/// Originals (EXIF, GPS, Kameramodell, Aufnahmezeit).
Future<List<ReviewImage>?> pickReviewImages({
  int max = ReviewImage.maxCount,
  Future<void>? abort,
}) {
  final completer = Completer<List<ReviewImage>?>();
  final input = web.HTMLInputElement()
    ..type = 'file'
    ..accept = 'image/*'
    ..multiple = true;

  void finish(List<ReviewImage>? value) {
    input.remove();
    if (!completer.isCompleted) completer.complete(value);
  }

  input.onchange = ((web.Event _) {
    unawaited(_collect(input, max, finish));
  }).toJS;
  input.oncancel = ((web.Event _) => finish(null)).toJS;

  final body = web.document.body;
  if (body == null) return Future<List<ReviewImage>?>.value();
  body.append(input);
  input.click();
  abort?.then((_) => finish(null));
  return completer.future;
}

Future<void> _collect(
  web.HTMLInputElement input,
  int max,
  void Function(List<ReviewImage>?) finish,
) async {
  final files = input.files;
  if (files == null || files.length == 0) {
    finish(null);
    return;
  }
  final images = <ReviewImage>[];
  for (var i = 0; i < files.length && images.length < max; i++) {
    final file = files.item(i);
    if (file == null || !file.type.startsWith('image/')) continue;
    final dataUrl = await _readAsDataUrl(file);
    if (dataUrl == null) continue;
    final resized = await _resizeToJpeg(dataUrl);
    if (resized != null) images.add(ReviewImage(src: resized));
  }
  finish(images.isEmpty ? null : images);
}

Future<String?> _readAsDataUrl(web.File file) {
  final completer = Completer<String?>();
  final reader = web.FileReader();
  reader.onload = ((web.Event _) {
    final result = reader.result;
    completer.complete(result == null ? null : result.dartify() as String?);
  }).toJS;
  reader.onerror = ((web.Event _) => completer.complete(null)).toJS;
  reader.readAsDataURL(file);
  return completer.future;
}

/// Zeichnet das Bild auf ein Canvas und liest es als JPEG zurück. Dieser Weg
/// schreibt nur Pixel – kein EXIF, kein GPS, keine sonstigen Metadaten.
Future<String?> _resizeToJpeg(String dataUrl) {
  final completer = Completer<String?>();
  final image = web.HTMLImageElement();
  image.onload = ((web.Event _) {
    final sourceWidth = image.naturalWidth;
    final sourceHeight = image.naturalHeight;
    if (sourceWidth <= 0 || sourceHeight <= 0) {
      completer.complete(null);
      return;
    }
    final scale = math.min(1.0, _maxEdge / math.max(sourceWidth, sourceHeight));
    final width = math.max(1, (sourceWidth * scale).round());
    final height = math.max(1, (sourceHeight * scale).round());

    final canvas = web.HTMLCanvasElement()
      ..width = width
      ..height = height;
    final context = canvas.getContext('2d') as web.CanvasRenderingContext2D?;
    if (context == null) {
      completer.complete(null);
      return;
    }
    // Weißer Grund, damit durchsichtige Stellen nicht schwarz werden.
    context.fillStyle = '#ffffff'.toJS;
    context.fillRect(0, 0, width, height);
    context.drawImage(image, 0, 0, width, height);
    completer.complete(canvas.toDataURL('image/jpeg', 0.85.toJS));
  }).toJS;
  image.onerror = ((web.Event _) => completer.complete(null)).toJS;
  image.src = dataUrl;
  return completer.future;
}
