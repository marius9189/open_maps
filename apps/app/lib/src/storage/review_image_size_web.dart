import 'dart:async';
import 'dart:js_interop';
import 'dart:ui' show Size;

import 'package:web/web.dart' as web;

Future<Size?> reviewImageSize(String src) {
  final completer = Completer<Size?>();
  final image = web.HTMLImageElement();
  image.onload = ((web.Event _) {
    final width = image.naturalWidth.toDouble();
    final height = image.naturalHeight.toDouble();
    completer.complete(
      width > 0 && height > 0 ? Size(width, height) : null,
    );
  }).toJS;
  image.onerror = ((web.Event _) => completer.complete(null)).toJS;
  image.src = src;
  return completer.future;
}
