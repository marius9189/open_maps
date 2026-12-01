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

/// Öffnet ein Bild in einem Dialog. Der Rahmen folgt dem Seitenverhältnis des
/// Bildes, damit keine breiten Leerflächen entstehen; das X sitzt oben rechts
/// über dem Bild.
Future<void> showReviewImageViewer(BuildContext context, ReviewImage image) {
  return showDialog<void>(
    context: context,
    barrierColor: Colors.black87,
    builder: (_) => _ReviewImageViewerDialog(image: image),
  );
}

class _ReviewImageViewerDialog extends StatefulWidget {
  const _ReviewImageViewerDialog({required this.image});

  final ReviewImage image;

  @override
  State<_ReviewImageViewerDialog> createState() =>
      _ReviewImageViewerDialogState();
}

class _ReviewImageViewerDialogState extends State<_ReviewImageViewerDialog> {
  ImageStream? _stream;
  ImageStreamListener? _listener;
  Size? _size;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    final provider = _providerOf(widget.image);
    final stream = provider.resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) {
        if (!mounted) return;
        setState(() {
          _size = Size(
            info.image.width.toDouble(),
            info.image.height.toDouble(),
          );
        });
      },
      onError: (error, stack) {
        if (!mounted) return;
        setState(() => _failed = true);
      },
    );
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  @override
  void dispose() {
    final stream = _stream;
    final listener = _listener;
    if (stream != null && listener != null) stream.removeListener(listener);
    super.dispose();
  }

  static ImageProvider _providerOf(ReviewImage image) {
    final bytes = ReviewImageView._dataBytes(image.src);
    if (bytes != null) return MemoryImage(bytes);
    return NetworkImage(
      image.src,
      webHtmlElementStrategy: WebHtmlElementStrategy.prefer,
    );
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final maxWidth = screen.width * 0.92;
    final maxHeight = screen.height * 0.92;
    final size = _size;

    final Widget content;
    if (size != null && size.width > 0 && size.height > 0) {
      content = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: AspectRatio(
          aspectRatio: size.width / size.height,
          child: _frame(context, _ViewImageViewer(image: widget.image)),
        ),
      );
    } else {
      content = SizedBox(
        width: maxWidth.clamp(280.0, 360.0).toDouble(),
        height: 280,
        child: _frame(
          context,
          Center(
            child: _failed
                ? const Icon(Icons.broken_image_outlined, size: 36)
                : const CircularProgressIndicator(),
          ),
        ),
      );
    }

    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      clipBehavior: Clip.antiAlias,
      backgroundColor: Colors.black,
      child: content,
    );
  }

  Widget _frame(BuildContext context, Widget child) {
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (widget.image.label != null && widget.image.label!.isNotEmpty)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 56, 8),
              color: Colors.black54,
              child: Text(
                widget.image.label!,
                style: const TextStyle(color: Colors.white),
              ),
            ),
          ),
        Positioned(
          top: 8,
          right: 8,
          child: IconButton(
            tooltip: MaterialLocalizations.of(context).closeButtonLabel,
            onPressed: () => Navigator.pop(context),
            style: IconButton.styleFrom(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
            ),
            icon: const Icon(Icons.close),
          ),
        ),
      ],
    );
  }
}

/// Das Bild im Dialog, ohne eigenen Rahmen; das Seitenverhältnis kommt vom
/// Dialog selbst.
class _ViewImageViewer extends StatelessWidget {
  const _ViewImageViewer({required this.image});

  final ReviewImage image;

  @override
  Widget build(BuildContext context) {
    return InteractiveViewer(
      maxScale: 5,
      child: ReviewImageView(image: image, fit: BoxFit.contain),
    );
  }
}
