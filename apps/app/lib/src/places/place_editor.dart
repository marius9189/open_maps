import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../categories.dart';
import '../reports/report_sheet.dart';
import '../reviews/mangrove_reviews.dart';
import '../reviews/review_events.dart';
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
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _PlaceEditor(
      state: state,
      point: point,
      existing: existing,
      initialName: initialName,
      initialCategory: initialCategory,
      initialSource: initialSource,
      initialSourceRef: initialSourceRef,
    ),
  );
}

class _PlaceEditor extends StatefulWidget {
  const _PlaceEditor({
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
  late bool _visited;
  bool _nameError = false;

  /// Stabile Kennung für das Entwurfs-Ortsblatt, bevor der Ort gespeichert ist.
  late final String _draftId;
  late final DateTime _draftCreatedAt;

  /// Sobald aus dem Editor heraus gespeichert wurde (auch beim Veröffentlichen
  /// einer Mangrove-Bewertung), arbeitet der Editor auf diesem Datensatz.
  Place? _persisted;
  bool _savedAsDuplicate = false;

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
    _visited = existing?.visited ?? false;
    _draftId = existing?.id ?? newId();
    _draftCreatedAt = existing?.createdAt ?? DateTime.now().toUtc();
  }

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
    return base.copyWith(
      name: name.isEmpty ? base.name : name,
      categoryId: _category,
      note: note.isEmpty ? null : note,
      myRating: _rating,
      visited: _visited,
      address: _text(_address),
      website: _text(_website),
      phone: _text(_phone),
      openingHours: _text(_hours),
    );
  }

  /// Speichert den aktuellen Stand, ohne den Editor zu schließen. Wird auch
  /// vom Mangrove-Block gebraucht: Erst muss der Ort existieren, dann darf
  /// seine Bewertung signiert werden.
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
    return place;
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
    navigator.pop();
    ScaffoldMessenger.of(context).showSnackBar(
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
    Navigator.of(context).pop();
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

    return Padding(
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
              l10n.privateReviewSection,
              icon: Icons.rate_review_outlined,
            ),
            StarsInput(
              value: _rating,
              onChanged: (value) => setState(() => _rating = value),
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
            if (_name.text.trim().isNotEmpty &&
                widget.state.identity != null &&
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
    );
  }
}
