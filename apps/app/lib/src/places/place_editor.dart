import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../categories.dart';
import '../reports/report_sheet.dart';
import '../reviews/mangrove_reviews.dart';
import '../reviews/review_events.dart';
import '../storage/review_image_files.dart';
import '../widgets/review_images_add.dart';
import '../widgets/section_header.dart';
import '../widgets/stars.dart';
import 'detail_sheets.dart';
import 'publish_review.dart';

Future<void> showPlaceEditor({
  required BuildContext context,
  required AppState state,
  required GeoPoint point,
  Place? existing,
  String? initialName,
  String? initialCategory,
  PlaceSource initialSource = PlaceSource.self,
  String? initialSourceRef,
}) {
  // Das Detail-Blatt schwebt über der Karte und läge sonst über dem Editor:
  // es schließt, damit der Editor frei liegt.
  closeOpenDetailPanel();
  final key = GlobalKey<_PlaceEditorState>();
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black45,
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogContext, _, __) {
      final theme = Theme.of(dialogContext);
      final height = MediaQuery.sizeOf(dialogContext).height;
      return Stack(
        children: [
          // Der dunkle Bereich fragt nach, statt den Entwurf stillschweigend
          // zu verwerfen.
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => key.currentState?.requestClose(),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 640, maxHeight: height * 0.92),
              child: Material(
                color: theme.colorScheme.surface,
                elevation: 8,
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(28)),
                clipBehavior: Clip.antiAlias,
                child: SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 36,
                        height: 4,
                        margin: const EdgeInsets.symmetric(vertical: 10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.onSurfaceVariant
                              .withValues(alpha: 0.4),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      Flexible(
                        child: _PlaceEditor(
                          key: key,
                          state: state,
                          point: point,
                          existing: existing,
                          initialName: initialName,
                          initialCategory: initialCategory,
                          initialSource: initialSource,
                          initialSourceRef: initialSourceRef,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero)
            .animate(curved),
        child: child,
      );
    },
  );
}

class _PlaceEditor extends StatefulWidget {
  const _PlaceEditor({
    super.key,
    required this.state,
    required this.point,
    this.existing,
    this.initialName,
    this.initialCategory,
    this.initialSource = PlaceSource.self,
    this.initialSourceRef,
  });

  final AppState state;
  final GeoPoint point;
  final Place? existing;
  final String? initialName;
  final String? initialCategory;
  final PlaceSource initialSource;
  final String? initialSourceRef;

  @override
  State<_PlaceEditor> createState() => _PlaceEditorState();
}

class _PlaceEditorState extends State<_PlaceEditor> {
  late final TextEditingController _name;
  late final TextEditingController _note;
  late final TextEditingController _address;
  late final TextEditingController _website;
  late final TextEditingController _phone;
  late final TextEditingController _hours;
  late String _category;
  int? _rating;
  late List<ReviewImage> _images;
  late bool _visited;
  bool _nameError = false;

  /// Stabile Kennung für das Entwurfs-Ortsblatt, bevor der Ort gespeichert ist.
  late final String _draftId;
  late final DateTime _draftCreatedAt;

  /// Sobald aus dem Editor heraus gespeichert wurde (auch beim Veröffentlichen
  /// einer Mangrove-Bewertung), arbeitet der Editor auf diesem Datensatz.
  Place? _persisted;
  bool _savedAsDuplicate = false;

  /// Vollständige OSM-Kennung, sobald der Bewertungsblock sie aufgelöst hat.
  String? _resolvedRef;

