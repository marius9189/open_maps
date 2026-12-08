import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../config/services.dart';
import '../reports/report_sheet.dart';
import '../reviews/mangrove_images.dart';
import '../reviews/mangrove_publisher.dart';
import '../reviews/mangrove_reviews.dart';
import '../reviews/identity_backup.dart';
import '../reviews/passphrase_dialog.dart';
import '../reviews/published_review_store.dart';
import '../reviews/review_identity_store.dart';
import '../reviews/review_subject.dart';
import '../settings/settings_sheet.dart';
import '../storage/backup_files.dart';
import '../storage/review_image_files.dart';
import '../widgets/progress_dialog.dart';
import '../widgets/review_images.dart';
import '../widgets/review_images_add.dart';
import '../widgets/stars.dart';

/// Die eigene Bewertung bei Mangrove: veröffentlichen, ändern, löschen.
///
/// Eigene Sterne und eigener Text, getrennt von der privaten Bewertung am Ort.
/// Beim ersten Veröffentlichen sind sie mit der privaten Bewertung vorbelegt;
/// danach gehen beide Wege auseinander, ohne dass einer den anderen
/// überschreibt.
class PublishReviewSection extends StatefulWidget {
  const PublishReviewSection({
    super.key,
    required this.place,
    required this.identity,
    required this.published,
    this.state,
    this.syncSource,
    this.locale,
    this.onLocaleChanged,
    this.wikiNearby = true,
    this.onWikiNearbyChanged,
    this.wikiNameSearch = true,
    this.onWikiNameSearchChanged,
    this.askPlaceName = false,
    this.onWritten,
    this.onOsmRef,
    this.onSubjectResolved,
    this.ensurePlace,
    this.validatePlace,
    this.preventProfiling,
    this.reviewsPerIdentity,
    this.client,
    this.services,
    this.files = const BrowserBackupFiles(),
    this.imageFiles = const BrowserReviewImageFiles(),
  });

  final Place place;
  final ReviewIdentityStore identity;
  final PublishedReviewStore published;

  /// Für Dublettenprüfung und den OSM-Vorschlag nach dem Veröffentlichen.
  /// Fehlt er (Tests, eingebettete Nutzung), entfallen diese Schritte.
  final AppState? state;

  /// Für den Abgleich in den Einstellungen; fehlt sie, gibt es den Knopf dort
  /// nicht.
  final OwnReviewSource? syncSource;

  /// Sprache der Oberfläche, damit die Einstellungen sie anbieten können.
  final Locale? locale;
  final ValueChanged<Locale?>? onLocaleChanged;

  /// Wikipedia-Schalter, damit die Einstellungen ihn zeigen können.
  final bool wikiNearby;
  final ValueChanged<bool>? onWikiNearbyChanged;
  final bool wikiNameSearch;
  final ValueChanged<bool>? onWikiNameSearchChanged;

  /// Auch mit OSM-Kennung nach dem Namen fragen – eine Adresse hat ein
  /// Gebäude in OSM, aber keinen POI, an dem der Name schon hinge.
  final bool askPlaceName;

  /// Wird nach jedem Schreiben mit dem Subjekt gerufen, damit die Umgebung
  /// Zwischenspeicher verwerfen und Listen neu holen kann.
  final ValueChanged<String>? onWritten;

  /// Meldet die vollständige OSM-Kennung, sobald sie feststeht. Damit kann
  /// das Blatt den Ort verknüpfen und die OSM-Angaben zeigen.
  final ValueChanged<String?>? onOsmRef;

  /// Meldet das aufgelöste Bewertungssubjekt, damit auch die Liste der
  /// Bewertungen unter demselben Schlüssel liest.
  final ValueChanged<String>? onSubjectResolved;

  /// Speichert den Ort, bevor signiert wird – für den Editor, in dem der Ort
  /// erst durch das Veröffentlichen zum Datensatz wird.
  final Future<Place> Function()? ensurePlace;

  /// Prüft den Ortsentwurf vor dem Signieren und gibt eine Meldung zurück,
  /// wenn zum Beispiel noch der Name fehlt.
  final String? Function()? validatePlace;

  /// Für Tests und eingebettete Nutzung: übersteuert die Einstellung aus
  /// [state]. Fehlt beides, ist die Profilbildung aus.
  final bool? preventProfiling;
  final int? reviewsPerIdentity;

  /// Nur für Tests: der HTTP-Client für das Einreichen.
  final http.Client? client;

  /// Adressen der Dienste; Tests und Dev-Server können sie tauschen.
  final Services? services;

  /// Nur für Tests: der Dateidialog für die Sicherung.
  final BackupFiles files;

  /// Dateiauswahl für Bilder; Tests setzen eine eigene Umsetzung ein.
  final ReviewImageFiles imageFiles;

  @override
  State<PublishReviewSection> createState() => _PublishReviewSectionState();
}

class _PublishReviewSectionState extends State<PublishReviewSection> {
  late final TextEditingController _opinion;
  late final TextEditingController _name;
  int? _stars;
  List<ReviewImage> _images = const [];
  String? _subject;
  String _loadedPlaceSubject = '';
  PublishedReview? _record;
  bool _busy = false;
  String? _message;
  String? _error;

  /// Der aufgelöste Ort: OSM-Punkt und Kennung, sonst nur der Punkt des Ortes.
  /// Ohne ihn trägt jeder Weg sein eigenes `geo:`-Subjekt.
  ReviewSubject? _resolved;
  Future<void>? _resolveFuture;
  bool _resolving = false;
  int _resolveGeneration = 0;

  /// Ob der Name seit der Auflösung getippt wurde. Dann muss vor dem
  /// Veröffentlichen neu aufgelöst werden.
  bool _nameDirty = false;

