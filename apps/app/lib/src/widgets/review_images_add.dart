import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import 'review_images.dart';

/// Der kleine Knopf mit der Kamera: eigene Bilder auswählen oder die Bilder
/// der anderen Bewertung übernehmen.
///
/// Die Auswahl erscheint im Block selbst statt in einem Dialog oder einer
/// weiteren Ebene – das Blatt liegt als eigener Overlay-Eintrag über der Karte,
/// und was darüber gelegt wird, ist nicht immer bedienbar.
class ReviewImagesAddControl extends StatefulWidget {
  const ReviewImagesAddControl({
    super.key,
    required this.images,
    required this.transferable,
    required this.onChanged,
    required this.pick,
    this.transferLabel,
    this.enabled = true,
  });

  /// Der aktuelle Stand der Bilder in diesem Block.
  final List<ReviewImage> images;

  /// Bilder der anderen Bewertung; leer blendet die Übernahme aus.
  final List<ReviewImage> transferable;

  /// Die neue Liste nach Auswahl oder Übernahme.
  final ValueChanged<List<ReviewImage>> onChanged;

  /// Öffnet den Dateidialog; `null` heißt abgebrochen.
  final Future<List<ReviewImage>?> Function() pick;

  /// Etwa „Aus privater Bewertung übernehmen (2)“.
  final String? transferLabel;

  final bool enabled;

  @override
  State<ReviewImagesAddControl> createState() => _ReviewImagesAddControlState();
}

class _ReviewImagesAddControlState extends State<ReviewImagesAddControl> {
  bool _open = false;
  bool _picking = false;

  bool get _full => widget.images.length >= ReviewImage.maxCount;

  Future<void> _pick() async {
    setState(() => _picking = true);
    try {
      final picked = await widget.pick();
      if (picked != null && picked.isNotEmpty) _add(picked);
    } finally {
      if (mounted) {
        setState(() {
          _picking = false;
          _open = false;
        });
      }
    }
  }

  void _add(Iterable<ReviewImage> extra) {
    final next = List<ReviewImage>.from(widget.images);
    for (final image in extra) {
      if (next.length >= ReviewImage.maxCount) break;
      if (next.any((current) => current.src == image.src)) continue;
      next.add(image);
    }
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final transfer = widget.transferable;
    final active = widget.enabled && !_full && !_picking;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: _full ? l10n.addImagesLimit : l10n.addImages,
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          onPressed: active ? () => setState(() => _open = !_open) : null,
          icon: _picking
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.add_photo_alternate_outlined),
        ),
        if (_open)
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 4),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton.tonalIcon(
                  onPressed: _pick,
                  icon: const Icon(Icons.photo_library_outlined, size: 18),
                  label: Text(l10n.addImagesOwn),
                ),
                if (transfer.isNotEmpty && widget.transferLabel != null)
                  OutlinedButton.icon(
                    onPressed: () {
                      _add(transfer);
                      setState(() => _open = false);
                    },
                    icon: const Icon(Icons.content_copy, size: 18),
                    label: Text(widget.transferLabel!),
                  ),
                TextButton(
                  onPressed: () => setState(() => _open = false),
                  child: Text(l10n.cancel),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Vorschaubilder plus der Knopf zum Ergänzen.
class ReviewImagesEditor extends StatelessWidget {
  const ReviewImagesEditor({
    super.key,
    required this.images,
    required this.transferable,
    required this.onChanged,
    required this.pick,
    this.transferLabel,
    this.enabled = true,
  });

  final List<ReviewImage> images;
  final List<ReviewImage> transferable;
  final ValueChanged<List<ReviewImage>> onChanged;
  final Future<List<ReviewImage>?> Function() pick;
  final String? transferLabel;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (images.isNotEmpty) ...[
          ReviewImageStrip(
            images: images,
            onRemove: enabled
                ? (image) => onChanged(
                    images.where((current) => current != image).toList(),
                  )
                : null,
          ),
          const SizedBox(height: 2),
        ],
        if (enabled)
          ReviewImagesAddControl(
            images: images,
            transferable: transferable,
            onChanged: onChanged,
            pick: pick,
            transferLabel: transferLabel,
          ),
      ],
    );
  }
}