  /// Vergleichsstand für „gibt es ungespeicherte Eingaben?“. Wird nach jedem
  /// Speichern (auch aus dem Mangrove-Block) nachgezogen.
  late String _baseName;
  late String _baseNote;
  late String _baseAddress;
  late String _baseWebsite;
  late String _basePhone;
  late String _baseHours;
  late String _baseCategory;
  int? _baseRating;
  late List<ReviewImage> _baseImages;
  late bool _baseVisited;
  bool _allowPop = false;
  bool _confirmingClose = false;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _name = TextEditingController(
      text: existing?.name ?? widget.initialName ?? '',
    );
    _note = TextEditingController(text: existing?.note ?? '');
    // Dieselben Angaben wie im OSM-Vorschlag: wer sie hier einträgt, muss sie
    // dort nicht noch einmal tippen.
    _address = TextEditingController(text: existing?.address ?? '');
    _website = TextEditingController(text: existing?.website ?? '');
    _phone = TextEditingController(text: existing?.phone ?? '');
    _hours = TextEditingController(text: existing?.openingHours ?? '');
    _category =
        existing?.categoryId ?? widget.initialCategory ?? 'other';
    _rating = existing?.myRating;
    _images = existing?.images ?? const [];
    _visited = existing?.visited ?? false;
    _draftId = existing?.id ?? newId();
    _draftCreatedAt = existing?.createdAt ?? DateTime.now().toUtc();
    _resolvedRef = existing?.sourceRef ?? widget.initialSourceRef;
    _rememberBaseline();
  }

  void _rememberBaseline() {
    _baseName = _name.text.trim();
    _baseNote = _note.text.trim();
    _baseAddress = _address.text.trim();
    _baseWebsite = _website.text.trim();
    _basePhone = _phone.text.trim();
    _baseHours = _hours.text.trim();
    _baseCategory = _category;
    _baseRating = _rating;
    _baseImages = List<ReviewImage>.of(_images);
    _baseVisited = _visited;
  }

  static bool _sameImages(List<ReviewImage> a, List<ReviewImage> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool get _dirty =>
      _name.text.trim() != _baseName ||
      _note.text.trim() != _baseNote ||
      _address.text.trim() != _baseAddress ||
      _website.text.trim() != _baseWebsite ||
      _phone.text.trim() != _basePhone ||
      _hours.text.trim() != _baseHours ||
      _category != _baseCategory ||
      _rating != _baseRating ||
      !_sameImages(_images, _baseImages) ||
      _visited != _baseVisited;

  @override
  void dispose() {
    _name.dispose();
    _note.dispose();
    _address.dispose();
    _website.dispose();
    _phone.dispose();
    _hours.dispose();
    super.dispose();
  }

  /// Leere Angaben werden `null`, nicht zu leeren Zeichenketten.
  String? _text(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  /// Der Ort, wie er gerade im Formular steht – noch nicht gespeichert.
  /// Basis ist der vorhandene/gespeicherte Datensatz oder ein stabiler Entwurf.
  Place _currentPlace() {
    final name = _name.text.trim();
    final base = widget.existing ??
        _persisted ??
        Place(
          id: _draftId,
          lat: widget.point.lat,
          lon: widget.point.lon,
          name: name.isEmpty ? 'Ort' : name,
          categoryId: _category,
          source: widget.initialSource,
          sourceRef: widget.initialSourceRef,
          createdAt: _draftCreatedAt,
          updatedAt: _draftCreatedAt,
        );
    final note = _note.text.trim();
    final place = base.copyWith(
      name: name.isEmpty ? base.name : name,
      categoryId: _category,
      note: note.isEmpty ? null : note,
      myRating: _rating,
      images: _images,
      visited: _visited,
      address: _text(_address),
      website: _text(_website),
      phone: _text(_phone),
      openingHours: _text(_hours),
    );
    final ref = _resolvedRef;
    if (!isCompleteOsmRef(ref) || place.sourceRef == ref) return place;
    return place.copyWith(sourceRef: ref);
  }

  /// Speichert den aktuellen Stand, ohne den Editor zu schließen. Wird auch
  /// vom Mangrove-Block gebraucht: Erst muss der Ort existieren, dann darf
  /// seine Bewertung signiert werden.
  /// Der Mangrove-Block steht von Anfang an da; erst beim Veröffentlichen
  /// wird der Name verlangt – dann direkt mit Hinweis am Namensfeld.
  String? _validateForPublish() {
    if (_name.text.trim().isEmpty) {
      setState(() => _nameError = true);
      return AppLocalizations.of(context).nameRequired;
    }
    return null;
  }

  Future<Place> _persist() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      throw StateError('Der Ort braucht einen Namen.');
    }
    final duplicate = widget.state.duplicateOf(widget.point, name);
    final wasDuplicate = widget.existing == null &&
        _persisted == null &&
        duplicate != null;
    // Die Dublettenregel ergibt den vorhandenen Datensatz (samt OSM-Herkunft);
    // ohne sie entstünde beim Speichern ein zweiter Ort.
    if (wasDuplicate) _persisted = duplicate;
    final place = _currentPlace();
    await widget.state.save(place);
    _persisted = place;
    _savedAsDuplicate = wasDuplicate;
    _rememberBaseline();
    return place;
  }

  Future<void> _close() async {
    if (!mounted) return;
    setState(() => _allowPop = true);
    await Future<void>.delayed(Duration.zero);
    if (mounted) Navigator.of(context).pop();
  }

  /// Von außen (Tipp auf den dunklen Bereich) oder von Zurück: fragt bei
  /// ungespeicherten Eingaben nach, sonst schließen.
  Future<void> requestClose() async {
    if (_dirty) {
      await _confirmDiscard();
    } else {
      await _close();
    }
  }

  Future<void> _confirmDiscard() async {
    if (_confirmingClose) return;
    _confirmingClose = true;
    final l10n = AppLocalizations.of(context);
    final discard = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.discardDraftTitle),
        content: Text(l10n.discardDraftBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.discardDraftKeep),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.discardDraftDiscard),
          ),
        ],
      ),
    );
    _confirmingClose = false;
    if (discard == true) await _close();
  }

  Future<void> _save({bool propose = false}) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = true);
      return;
    }

    final Place place;
    try {
      place = await _persist();
    } catch (_) {
      if (!mounted) return;
      setState(() => _nameError = true);
      return;
    }
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final message = _savedAsDuplicate
        ? l10n.savedDuplicate(name)
        : l10n.savedToast;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await _close();
    messenger.showSnackBar(
      SnackBar(content: Text(message)),
    );
    if (!propose && widget.existing == null) {
      // Direkt dort weiter, wo die Mangrove-Bewertung steht: unter den
      // privaten Angaben im Ortsblatt. So braucht ein neuer Ort ohne OSM-POI
      // keinen zweiten Anlauf.
      await showPlaceDetails(
        context: navigator.context,
        state: widget.state,
        placeId: place.id,
      );
    }
    if (propose) {
      // Nur ein Ort ohne OSM-Herkunft ist ein Vorschlag. Kam der Treffer über
      // einen vorhandenen OSM-Datensatz zustande (Dublettenregel), gibt es
      // nichts anzulegen – das „gab es hier schon" steht bereits als Meldung.
      if (place.sourceRef == null) {
        // Nach dem Schließen über den Navigator-Kontext: der des Editors ist
        // mit dem Pop abgebaut.
        await showReportSheet(
          context: navigator.context,
          state: widget.state,
          title: place.name,
          point: GeoPoint(place.lat, place.lon),
          placeId: place.id,
          categoryId: place.categoryId,
          newPlace: true,
          attributes: place.osmAttributes,
        );
      }
    }
  }

  Future<void> _delete() async {
    final existing = widget.existing;
    if (existing == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        final l10n = AppLocalizations.of(context);
        return AlertDialog(
          title: Text(l10n.deletePlaceTitle),
          content: Text(l10n.deletePlaceBody(existing.name)),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.delete),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    await widget.state.delete(existing);
    if (!mounted) return;
    await _close();
  }

  /// Nach einem Schreiben aus dem Editor: dieselben Zwischenspeicher wie im
  /// Ortsblatt verwerfen.
  void _forgetCachedReviews(String subject) {
    final reviews = widget.state.reviews;
    if (reviews is ReviewCacheInvalidator) {
      (reviews as ReviewCacheInvalidator).invalidate(subject);
    }
    final summaries = widget.state.summaries;
    if (summaries is ReviewCacheInvalidator) {
      (summaries as ReviewCacheInvalidator).invalidate(subject);
    }
    reviewWritten();
  }

  /// Eine Angabe: Adresse, Website, Telefon, Öffnungszeiten.
  Widget _field(TextEditingController controller, String label) => TextField(
    controller: controller,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
      isDense: true,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final grouped = groupedCategories(l10n);

    return PopScope(
      canPop: _allowPop || !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmDiscard());
      },
      child: Padding(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
        ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.existing == null
                  ? l10n.addPlaceTitle
                  : l10n.editPlaceTitle,
              style: theme.textTheme.titleLarge,
            ),
            SectionHeader(l10n.placeSection, icon: Icons.place_outlined),
            TextField(
              controller: _name,
              autofocus: widget.existing == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.nameLabel,
                errorText: _nameError ? l10n.nameRequired : null,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() {
                if (_nameError) _nameError = false;
              }),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              isExpanded: true,
              menuMaxHeight: 480,
              decoration: InputDecoration(
                labelText: l10n.categoryLabel,
                border: const OutlineInputBorder(),
              ),
              items: [
                for (final entry in grouped) ...[
                  DropdownMenuItem<String>(
                    enabled: false,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        groupName(l10n, entry.group.id),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  for (final category in entry.categories)
                    DropdownMenuItem<String>(
                      value: category.id,
                      child: Text(categoryName(l10n, category.id)),
                    ),
                ],
              ],
              onChanged: (value) {
                if (value != null) setState(() => _category = value);
              },
            ),
            SectionHeader(
              l10n.reportNewPlaceDetails,
              icon: Icons.info_outline,
            ),
            _field(_address, l10n.reportAddressLabel),
            const SizedBox(height: 8),
            _field(_website, l10n.reportWebsiteLabel),
            const SizedBox(height: 8),
            _field(_phone, l10n.reportPhoneLabel),
            const SizedBox(height: 8),
            _field(_hours, l10n.reportHoursLabel),
            SectionHeader(
              l10n.yourReview,
              icon: Icons.rate_review_outlined,
            ),
            Card(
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
                      controller: _note,
                      minLines: 2,
                      maxLines: 5,
                      maxLength: maxReviewTextLength,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: l10n.noteLabel,
                        hintText: l10n.noteHintEditor,
                        border: const OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                    ReviewImagesEditor(
                      images: _images,
                      transferable: const [],
                      pick: () => const BrowserReviewImageFiles().pick(
                        max: ReviewImage.maxCount - _images.length,
                      ),
                      onChanged: (next) => setState(() => _images = next),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.state.identity != null &&
                widget.state.published != null) ...[
              const SizedBox(height: 8),
              PublishReviewSection(
                place: _currentPlace(),
                state: widget.state,
                identity: widget.state.identity!,
                published: widget.state.published!,
                services: widget.state.services,
                syncSource: ownReviewSourceOf(widget.state.reviews),
                locale: widget.state.locale,
                onLocaleChanged: widget.state.setLocale,
                wikiNearby: widget.state.wikiNearby,
                onWikiNearbyChanged: widget.state.setWikiNearby,
                wikiNameSearch: widget.state.wikiNameSearch,
                onWikiNameSearchChanged: widget.state.setWikiNameSearch,
                ensurePlace: _persist,
                validatePlace: _validateForPublish,
                onOsmRef: (ref) {
                  if (!mounted ||
                      !isCompleteOsmRef(ref) ||
                      ref == _resolvedRef) {
                    return;
                  }
                  setState(() => _resolvedRef = ref);
                },
                onWritten: _forgetCachedReviews,
              ),
            ],
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.visited),
              value: _visited,
              onChanged: (value) => setState(() => _visited = value),
            ),
            Text(
              l10n.coordsPrivate(
                widget.point.lat.toStringAsFixed(5),
                widget.point.lon.toStringAsFixed(5),
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                if (widget.existing != null)
                  TextButton.icon(
                    onPressed: _delete,
                    icon: const Icon(Icons.delete_outline),
                    label: Text(l10n.delete),
                  ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save_outlined, size: 18),
                  label: Text(l10n.save),
                ),
              ],
            ),
            if (widget.existing == null && widget.initialSourceRef == null) ...[
              const SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _save(propose: true),
                  icon: const Icon(Icons.flag_outlined, size: 18),
                  label: Text(l10n.editorSaveAndReport),
                ),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
      ),
    );
  }
}