  /// Ob das Subjekt von einem vorhandenen Eintrag übernommen wurde. Dann
  /// entfällt der Vorschlag, den Ort zusätzlich bei OSM zu melden.
  bool _adopted = false;

  /// Ob die eigene veröffentlichte Bewertung gerade bearbeitet wird. Ohne das
  /// sind Sterne und Text nur zu lesen: ändern heißt erst „Bearbeiten", dann
  /// veröffentlichen oder abbrechen.
  bool _editing = false;

  static final _licenseUrl = Uri.parse(
    'https://creativecommons.org/licenses/by-sa/4.0/',
  );

  /// Ein Client für alle Schreibwege dieses Blatts. Sonst entsteht bei jedem
  /// Veröffentlichen einer, der nie geschlossen wird.
  late final http.Client _client = widget.client ?? http.Client();
  bool get _ownsClient => widget.client == null;

  ReviewIdentityStore get _identity => widget.identity;

  @override
  void initState() {
    super.initState();
    _opinion = TextEditingController();
    _name = TextEditingController(text: widget.place.name);
    _seed(widget.place);
    _load();
    _resolveSubject();
  }

  @override
  void didUpdateWidget(covariant PublishReviewSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Anderer Ort im selben Blatt: Stände neu vorbelegen. Änderungen an der
    // privaten Bewertung überschreiben hier nichts mehr. Verglichen wird mit
    // dem geladenen Ortsnamen, nicht mit dem getippten: sonst würde jede
    // fremde Neuerstellung des Blattes die Namenseingabe zurücksetzen.
    if (widget.place.geo.build() != _loadedPlaceSubject) {
      _resolved = null;
      _resolveFuture = null;
      _nameDirty = false;
      _seed(widget.place);
      _load();
      _resolveSubject();
    }
  }

  @override
  void dispose() {
    _opinion.dispose();
    _name.dispose();
    if (_ownsClient) _client.close();
    super.dispose();
  }

  /// Orte ohne OSM-Herkunft tragen ihren Namen selbst; er ist Teil des
  /// Mangrove-Subjekts. Im Editor steht er schon im Formular – dort wäre ein
  /// zweites Feld eine zweite Wahrheit –, im Ortsblatt fehlt er sonst. Eine
  /// Adresse ([askPlaceName]) hat zwar ein OSM-Gebäude, aber keinen POI.
  ///
  /// Kennt OSM den Ort, ist der Name schon da – dann wird nichts gefragt.
  /// Solange die Auflösung läuft, bleibt das Feld weg; erst wenn sie ohne POI
  /// endet, darf der Name eingegeben werden. Sonst erschiene das Feld bei
  /// jedem POI-Tap und verschwände kurz darauf wieder.
  bool get _needsName {
    if (widget.ensurePlace != null) return false;
    if (widget.askPlaceName) return true;
    final resolved = _resolved;
    if (resolved != null) return resolved.osmRef == null;
    return widget.place.sourceRef == null && !_resolving;
  }

  String get _currentName {
    final typed = _name.text.trim();
    return typed.isEmpty ? widget.place.name : typed;
  }

  String _subjectFor(String name) {
    final resolved = _resolved;
    if (resolved != null) return resolved.withName(name);
    return GeoUri(
      lat: widget.place.lat,
      lon: widget.place.lon,
      radius: 25,
      query: name,
    ).build();
  }

  String get _placeSubject => _subject ?? _subjectFor(_currentName);

  void _onNameChanged(String value) {
    _nameDirty = true;
    final name = value.trim().isEmpty ? widget.place.name : value.trim();
    setState(() {
      _subject = _subjectFor(name);
      _record = _recordFor(_subject!, name);
      if (_record != null && !_record!.isDeleted) _subject = _record!.subject;
      _error = null;
      _message = null;
    });
  }

  /// Erst exakt nach dem Subjekt, dann nach Name und Nähe. Die zweite Suche
  /// fängt Bewertungen, die vor der gemeinsamen Auflösung einen anderen
  /// Kachel-Punkt oder eine andere Schreibweise bekommen haben.
  PublishedReview? _recordFor(String subject, String name) {
    final published = widget.published;
    return published.forSubject(subject) ??
        published.forPlace(
          _resolved?.point ?? GeoPoint(widget.place.lat, widget.place.lon),
          name,
        );
  }

  void _seed(Place place) {
    _loadedPlaceSubject = place.geo.build();
    if (_name.text != place.name) _name.text = place.name;
    _subject = place.geo.build();
    final record = _recordFor(_subject!, place.name);
    _record = record;
    if (record != null && !record.isDeleted) _subject = record.subject;
    _applyRecord(record, place);
  }

  /// Aus der Ablage holen; sie kann seit dem Bau des Blattes geschrieben worden
  /// sein.
  void _load() {
    final record = _record ?? _recordFor(_subject!, _currentName);
    if (record == _record) return;
    setState(() {
      _record = record;
      if (record != null && !record.isDeleted) _subject = record.subject;
      _applyRecord(record, widget.place);
    });
  }

  /// Die Felder aus dem Bestand füllen. Eine **gelöschte** Bewertung füllt
  /// nichts: sie ist weg, und eine neue beginnt leer.
  void _applyRecord(PublishedReview? record, Place place) {
    final active = (record == null || record.isDeleted) ? null : record;
    _stars = active?.rating ?? (record == null ? place.myRating : null);
    final text = active?.opinion ?? (record == null ? place.note : null);
    _opinion.text = text ?? '';
    // Bilder werden nicht vorbelegt: die privaten Fotos gehen erst auf
    // ausdrücklichen Wunsch mit („Aus privater Bewertung übernehmen“).
    _images = active?.images ?? const [];
  }

  /// Ob die Felder von dem abweichen, was bei Mangrove steht.
  bool get _changed {
    final active = _active;
    return active == null
        ? false
        : active.differsFrom(
            rating: _stars ?? 0,
            opinion: _opinion.text.trim(),
            images: _images,
          );
  }

