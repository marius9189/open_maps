import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../storage/review_image_files.dart';
import '../widgets/review_images_add.dart';
import '../widgets/stars.dart';

/// Eigene, private Bewertung eines Ortes: Sterne und Notiz, ausdrücklich
/// gespeichert. Steht als eigener Block über den Mangrove-Bewertungen und
/// wird nie mit ihnen gemischt.
class OwnReviewSection extends StatefulWidget {
  const OwnReviewSection({
    super.key,
    required this.place,
    required this.onSave,
    this.publishedImages = const [],
    this.imageFiles = const BrowserReviewImageFiles(),
  });

  final Place place;
  final Future<void> Function(Place place) onSave;

  /// Bilder der eigenen veröffentlichten Bewertung, zum Übernehmen.
  final List<ReviewImage> publishedImages;

  /// Dateiauswahl; Tests setzen eine eigene Umsetzung ein.
  final ReviewImageFiles imageFiles;

  @override
  State<OwnReviewSection> createState() => _OwnReviewSectionState();
}

class _OwnReviewSectionState extends State<OwnReviewSection> {
  late final TextEditingController _text;
  late int? _rating;
  late List<ReviewImage> _images;
  late Place _place;

  bool get _dirty =>
      _rating != _place.myRating ||
      _text.text.trim() != (_place.note ?? '') ||
      !_sameImages(_images, _place.images);

  static bool _sameImages(List<ReviewImage> a, List<ReviewImage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Place get _next => widget.place.copyWith(
        myRating: _rating,
        note: _text.text.trim().isEmpty ? null : _text.text.trim(),
        images: _images,
      );

  @override
  void initState() {
    super.initState();
    _place = widget.place;
    _rating = _place.myRating;
    _images = _place.images;
    _text = TextEditingController(text: _place.note ?? '')
      ..addListener(() => setState(() {}));
  }

  @override
  void didUpdateWidget(covariant OwnReviewSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.place.id != _place.id) {
      _place = widget.place;
      _rating = _place.myRating;
      _images = _place.images;
      _text.text = _place.note ?? '';
      return;
    }
    // Derselbe Ort, anderswo geändert (verschoben, entfernt): übernehmen,
    // solange hier nichts Ungespeichertes steht.
    if (!_dirty && widget.place.updatedAt != _place.updatedAt) {
      _place = widget.place;
      _images = _place.images;
    }
  }

  @override
  void dispose() {
    // Ungespeichertes nicht verwerfen, wenn das Sheet einfach geschlossen wird.
    // Nach dem Dispose gibt es keine Oberfläche mehr für eine Meldung; der
    // Fehler wird deshalb protokolliert statt verschluckt.
    if (_dirty) {
      unawaited(
        widget.onSave(_next).catchError((Object error) {
          debugPrint('Eigene Bewertung nicht gespeichert: $error');
        }),
      );
    }
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_dirty) return;
    final next = _next;
    setState(() => _place = next);
    await widget.onSave(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final hint = _dirty
        ? l10n.notSavedYet
        : (_place.myRating != null ||
                (_place.note != null && _place.note!.isNotEmpty))
            ? l10n.savedStatus
            : l10n.tapStarsHint;

    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  l10n.privateLabel,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            // Ohne Bewertung steht neben den Sternen nichts: fünf leere Sterne
            // sagen dasselbe, „Noch keine Sterne" war nur Wiederholung.
            Row(
              children: [
                StarsInput(
                  value: _rating,
                  onChanged: (value) => setState(() => _rating = value),
                ),
                if (_rating != null) ...[
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      l10n.ratingOfFive(_rating!),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _text,
              minLines: 2,
              maxLines: 5,
              maxLength: maxReviewTextLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.noteLabel,
                hintText: l10n.noteHintReview,
                alignLabelWithHint: true,
                border: const OutlineInputBorder(),
              ),
            ),
            ReviewImagesEditor(
              images: _images,
              transferable: widget.publishedImages,
              transferLabel: l10n.addImagesFromPublished(
                widget.publishedImages.length,
              ),
              pick: () => widget.imageFiles.pick(
                max: ReviewImage.maxCount - _images.length,
              ),
              onChanged: (next) => setState(() => _images = next),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    hint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _dirty ? _save : null,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: Text(l10n.saveReview),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
