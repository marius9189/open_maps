import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

/// Eine Reihe kleiner Vorschaubilder, wie sie in den Bewertungskarten steht.
/// Tippen öffnet das Bild groß; mit [onRemove] bekommt jedes Bild einen
/// Entfernen-Knopf.
class ReviewImageStrip extends StatelessWidget {
  const ReviewImageStrip({
    super.key,
    required this.images,
    this.onRemove,
    this.size = 84,
  });

  final List<ReviewImage> images;
  final ValueChanged<ReviewImage>? onRemove;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final image in images)
          _ReviewImageThumb(
            image: image,
            size: size,
            onRemove: onRemove == null ? null : () => onRemove!(image),
          ),
      ],
    );
  }
}

class _ReviewImageThumb extends StatelessWidget {
  const _ReviewImageThumb({
    required this.image,
    required this.size,
    this.onRemove,
  });

  final ReviewImage image;
  final double size;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Material(
              color: theme.colorScheme.surfaceContainerHighest,
              child: InkWell(
                onTap: () => showReviewImageViewer(context, image),
                child: ReviewImageView(image: image, fit: BoxFit.cover),
              ),
            ),
          ),
          if (onRemove != null)
            Positioned(
              top: 2,
              right: 2,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: onRemove,
                  child: Padding(
                    padding: const EdgeInsets.all(3),
                    child: Icon(
                      Icons.close,
                      size: 14,
                      color: theme.colorScheme.onInverseSurface,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Zeigt ein Bild aus einer öffentlichen Adresse oder einem `data:`-URI.
class ReviewImageView extends StatelessWidget {
  const ReviewImageView({
    super.key,
    required this.image,
    this.fit = BoxFit.cover,
  });

  final ReviewImage image;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final bytes = _dataBytes(image.src);
    final error = Icon(
      Icons.broken_image_outlined,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    if (bytes != null) {
      return Image.memory(
        bytes,
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => error,
      );
    }
    return Image.network(
      image.src,
      fit: fit,
      // Mangroves Dateidienst schickt keine CORS-Kopfzeile. Im Browser lädt
      // CanvasKit das Bild deshalb nicht; das HTML-Element <img> umgeht die
      // Same-Origin-Regel und zeigt es trotzdem.
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
      errorBuilder: (_, _, _) => error,
    );
  }

  static Uint8List? _dataBytes(String src) {
    if (!src.startsWith('data:')) return null;
    final comma = src.indexOf(',');
    if (comma < 0) return null;
    final header = src.substring(0, comma);
    if (!header.endsWith(';base64')) return null;
    try {
      return base64.decode(src.substring(comma + 1));
    } on FormatException {
      return null;
    }
  }
}

/// Öffnet ein Bild in einem Dialog, mit Alternativtext als Beschriftung.
Future<void> showReviewImageViewer(BuildContext context, ReviewImage image) {
  return showDialog<void>(
    context: context,
    builder: (context) => Dialog(
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Flexible(
            child: InteractiveViewer(
              maxScale: 5,
              child: ReviewImageView(image: image, fit: BoxFit.contain),
            ),
          ),
          if (image.label != null && image.label!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(
                image.label!,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(MaterialLocalizations.of(context).closeButtonLabel),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