  /// Was bei Mangrove steht und noch lebt. Eine gelöschte Bewertung zählt
  /// nicht: sie lässt sich nicht mehr ändern, und eine neue ist ein neuer
  /// Eintrag mit eigener Kennung.
  PublishedReview? get _active {
    final record = _record;
    return (record == null || record.isDeleted) ? null : record;
  }

  /// Ob Sterne und Text gerade zu ändern sind: ohne veröffentlichte Bewertung
  /// (dann entsteht eine neue) oder im Bearbeiten-Modus.
  bool get _editable => _active == null || _editing;

  /// „Bearbeiten": die Felder werden änderbar, sie tragen schon den
  /// veröffentlichten Stand.
  void _startEdit() => setState(() {
        _editing = true;
        _error = null;
        _message = null;
      });

  /// „Abbrechen": zurück auf den veröffentlichten Stand, Felder wieder zu.
  void _cancelEdit() => setState(() {
        _editing = false;
        _error = null;
        _message = null;
        _applyRecord(_record, widget.place);
      });

  /// Führt einen Schreibweg aus. [action] gibt eine Warnung zurück, wenn der
  /// Server geschrieben hat, die App es aber nicht merken konnte.
  Future<void> _run(Future<String?> Function() action, String success) async {
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final warning = await action();
      // Die Umgebung räumt auf: Zwischenspeicher verwerfen, Listen neu holen.
      // Auch wenn das Blatt inzwischen zu ist – sonst steht minutenlang die
      // alte Fassung in den Listen.
      widget.onWritten?.call(_active?.subject ?? _placeSubject);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _editing = false;
        _message = warning ?? success;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = AppLocalizations.of(context).publishFailed('$error');
      });
    }
  }

  /// Entsperren, wenn nötig. Gibt `false` zurück, wenn der Nutzer abbricht.
  ///
  /// **Ein Ort für alle Wege** (veröffentlichen, ändern, löschen): vorher fehlte
  /// das Entsperren beim Löschen ganz, und der Zugriff auf den gesperrten
  /// Schlüssel flog außerhalb des `try` – das Blatt tat dann stumm gar nichts.
  ///
  /// [fingerprint] ist die ID, die schreiben soll. Ohne Angabe ist es die
  /// Haupt-ID. Eine alte Bewertung gehört ihrer signierenden ID, nicht der
  /// aktuellen.
  Future<bool> _ensureUnlocked([String? fingerprint]) async {
    final target = fingerprint ?? _identity.activeFingerprint;
    if (target == null) return false;
    if (_identity.isUnlockedFor(target)) return true;
    final l10n = AppLocalizations.of(context);
    try {
      await _identity.ensureUnlocked(target);
      return true;
    } on PassphraseRequired catch (required) {
      final own = required.passphrase == IdentityPassphrase.own;
      final passphrase = await askPassphrase(
        context,
        title: l10n.publishKeyTitleUnlock,
        body: own ? l10n.passphraseOwnBody : l10n.keyBodyUnlock,
        create: false,
        label: own ? l10n.passphraseOwn : l10n.passphraseMangrove,
      );
      if (passphrase == null) return false;
      try {
        await runWithProgress(
          context,
          message: l10n.progressUnlocking,
          action: () => _identity.unlockOne(required.fingerprint, passphrase),
        );
        return true;
      } on VaultException catch (error) {
        if (mounted) {
          setState(() {
            _error = error.wrongPassphrase
                ? (own ? l10n.passphraseWrongOwn : l10n.passphraseWrongMangrove)
                : error.message;
          });
        }
        return false;
      } catch (error) {
        // Alles andere darf nicht stumm im Knopf verschwinden.
        if (mounted) setState(() => _error = l10n.publishFailed('$error'));
        return false;
      }
    } on VaultException catch (error) {
      if (mounted) setState(() => _error = error.message);
      return false;
    } catch (error) {
      if (mounted) setState(() => _error = l10n.publishFailed('$error'));
      return false;
    }
  }

  /// Löst Punkt und Kennung des Ortes auf. Einen fertigen Stand gibt es
  /// höchstens einmal; bis dahin bleibt das Subjekt beim übergebenen Ort.
  Future<void> _resolveSubject() {
    final pending = _resolveFuture;
    if (pending != null) return pending;
    final future = _doResolve();
    _resolveFuture = future;
    return future;
  }

  Future<void> _doResolve() async {
    final state = widget.state;
    if (state == null) return;
    final generation = ++_resolveGeneration;
    if (mounted) setState(() => _resolving = true);
    final dirty = _nameDirty;
    final resolved = await resolveReviewSubject(
      details: state.details,
      point: GeoPoint(widget.place.lat, widget.place.lon),
      name: _currentName,
      sourceRef: _resolved?.osmRef ?? widget.place.sourceRef,
    );
    if (!mounted || generation != _resolveGeneration) return;
    setState(() {
      _resolving = false;
      _resolved = resolved;
    });
    widget.onOsmRef?.call(resolved.osmRef);
    widget.onSubjectResolved?.call(_placeSubject);
    // Wer währenddessen getippt hat, behält seinen Namen; aufgelöst wird dann
    // beim Veröffentlichen neu.
    if (dirty || _active != null) return;
    // Ohne getippten Namen gilt der Name, den OSM liefert; sonst der des
    // Ortes. Genau so wird der POI ohne Nachfrage übernommen.
    final subject = resolved.uri;
    setState(() {
      _subject = subject;
      final record = _recordFor(subject, resolved.name);
      _record = record;
      if (record != null && !record.isDeleted) _subject = record.subject;
      _applyRecord(record, widget.place);
    });
    _nameDirty = false;
    widget.onSubjectResolved?.call(_placeSubject);
  }

  Future<void> _ensureResolved({bool force = false}) async {
    if (force) {
      _resolveFuture = null;
      _resolved = null;
    }
    await _resolveSubject();
  }

  /// Vor dem Signieren das Ziel bestimmen: OSM-POI, vorhandene Bewertung oder
  /// ein neuer Punkt. Gibt `false` zurück, wenn der Nutzer abbricht.
  Future<bool> _preparePublishTarget() async {
    final state = widget.state;
    if (state == null) return true;
    final l10n = AppLocalizations.of(context);

    final edited = _nameDirty;
    await _ensureResolved(force: edited);
    if (!mounted) return true;
    _nameDirty = false;
    if (_active == null) {
      final subject = edited
          ? _subjectFor(_currentName)
          : (_resolved?.uri ?? _subjectFor(_currentName));
      if (subject != _subject) setState(() => _subject = subject);
      widget.onSubjectResolved?.call(_placeSubject);
    }

    final point =
        _resolved?.point ?? GeoPoint(widget.place.lat, widget.place.lon);
    final resolvedName = _resolved?.name.trim();
    final name = edited || resolvedName == null || resolvedName.isEmpty
        ? _currentName
        : resolvedName;

    // Eigene Bewertung an derselben Stelle, nur anders geschrieben: die wird
    // bearbeitet, statt daneben einen zweiten Punkt anzulegen.
    if (_active == null) {
      final own = widget.published.forPlace(point, name);
      if (own != null) {
        _adopt(ReviewSubject.fromUri(own.subject), record: own);
        return true;
      }
    } else {
      // Bearbeiten bleibt beim vorhandenen Subjekt; es gibt nichts zu suchen.
      return true;
    }

    // Eine andere Bewertung am selben Ort, unter einem anderen Subjekt: dort
    // veröffentlichen, damit die Sammlung nicht auseinanderläuft.
    final other = await _reviewSubjectNear(state, point, name);
    if (!mounted) return false;
    if (other != null) {
      final choice = await _askPlaceChoice(
        title: l10n.publishDuplicateReviewTitle,
        body: l10n.publishDuplicateReviewBody(other.name),
        adoptLabel: l10n.publishAdoptReview,
      );
      if (choice == _PlaceChoice.cancel) return false;
      if (choice == _PlaceChoice.adopt) {
        _adopt(other);
        return true;
      }
    }

    // Ohne aufgelösten POI noch einmal über die Suche prüfen. Das ist die
    // Hilfe, wenn Nominatim nichts geliefert hat.
    if (_resolved?.osmRef == null &&
        !isCompleteOsmRef(widget.place.sourceRef)) {
      try {
        final outcome = await state.search.search(name, near: point, limit: 5);
        if (!mounted) return false;
        SearchResult? match;
        for (final result in outcome.results) {
          if (result.sourceRef != null &&
              namesLikelySamePlace(result.label, name) &&
              distanceMeters(point, result.point) < 50) {
            match = result;
            break;
          }
        }
        if (match != null) {
          final choice = await _askPlaceChoice(
            title: l10n.publishDuplicateOsmTitle,
            body: l10n.publishDuplicateOsmBody(match.label),
            adoptLabel: l10n.publishAdoptOsm,
          );
          if (choice == _PlaceChoice.cancel) return false;
          if (choice == _PlaceChoice.adopt) {
            _adopt(
              ReviewSubject(
                uri: GeoUri(
                  lat: match.point.lat,
                  lon: match.point.lon,
                  radius: 25,
                  query: match.label,
                ).build(),
                name: match.label,
                point: match.point,
                osmRef: match.sourceRef,
              ),
            );
            return true;
          }
        }
      } catch (_) {
        // Ohne Netz keine Dublettenprüfung; das Veröffentlichen bleibt möglich.
      }
    }
    return true;
  }

  /// Übernimmt ein vorhandenes Subjekt samt eigener Bewertung, falls es eine
  /// gibt. Die eingegebenen Sterne und der Text bleiben stehen: sie gehören
  /// dem Nutzer, nicht dem übernommenen Eintrag.
  void _adopt(ReviewSubject subject, {PublishedReview? record}) {
    final own = record ??
        widget.published.forSubject(subject.uri) ??
        widget.published.forPlace(subject.point, subject.name);
    final previous = _resolved;
    final ref = subject.osmRef ??
        (previous != null &&
                previous.osmRef != null &&
                distanceMeters(previous.point, subject.point) < 50
            ? previous.osmRef
            : null);
    final adopted = ReviewSubject(
      uri: subject.uri,
      name: subject.name,
      point: subject.point,
      radius: subject.radius,
      osmRef: ref,
    );
    setState(() {
      _adopted = true;
      _resolved = adopted;
      _subject = adopted.uri;
      _record = own;
      if (own != null && !own.isDeleted) _applyRecord(own, widget.place);
    });
    widget.onOsmRef?.call(adopted.osmRef);
    widget.onSubjectResolved?.call(adopted.uri);
  }

  /// Die nächste vorhandene Bewertung am selben Ort unter einem anderen
  /// Subjekt – egal von wem. Sie bestimmt, wohin die neue gehört.
  Future<ReviewSubject?> _reviewSubjectNear(
    AppState state,
    GeoPoint point,
    String name,
  ) async {
    try {
      final reviews = await state.reviews.inBounds(boundsAround(point, 60));
      Review? best;
      var bestDistance = double.infinity;
      for (final review in reviews) {
        if (review.subject == _placeSubject) continue;
        final geo = GeoUri.tryParse(review.subject);
        final reviewName = geo?.query?.trim();
        if (geo == null || reviewName == null || reviewName.isEmpty) continue;
        if (!namesLikelySamePlace(reviewName, name)) continue;
        final distance = distanceMeters(point, GeoPoint(geo.lat, geo.lon));
        if (distance >= 50) continue;
        if (distance < bestDistance) {
          best = review;
          bestDistance = distance;
        }
      }
      return best == null ? null : ReviewSubject.fromUri(best.subject);
    } catch (_) {
      // Wie oben: die Prüfung ist eine Hilfe, keine Sperre.
      return null;
    }
  }

  Future<_PlaceChoice> _askPlaceChoice({
    required String title,
    required String body,
    required String adoptLabel,
  }) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<_PlaceChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _PlaceChoice.cancel),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _PlaceChoice.newPoint),
            child: Text(l10n.publishNewPoint),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, _PlaceChoice.adopt),
            child: Text(adoptLabel),
          ),
        ],
      ),
    );
    return choice ?? _PlaceChoice.cancel;
  }

  /// Nach der ersten Veröffentlichung eines Ortes ohne OSM-Herkunft fragen,
  /// ob der Ort zusätzlich als OSM-Notiz vorgeschlagen werden soll.
  Future<void> _maybeSuggestOsm(Place place) async {
    final state = widget.state;
    if (state == null) return;
    if (place.sourceRef != null ||
        _adopted ||
        _resolved?.osmRef != null ||
        isCompleteOsmRef(place.sourceRef)) {
      return;
    }
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.publishSuggestOsmTitle),
        content: Text(l10n.publishSuggestOsmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.publishSuggestOsmLater),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.publishSuggestOsmAction),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await showReportSheet(
      context: context,
      state: state,
      title: place.name,
      point: GeoPoint(place.lat, place.lon),
      placeId: place.id,
      categoryId: place.categoryId,
      newPlace: true,
      attributes: place.osmAttributes,
    );
  }

  /// Fragt vor einer neuen Bewertung, ob eine neue ID angelegt werden soll.
  /// Gibt `false` zurück, wenn abgebrochen werden soll; ein „weiter mit
  /// dieser ID" ist `true`.
  Future<bool> _profilingGate() async {
    final enabled = widget.preventProfiling ??
        widget.state?.preventProfiling ??
        false;
    if (!enabled) return true;
    final fingerprint = _identity.activeFingerprint;
    if (fingerprint == null) return true;
    final limit = widget.reviewsPerIdentity ??
        widget.state?.reviewsPerIdentity ??
        7;
    final count = widget.published.countFor(fingerprint);
    if (count < limit) return true;

    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<_ProfilingChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.profilingPromptTitle),
        content: Text(l10n.profilingPromptBody(count, limit)),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(context, _ProfilingChoice.keep),
            child: Text(l10n.profilingKeep),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, _ProfilingChoice.newIdentity),
            child: Text(l10n.profilingNewIdentity),
          ),
        ],
      ),
    );
    if (choice != _ProfilingChoice.newIdentity || !mounted) return true;

    try {
      await runWithProgress(
        context,
        message: l10n.progressCreatingKey,
        action: () => _identity.createAdditional(),
      );
      return true;
    } on VaultException {
      // Die Master-Passphrase ist in dieser Sitzung nicht bekannt (etwa weil
      // die Haupt-ID eine eigene Passphrase hat). Dann bekommt die neue ID
      // eine eigene.
      if (!mounted) return false;
      final passphrase = await askPassphrase(
        context,
        title: l10n.profilingNewIdentity,
        body: l10n.identityNewPassphraseBody(IdentityVault.minPassphraseLength),
        create: true,
      );
      if (passphrase == null) return true;
      try {
        await runWithProgress(
          context,
          message: l10n.progressCreatingKey,
          action: () => _identity.createAdditional(
            ownPassphrase: true,
            passphrase: passphrase,
          ),
        );
        return true;
      } on VaultException catch (error) {
        if (mounted) setState(() => _error = error.message);
        return false;
      } catch (error) {
        if (mounted) {
          setState(
            () => _error = AppLocalizations.of(context).publishFailed('$error'),
          );
        }
        return false;
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = AppLocalizations.of(context).publishFailed('$error'),
        );
      }
      return false;
    }
  }

  /// Veröffentlichen (erster Eintrag) oder ändern (bestehender).
  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context);
    final placeProblem = widget.validatePlace?.call();
    if (placeProblem != null) {
      setState(() => _error = placeProblem);
      return;
    }
    if (_needsName && _name.text.trim().isEmpty) {
      setState(() => _error = l10n.nameRequired);
      return;
    }
    final stars = _stars;
    if (stars == null) {
      setState(() => _error = l10n.publishNeedStars);
      return;
    }
    final text = _opinion.text.trim();
    if (text.length > maxReviewTextLength) {
      setState(() => _error = l10n.publishOpinionTooLong);
      return;
    }

    if (!_identity.hasIdentity) {
      await _noKeyNotice();
      return;
    }

    if (!await _preparePublishTarget()) return;
    if (!mounted) return;

    Place place = widget.place;
    final ensurePlace = widget.ensurePlace;
    if (ensurePlace != null) {
      try {
        place = await ensurePlace();
      } catch (error) {
        if (mounted) {
          setState(
            () => _error = AppLocalizations.of(context).publishFailed('$error'),
          );
        }
        return;
      }
      if (!mounted) return;
    } else if (_needsName && _currentName != place.name) {
      // Der Name ist Teil des Subjekts: erst den Ort umbenennen, dann
      // signieren. Sonst hinge die Bewertung an einem Namen, den der Ort
      // nicht trägt, und wäre später nicht mehr auffindbar.
      final renamed = place.copyWith(name: _currentName);
      final state = widget.state;
      if (state != null) {
        try {
          await state.save(renamed);
        } catch (error) {
          if (mounted) {
            setState(
              () =>
                  _error = AppLocalizations.of(context).publishFailed('$error'),
            );
          }
          return;
        }
        if (!mounted) return;
      }
      place = renamed;
      _loadedPlaceSubject = renamed.geo.build();
    }

    final record = _active;
    if (!await _ensureUnlocked(record?.identity)) return;
    if (!mounted) return;

    // Neue Bewertung: erst die Anti-Profil-Prüfung. Sie kann eine neue ID
    // anlegen; die wird sofort entsperrt und signiert dann.
    if (record == null) {
      if (!await _profilingGate()) return;
      if (!mounted) return;
      if (!await _ensureUnlocked()) return;
      if (!mounted) return;
    }

    // Der Inhalt geht öffentlich: erst zustimmen, dann sichern und signieren.
    if (!await _consent(record?.identity)) return;
    if (!mounted) return;

    final signer = record?.identity ?? _identity.activeFingerprint;
    if (_identity.needsBackupFor(signer)) {
      final weiter = widget.files.supported
          ? await _requireBackup(signer)
          : await _warnNoBackup();
      if (!weiter || !mounted) return;
    }

    await _run(() async {
      // Lokale Bilder zuerst zu Mangrove; was schon dort liegt, bleibt.
      // Der Upload läuft im selben Versuch wie das Signieren, damit ein
      // Fehler als Meldung ankommt und keine halbe Bewertung rausgeht.
      final images = await MangroveImageUploader(
        client: _client,
        services: widget.services,
      ).uploadAll(_images);
      final draft = ReviewDraft(
        subject: _placeSubject,
        rating: stars,
        opinion: text.isEmpty ? null : text,
        createdAt: DateTime.now().toUtc(),
        images: images,
      );
      // Der Zugriff auf den Schlüssel gehört **in** den Versuch: was hier
      // schiefgeht, muss als Meldung ankommen und nicht stumm bleiben.
      final publisher = MangrovePublisher(
        identity: _identity.identityFor(record?.identity),
        nickname: _identity.nicknameFor(record?.identity),
        clientId: MangrovePublisher.originClientId(),
        client: _client,
        services: widget.services,
      );
      if (record == null) {
        final signature = await publisher.submit(draft);
        return _rememberOrWarn(
          l10n,
          () => _remember(
            signature,
            stars,
            text,
            images: images,
            firstTime: true,
          ),
        );
      }
      await publisher.edit(signature: record.signature, draft: draft);
      return _rememberOrWarn(
        l10n,
        () => _remember(
          record.signature,
          stars,
          text,
          images: images,
          firstTime: false,
        ),
      );
    }, record == null ? l10n.publishDone : l10n.publishEdited);
    if (record == null && _error == null && _record != null && mounted) {
      await _maybeSuggestOsm(place);
    }
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final record = _record;
    if (record == null) return;

    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.publishDeleteTitle),
        content: Text(l10n.publishDeleteBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.publishDeleteConfirm),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;

    // Auch das Löschen ist ein Schreiben mit dem Schlüssel: ohne Entsperren
    // ginge es gar nicht los (und tat es vorher stumm auch nicht).
    if (!await _ensureUnlocked(record.identity)) return;
    if (!mounted) return;

    await _run(() async {
      final publisher = MangrovePublisher(
        identity: _identity.identityFor(record.identity),
        nickname: _identity.nicknameFor(record.identity),
        clientId: MangrovePublisher.originClientId(),
        client: _client,
        services: widget.services,
      );
      await publisher.delete(record.signature);
      final gone = record.copyWith(deletedAt: DateTime.now().toUtc());
      String? warning;
      try {
        await widget.published.save(gone);
      } catch (error) {
        warning = l10n.publishDeleteNotRemembered('$error');
      }
      if (mounted) {
        setState(() {
          _record = gone;
          // Sterne und Text leeren: die Bewertung ist weg, und eine neue
          // beginnt bei null.
          _applyRecord(gone, widget.place);
        });
      }
      return warning;
    }, l10n.publishDeleteDone);
  }

  Future<void> _remember(
    String signature,
    int stars,
    String text, {
    required List<ReviewImage> images,
    required bool firstTime,
  }) async {
    final now = DateTime.now().toUtc();
    final record = firstTime
        ? PublishedReview(
            subject: _placeSubject,
            signature: signature,
            rating: stars,
            opinion: text.isEmpty ? null : text,
            images: images,
            publishedAt: now,
            identity: _identity.activeFingerprint,
          )
        : _record!.copyWith(
            rating: stars,
            opinion: text.isEmpty ? null : text,
            images: images,
            editedAt: now,
          );
    await widget.published.save(record);
    if (mounted) {
      setState(() {
        _record = record;
        _images = record.images;
      });
    }
  }

  /// Der Server hat geschrieben. Scheitert das lokale Merken, ist die Bewertung
  /// trotzdem draußen – das muss dastehen, sonst sendet der Nutzer sie ein
  /// zweites Mal und sie steht doppelt bei Mangrove.
  Future<String?> _rememberOrWarn(
    AppLocalizations l10n,
    Future<void> Function() write,
  ) async {
    try {
      await write();
      return null;
    } catch (error) {
      return l10n.publishNotRemembered('$error');
    }
  }

  /// Kein Schlüssel da: erklären, den Weg in die Einstellungen anbieten und an
  /// das private Speichern erinnern.
  Future<void> _noKeyNotice() async {
    final l10n = AppLocalizations.of(context);
    final toSettings = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.publishNoKeyTitle),
        content: Text(l10n.publishNoKeyBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.publishNoKeySettings),
          ),
        ],
      ),
    );
    if (toSettings != true || !mounted) return;
    await showSettings(
      context: context,
      identity: _identity,
      published: widget.published,
      source: widget.syncSource,
      locale: widget.locale,
      onLocaleChanged: widget.onLocaleChanged,
      wikiNearby: widget.wikiNearby,
      onWikiNearbyChanged: widget.onWikiNearbyChanged,
      wikiNameSearch: widget.wikiNameSearch,
      onWikiNameSearchChanged: widget.onWikiNameSearchChanged,
      files: widget.files,
      start: SettingsStart.mangroveKey,
    );
    if (mounted) setState(_load);
  }

  Future<bool> _consent([String? fingerprint]) async {
    final l10n = AppLocalizations.of(context);
    final nickname = _identity.nicknameFor(fingerprint);
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.publishConsentTitle),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.publishConsentBody),
              const SizedBox(height: 12),
              Text(
                nickname == null
                    ? l10n.publishConsentUnnamed
                    : l10n.publishConsentNamed(nickname),
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              if (_resolved?.osmRef == null &&
                  widget.place.sourceRef == null) ...[
                const SizedBox(height: 12),
                Text(
                  l10n.publishNotOsmHint,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          TextButton(
            onPressed: () =>
                launchUrl(_licenseUrl, mode: LaunchMode.externalApplication),
            child: Text(l10n.publishLicense),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.publishConsentAccept),
          ),
        ],
      ),
    );
    return agreed ?? false;
  }

  /// Ohne Dateidialoge lässt sich die Sicherung nicht erzwingen. Dann wird
  /// wenigstens gesagt, wie wichtig sie ist und wo sie möglich ist.
  Future<bool> _warnNoBackup() async {
    final l10n = AppLocalizations.of(context);
    final weiter = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupImpossibleTitle),
        content: Text(l10n.backupImpossibleBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.continueLabel),
          ),
        ],
      ),
    );
    return weiter ?? false;
  }

  /// Die Sicherung erzwingen. Der Dialog lässt sich nicht wegtippen und nicht
  /// mit Zurück schließen; weiter geht es erst nach dem Herunterladen. Ein
  /// „Abbrechen" bricht die ganze Veröffentlichung ab – es überspringt die
  /// Sicherung nicht, und beim nächsten Versuch wird sie wieder verlangt.
  Future<bool> _requireBackup([String? fingerprint]) async {
    final l10n = AppLocalizations.of(context);
    var saved = false;
    String? problem;

    final agreed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => PopScope(
        canPop: false,
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: Text(l10n.backupRequiredTitle),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.backupRequiredBody),
                if (problem != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    problem!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ],
                if (saved) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.backupRequiredDone,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(l10n.cancel),
              ),
              if (saved)
                FilledButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: Text(l10n.continueLabel),
                )
              else ...[
                OutlinedButton(
                  onPressed: () async {
                    try {
                      final ok = await writeIdentitiesBackup(
                        context,
                        identity: _identity,
                        files: widget.files,
                        title: l10n.identitiesBackupTitle,
                        body: l10n.identitiesBackupBody(
                          IdentityVault.minPassphraseLength,
                        ),
                        confirmLabel: l10n.identitiesBackupAll,
                        progressMessage: l10n.progressEncryptingExport,
                        rejectedMessage: l10n.dataExportRejected,
                      );
                      if (ok) {
                        setDialogState(() {
                          problem = null;
                          saved = true;
                        });
                      }
                    } on UserDataException catch (error) {
                      setDialogState(
                        () => problem = l10n.backupFailed(error.message),
                      );
                    } catch (error) {
                      setDialogState(
                        () => problem = l10n.backupFailed('$error'),
                      );
                    }
                  },
                  child: Text(l10n.identitiesBackupAll),
                ),
                FilledButton(
                  onPressed: () async {
                    try {
                      await _identity.writeBackupFor(fingerprint, widget.files);
                      setDialogState(() {
                        problem = null;
                        saved = true;
                      });
                    } on VaultException catch (error) {
                      setDialogState(
                        () => problem = l10n.backupFailed(error.message),
                      );
                    } catch (error) {
                      setDialogState(
                        () => problem = l10n.backupFailed('$error'),
                      );
                    }
                  },
                  child: Text(l10n.backupRequiredDownload),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    return agreed ?? false;
  }

  String _status(AppLocalizations l10n) {
    if (_busy) return l10n.publishWorking;
    if (_error != null) return _error!;
    if (_message != null) return _message!;
    final record = _record;
    if (record == null) {
      return _identity.hasIdentity
          ? l10n.publishSeparate
          : l10n.publishNoKeyShort;
    }
    if (record.isDeleted) {
      return l10n.publishDeletedAt(_date(record.deletedAt!));
    }
    final at = _date(record.publishedAt);
    if (_changed) return l10n.publishChanged(at);
    final edited = record.editedAt;
    return edited == null
        ? l10n.publishPublishedAt(at)
        : l10n.publishEditedAt(_date(edited));
  }

  String _date(DateTime value) =>
      DateFormat.yMd(Localizations.localeOf(context).toString())
          .format(value.toLocal());

  /// Die veröffentlichte Fassung als Nur-Lese-Vorschau.
  ///
  /// Bewusst kein Eingabefeld: grauer Grund, Schloss und die Überschrift
  /// „Vorschau" machen sichtbar, dass hier nichts zu ändern ist — der Weg
  /// führt über „Bearbeiten".
  Widget _preview(AppLocalizations l10n) {
    final theme = Theme.of(context);
    final text = _opinion.text.trim();
    final muted = theme.colorScheme.onSurfaceVariant;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lock_outline, size: 14, color: muted),
              const SizedBox(width: 4),
              Text(
                l10n.publishPreview,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: muted,
                  letterSpacing: 0.5,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            text.isEmpty ? l10n.publishNoText : text,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: text.isEmpty ? muted : theme.colorScheme.onSurface,
              fontStyle: text.isEmpty ? FontStyle.italic : null,
            ),
          ),
        ],
      ),
    );
  }

  /// Die Knöpfe unter den Feldern.
  ///
  /// Ohne veröffentlichte Bewertung entsteht hier eine neue: Felder offen, ein
  /// Knopf „Bei Mangrove veröffentlichen". Steht schon eine, sind Sterne und
  /// Text nur zu lesen, bis „Bearbeiten" gedrückt wird — dann erscheinen
  /// „Änderungen veröffentlichen" und „Abbrechen".
  List<Widget> _buttons(AppLocalizations l10n, PublishedReview? active) {
    if (_busy) {
      return [
        FilledButton.icon(
          onPressed: null,
          icon: const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
          label: Text(
            active == null ? l10n.publishReviewAction : l10n.publishChanges,
          ),
        ),
      ];
    }

    // Bestehende Bewertung, noch nicht im Bearbeiten-Modus: nur zusehen.
    if (active != null && !_editing) {
      return [
        OutlinedButton.icon(
          onPressed: _delete,
          icon: const Icon(Icons.delete_outline, size: 18),
          label: Text(l10n.publishDelete),
        ),
        FilledButton.icon(
          onPressed: _startEdit,
          icon: const Icon(Icons.edit_outlined, size: 18),
          label: Text(l10n.edit),
        ),
      ];
    }

    return [
      if (active != null)
        TextButton(onPressed: _cancelEdit, child: Text(l10n.cancel)),
      FilledButton.icon(
        onPressed: _editing && !_changed ? null : _submit,
        icon: const Icon(Icons.cloud_upload_outlined, size: 18),
        label: Text(
          active == null ? l10n.publishReviewAction : l10n.publishChanges,
        ),
      ),
    ];
  }

  Future<void> _openSettings() async {
    await showSettings(
      context: context,
      identity: _identity,
      published: widget.published,
      source: widget.syncSource,
      locale: widget.locale,
      onLocaleChanged: widget.onLocaleChanged,
      wikiNearby: widget.wikiNearby,
      onWikiNearbyChanged: widget.onWikiNearbyChanged,
      wikiNameSearch: widget.wikiNameSearch,
      onWikiNameSearchChanged: widget.onWikiNameSearchChanged,
      files: widget.files,
      start: SettingsStart.mangroveKey,
    );
    if (mounted) setState(_load);
  }

  /// Was unter dem Zustand über den Ort steht. Drei Stände, damit die App
  /// nicht „nicht in OpenStreetMap" behauptet, solange sie noch nachsieht.
  String? _osmHint(AppLocalizations l10n) {
    final resolved = _resolved;
    if (resolved != null && resolved.osmRef != null) {
      return l10n.publishOsmLinked(resolved.name);
    }
    if (widget.place.sourceRef != null) return null;
    return _resolving ? l10n.publishOsmChecking : l10n.publishNotOsmHint;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final active = _active;

    // Ohne Schlüssel gibt es nichts auszufüllen: Sterne und Text wären nur
    // eine Vorschau auf etwas, das nicht rausgehen kann.
    if (!_identity.hasIdentity) {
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
                    Icons.cloud_upload_outlined,
                    size: 16,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      l10n.mangroveSection,
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                l10n.publishNoKeyShort,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _openSettings,
                icon: const Icon(Icons.key_outlined, size: 18),
                label: Text(l10n.publishNoKeySettings),
              ),
            ],
          ),
        ),
      );
    }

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
                  Icons.cloud_upload_outlined,
                  size: 16,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    l10n.mangroveSection,
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
            Text(
              _status(l10n),
              style: theme.textTheme.bodySmall?.copyWith(
                color: _error != null
                    ? theme.colorScheme.error
                    : _message != null || _record != null
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (_osmHint(l10n) != null) ...[
              const SizedBox(height: 4),
              Text(
                _osmHint(l10n)!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            // Ohne POI hängt die Bewertung an Name und Koordinaten. Solange
            // nichts veröffentlicht ist, lässt sich der Name hier festlegen;
            // danach wäre eine Änderung ein anderes Subjekt.
            if (_needsName && active == null) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                onChanged: _onNameChanged,
                decoration: InputDecoration(
                  labelText: l10n.publishPlaceNameLabel,
                  helperText: l10n.publishPlaceNameHelp,
                  helperMaxLines: 2,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                StarsInput(
                  value: _stars,
                  enabled: _editable,
                  onChanged: (value) => setState(() {
                    _stars = value;
                    _message = null;
                  }),
                ),
                const SizedBox(width: 8),
                if (_editable)
                  Text(
                    l10n.noteLabel,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (_editable)
              TextField(
                controller: _opinion,
                minLines: 2,
                maxLines: 5,
                maxLength: maxReviewTextLength,
                textCapitalization: TextCapitalization.sentences,
                onChanged: (_) => setState(() => _message = null),
                decoration: InputDecoration(
                  hintText: l10n.publishOpinionHint,
                  border: const OutlineInputBorder(),
                ),
              )
            else
              _preview(l10n),
            const SizedBox(height: 8),
            if (_editable)
              ReviewImagesEditor(
                images: _images,
                transferable: widget.place.images,
                transferLabel: l10n.addImagesFromPrivate(
                  widget.place.images.length,
                ),
                pick: () => widget.imageFiles.pick(
                  max: ReviewImage.maxCount - _images.length,
                ),
                onChanged: (next) => setState(() {
                  _images = next;
                  _message = null;
                }),
              )
            else if (_images.isNotEmpty)
              ReviewImageStrip(images: _images),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: _buttons(l10n, active),
            ),
          ],
        ),
      ),
    );
  }
}

/// Was der Nutzer im Dubletten-Dialog gewählt hat.
enum _PlaceChoice { cancel, newPoint, adopt }

/// Was der Nutzer im Anti-Profil-Dialog gewählt hat.
enum _ProfilingChoice { keep, newIdentity }
