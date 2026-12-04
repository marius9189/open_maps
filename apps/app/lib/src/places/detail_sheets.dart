import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../categories.dart';
import '../widgets/attribution.dart';
import '../widgets/copy_menu.dart';
import '../widgets/panel_action.dart';
import '../widgets/reviews_section.dart';
import '../widgets/section_header.dart';
import 'own_review.dart';
import 'publish_review.dart';
import '../reviews/mangrove_reviews.dart';
import '../reviews/review_events.dart';
import 'place_editor.dart';
import 'poi_info.dart';
import '../reports/report_section.dart';
import 'wiki_section.dart';

/// Schließt das gerade offene Detail-Blatt, falls es eines gibt.
VoidCallback? _closeOpenPanel;

/// Klappt das gerade offene Detail-Blatt auf seine Kopfzeile zusammen,
/// falls es eines gibt.
VoidCallback? _collapseOpenPanel;

/// Schließt das offene Detail-Blatt. Der darüber eingeblendete Editor liegt
/// sonst hinter dem Blatt und ist nicht bedienbar.
void closeOpenDetailPanel() => _closeOpenPanel?.call();

/// Minimiert das offene Detail-Blatt auf seine Kopfzeile. Name und Adresse
/// bleiben sichtbar, ohne die halbe Karte zu verdecken.
void collapseOpenDetailPanel() => _collapseOpenPanel?.call();

/// Punkt des gerade geöffneten Ortes/POI; `null`, solange kein Blatt offen
/// ist. Die Karte markiert ihn, damit sichtbar bleibt, wozu das Blatt gehört.
final openDetailPoint = ValueNotifier<GeoPoint?>(null);

/// Zeiger liegt über einem Detail-Blatt. Dann gehört das Mausrad dem Scrollen
/// im Blatt, nicht dem Kartenzoom.
final detailPanelHovered = ValueNotifier<bool>(false);

/// Höhe des offenen Detail-Blatts (nur der Kasten, ohne den Abstand nach
/// unten). `null`, solange keines offen ist. Die Kartenknöpfe rechts unten
/// richten sich danach aus.
final detailPanelHeight = ValueNotifier<double?>(null);

/// Ab hier liegt das Blatt über der Knopfleiste rechts unten: Blatt und
/// Knopfleiste zusammen brauchen mehr Platz, als die Anzeige breit ist.
const _buttonsOverlapWidth = 588.0;

/// Abstand der Kartenknöpfe vom unteren Rand. Auf schmalen Anzeigen würde das
/// offene Detail-Blatt darüber liegen; dann rücken sie über das Blatt statt
/// dahinter zu verschwinden.
double mapButtonsBottomInset({
  required double width,
  required double safeBottom,
  double? detailHeight,
}) {
  if (detailHeight == null || width >= _buttonsOverlapWidth) return 24;
  return safeBottom + detailHeight + 26;
}

/// Bilder der eigenen Bewertung bei Mangrove, solange sie noch dort steht.
/// Eine gelöschte Bewertung bietet nichts zum Übernehmen an.
List<ReviewImage> _publishedImagesOf(AppState state, String subject) {
  final record = state.published?.forSubject(subject);
  return record == null || record.isDeleted ? const [] : record.images;
}

/// Ob das Entfernen nachfragen muss: nur bei einem **eigenen** Ort.
///
/// Nur er verschwindet damit wirklich von der Karte; ein POI aus OpenStreetMap
/// kommt aus der Basemap und bleibt dort stehen – wer ihn wieder merken will,
/// tippt das Lesezeichen erneut. Eine private Bewertung oder Notiz geht beim
/// Entfernen trotzdem mit, sie hängt an diesem Datensatz (die veröffentlichte
/// Bewertung bei Mangrove rührt das nicht an).
bool _removalNeedsConfirm(Place place) => place.source == PlaceSource.self;

/// Nach einem eigenen Schreiben: die Zwischenspeicher der Quellen verwerfen
/// und die sichtbaren Listen neu holen lassen. Sonst zeigt die App minutenlang
/// die Fassung von vorher.
void _forgetCachedReviews(AppState state, String subject) {
  _invalidate(state.reviews, subject);
  _invalidate(state.summaries, subject);
  reviewWritten();
}

/// `Object`, damit die Prüfung den Typ verengt – Quellen ohne Zwischenspeicher
/// kennen die Methode nicht.
void _invalidate(Object source, String subject) {
  if (source is ReviewCacheInvalidator) source.invalidate(subject);
}

/// Rahmen des offenen Blattes, um zu erkennen, ob ein Rechtsklick oder ein
/// langer Fingerdruck auf dem Blatt liegt. Die Karten-Ereignisse hängen am
/// Dokument und bekämen den Klick sonst auch.
final _panelKey = GlobalKey();

/// Liegt der Viewport-Punkt über dem offenen Detail-Blatt?
bool isPointOverDetailPanel(double x, double y) {
  final box = _panelKey.currentContext?.findRenderObject();
  if (box is! RenderBox || !box.attached) return false;
  return (box.localToGlobal(Offset.zero) & box.size).contains(Offset(x, y));
}

/// Ein gemerkter Ort: private Angaben plus öffentliche Bewertungen, klar
/// getrennt.
Future<void> showPlaceDetails({
  required BuildContext context,
  required AppState state,
  required String placeId,
  ValueListenable<bool>? cameraMoving,
  OverlayState? overlay,
}) {
  final place = state.byId(placeId);
  final point = place == null ? null : GeoPoint(place.lat, place.lon);
  final l10n = AppLocalizations.of(context);
  return _showDetailPanel(
    context: context,
    overlay: overlay,
    cameraMoving: cameraMoving,
    point: point,
    address: place == null || place.sourceRef == null || point == null
        ? null
        : () => _addressOf(state, point, place.name, place.sourceRef),
    title: () => state.byId(placeId)?.name ?? l10n.placeFallback,
    refresh: state,
    builder: (_) => _PlaceDetails(state: state, placeId: placeId),
  );
}

/// Adresse aus derselben Quelle wie der Info-Block im Blatt.
Future<String?> _addressOf(
  AppState state,
  GeoPoint point,
  String? name,
  String? sourceRef,
) async {
  try {
    final details = await state.details.forPoi(
      point: point,
      name: name,
      sourceRef: sourceRef,
    );
    return details?.addressLine;
  } catch (_) {
    return null;
  }
}

/// Was gerade im Blatt steht.
///
/// Es gibt **einen** Eintrag für alle Detail-Blätter: beim Wechsel auf einen
/// anderen Ort wird er neu gebaut, nicht ersetzt. Zwei Einträge im selben Frame
/// brachten Flutters Ebenen durcheinander, und dabei wanderte der Zustand des
/// vorigen Ortes ins neue Blatt. Ein frischer Schlüssel je Blatt sorgt
/// trotzdem dafür, dass jeder Ort seinen eigenen Teilbaum bekommt.
class _PanelRequest {
  const _PanelRequest({
    required this.title,
    required this.builder,
    required this.point,
    required this.hostKey,
    required this.completer,
    this.address,
    this.refresh,
    this.cameraMoving,
  });

  final String Function() title;
  final WidgetBuilder builder;
  final GeoPoint? point;
  final GlobalKey<_DetailPanelHostState> hostKey;
  final Completer<void> completer;
  final Future<String?> Function()? address;
  final Listenable? refresh;
  final ValueListenable<bool>? cameraMoving;
}

_PanelRequest? _panel;
OverlayEntry? _panelEntry;
OverlayState? _panelOverlay;

/// Den Eintrag wirklich entfernen. Nur hier verschwindet ein Blatt.
void _closePanel() {
  final entry = _panelEntry;
  _panelEntry = null;
  _panelOverlay = null;
  _panel = null;
  _closeOpenPanel = null;
  _collapseOpenPanel = null;
  openDetailPoint.value = null;
  detailPanelHovered.value = false;
  detailPanelHeight.value = null;
  if (entry != null) {
    entry.remove();
    entry.dispose();
  }
}

/// Ein Detail-Blatt schwebt über der Karte, ohne sie abzudunkeln oder zu
/// sperren: Karte und Blatt bleiben parallel bedienbar. Bewegt sich die
/// Karte, klappt das Blatt auf seine Kopfzeile zusammen; das X schließt es.
Future<void> _showDetailPanel({
  required BuildContext context,
  required String Function() title,
  required WidgetBuilder builder,
  required GeoPoint? point,
  Future<String?> Function()? address,
  Listenable? refresh,
  ValueListenable<bool>? cameraMoving,
  OverlayState? overlay,
}) {
  final target = overlay ?? Overlay.of(context, rootOverlay: true);

  // Das vorige Blatt ist abgelöst; wer darauf wartet, soll weiterlaufen. Vor
  // dem Schließen lesen: `_closePanel` setzt `_panel` auf null.
  final previous = _panel;

  // Ein Blatt in einem anderen Overlay wäre ein zweites Blatt.
  if (_panelEntry != null && _panelOverlay != target) _closePanel();

  if (previous != null && !previous.completer.isCompleted) {
    previous.completer.complete();
  }

  final completer = Completer<void>();
  final hostKey = GlobalKey<_DetailPanelHostState>();

  void close() {
    if (completer.isCompleted) return;
    completer.complete();
    if (identical(_panel?.hostKey, hostKey)) _closePanel();
  }

  _panel = _PanelRequest(
    title: title,
    builder: builder,
    point: point,
    hostKey: hostKey,
    completer: completer,
    address: address,
    refresh: refresh,
    cameraMoving: cameraMoving,
  );
  _closeOpenPanel = close;
  _collapseOpenPanel = () => hostKey.currentState?.collapse();
  openDetailPoint.value = point;

  // Einen Frame später sichtbar zu werden ist ein spürbarer Umweg: derselbe
  // Eintrag wird nur neu gebaut, damit das Blatt sofort steht.
  final entry = _panelEntry;
  if (entry == null) {
    _panelEntry = OverlayEntry(builder: (_) => _buildPanel());
    _panelOverlay = target;
    target.insert(_panelEntry!);
  } else {
    entry.markNeedsBuild();
  }
  return completer.future;
}

Widget _buildPanel() {
  final panel = _panel;
  if (panel == null) return const SizedBox.shrink();
  return _DetailPanelHost(
    key: panel.hostKey,
    title: panel.title,
    address: panel.address,
    refresh: panel.refresh,
    cameraMoving: panel.cameraMoving,
    onClose: () => _closeOpenPanel?.call(),
    builder: panel.builder,
  );
}

class _DetailPanelHost extends StatefulWidget {
  const _DetailPanelHost({
    super.key,
    required this.title,
    required this.builder,
    required this.onClose,
    this.address,
    this.refresh,
    this.cameraMoving,
  });

  final String Function() title;
  final WidgetBuilder builder;
  final VoidCallback onClose;
  final Future<String?> Function()? address;
  final Listenable? refresh;
  final ValueListenable<bool>? cameraMoving;

  @override
  State<_DetailPanelHost> createState() => _DetailPanelHostState();
}

class _DetailPanelHostState extends State<_DetailPanelHost> {
  late bool _collapsed;
  String? _address;

  @override
  void initState() {
    super.initState();
    // Ein neu geöffnetes Blatt ist immer groß, auch wenn die Karte gerade
    // fährt oder ein vorheriges Blatt minimiert war. Erst eine Geste des
    // Nutzers klappt es zu.
    _collapsed = false;
    widget.cameraMoving?.addListener(_onCameraMoving);
    widget.refresh?.addListener(_onRefresh);
    _loadAddress();
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportHeight());
  }

  /// Die Kartenknöpfe rechts unten brauchen die Höhe des Blattes, um ihm
  /// auszuweichen. Gemessen wird der Kasten selbst, nicht der Abstand darum.
  void _reportHeight() {
    if (!mounted) return;
    final box = _panelKey.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.attached) return;
    final height = box.size.height;
    if (detailPanelHeight.value != height) detailPanelHeight.value = height;
  }

  bool _onSizeChanged(SizeChangedLayoutNotification notification) {
    // Erst nach dem Frame melden: Ein neuer Wert während des Layouts würde den
    // Kartenaufbau mitten in derselben Messung anstoßen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _reportHeight());
    return true;
  }

  Future<void> _loadAddress() async {
    final load = widget.address;
    if (load == null) return;
    final address = await load();
    if (!mounted || address == null || address.trim().isEmpty) return;
    setState(() => _address = address);
  }

  @override
  void dispose() {
    widget.refresh?.removeListener(_onRefresh);
    widget.cameraMoving?.removeListener(_onCameraMoving);
    detailPanelHovered.value = false;
    super.dispose();
  }

  void _onRefresh() {
    if (mounted) setState(() {});
  }

  void _onCameraMoving() {
    // Nur zusammenklappen. Aufgeklappt wird wieder allein durch Tippen auf
    // das minimierte Blatt, nicht durch das Ende der Kartenbewegung.
    final moving = widget.cameraMoving?.value ?? false;
    if (!moving || _collapsed) return;
    setState(() => _collapsed = true);
  }

  void _toggle() => setState(() => _collapsed = !_collapsed);

  /// Minimieren von außen, etwa wenn eine neue Suche startet. Nicht bei einer
  /// bereits minimierten Kopfzeile, die soll ihren Adresstext behalten.
  void collapse() {
    if (!mounted || _collapsed) return;
    setState(() => _collapsed = true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final header = _PanelHeader(
      title: widget.title(),
      subtitle: _collapsed ? _address : null,
      icon: _collapsed ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
      tooltip: _collapsed ? l10n.expandDetails : l10n.collapseDetails,
      onIcon: _toggle,
      onClose: widget.onClose,
    );
    // Jeder Ort bekommt seinen eigenen Teilbaum. Ohne diesen Schlüssel behielte
    // `ListView` seine Kinder: die Abschnitte eines anderen Ortes würden im
    // neuen Blatt weiterleben (Sterne und Notiz des vorigen POI).
    final bodyKey = ObjectKey(widget.title());
    return Align(
      alignment: Alignment.bottomCenter,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 460,
              maxHeight: MediaQuery.sizeOf(context).height * 0.62,
            ),
            child: MouseRegion(
              onEnter: (_) => detailPanelHovered.value = true,
              onExit: (_) => detailPanelHovered.value = false,
              // Die Karte ist ein HTML-Element (Platform View) unter der
              // Flutter-Ebene: Ohne diesen Riegel erreichen Wisch- und
              // Mausrad-Gesten des Blattes auch die Karte, und sie bewegt
              // sich beim Scrollen der Informationen mit.
              child: PointerInterceptor(
                child: NotificationListener<SizeChangedLayoutNotification>(
                  onNotification: _onSizeChanged,
                  child: SizeChangedLayoutNotifier(
                    child: Material(
                      key: _panelKey,
                      elevation: 6,
                      borderRadius: BorderRadius.circular(18),
                      clipBehavior: Clip.antiAlias,
                      color: theme.colorScheme.surfaceContainerHigh,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_collapsed)
                            InkWell(onTap: _toggle, child: header)
                          else
                            header,
                          Flexible(
                            child: TweenAnimationBuilder<double>(
                              tween: Tween<double>(end: _collapsed ? 0 : 1),
                              duration: const Duration(milliseconds: 280),
                              curve: Curves.easeInOutCubic,
                              builder: (context, factor, child) => ClipRect(
                                child: Align(
                                  alignment: Alignment.topCenter,
                                  heightFactor: factor,
                                  child: Opacity(opacity: factor, child: child),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Divider(height: 1),
                                  Flexible(
                                    child: ListView(
                                      key: bodyKey,
                                      shrinkWrap: true,
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        12,
                                        16,
                                        16,
                                      ),
                                      children: [widget.builder(context)],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({
    required this.title,
    required this.icon,
    required this.tooltip,
    required this.onIcon,
    required this.onClose,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final IconData icon;
  final String tooltip;
  final VoidCallback onIcon;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 6, 4, 6),
      child: Row(
        children: [
          // Pin statt Lupe: das Blatt ist kein Suchfeld.
          Icon(Icons.place, size: 22, color: theme.colorScheme.primary),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                CopyMenu(
                  value: title,
                  label: AppLocalizations.of(context).nameLabel,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: tooltip,
            visualDensity: VisualDensity.compact,
            icon: Icon(icon, size: 20),
            onPressed: onIcon,
          ),
          IconButton(
            tooltip: AppLocalizations.of(context).close,
            visualDensity: VisualDensity.compact,
            icon: const Icon(Icons.close, size: 20),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}

class _PlaceDetails extends StatelessWidget {
  const _PlaceDetails({required this.state, required this.placeId});

  final AppState state;
  final String placeId;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: state,
      builder: (context, _) {
        final place = state.byId(placeId);
        if (place == null || place.isDeleted) {
          return Padding(
            padding: const EdgeInsets.all(24),
            child: Text(AppLocalizations.of(context).placeGone),
          );
        }
        return _PlaceDetailsBody(state: state, place: place);
      },
    );
  }
}

class _PlaceDetailsBody extends StatefulWidget {
  const _PlaceDetailsBody({required this.state, required this.place});

  final AppState state;
  final Place place;

  @override
  State<_PlaceDetailsBody> createState() => _PlaceDetailsBodyState();
}

class _PlaceDetailsBodyState extends State<_PlaceDetailsBody> {
  String? _countryCode;

  /// Erst die Details aus Nominatim wissen, ob es ein Node oder Way ist; der
  /// gemerkte Ort trägt oft nur die Zahl aus der Kachel.
  String? _resolvedRef;

  /// Das aufgelöste Bewertungssubjekt. Dieselbe Geo-URI liest und schreibt der
  /// Mangrove-Block; sonst zeigt die Liste unter dem POI nichts.
  String? _reviewSubject;

  void _setCountryCode(String? code) {
    if (!mounted || code == null || code == _countryCode) return;
    setState(() => _countryCode = code);
  }

  void _setOsmRef(String? ref) {
    if (!mounted || !isCompleteOsmRef(ref) || ref == _resolvedRef) return;
    setState(() => _resolvedRef = ref);
  }

  void _setReviewSubject(String subject) {
    if (!mounted || subject == _reviewSubject) return;
    setState(() => _reviewSubject = subject);
  }

  /// Nach dem ersten Schreiben die vollständige OSM-Kennung am Ort nachziehen.
  /// Sie ist nur Herkunft; der Ort behält Name und Punkt.
  Future<void> _linkOsmRef() async {
    final ref = _resolvedRef;
    if (ref == null || widget.place.sourceRef == ref) return;
    try {
      await widget.state.save(widget.place.copyWith(sourceRef: ref));
    } catch (_) {
      // Der Ort bleibt gespeichert; die Kennung ist eine Verbesserung.
    }
  }

  /// Löschen fragt im Blatt selbst nach: ein Dialog läge hinter dem
  /// Overlay-Eintrag des Blattes und wäre nicht bedienbar.
  bool _confirmingDelete = false;

  Future<void> _delete() async {
    await widget.state.delete(widget.place);
    if (mounted) closeOpenDetailPanel();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final place = widget.place;
    final state = widget.state;
    final point = GeoPoint(place.lat, place.lon);
    final subject = _reviewSubject ?? place.geo.build();

    if (_confirmingDelete) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.deletePlaceTitle, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(l10n.deletePlaceBody(place.name)),
          const SizedBox(height: 12),
          Row(
            children: [
              TextButton(
                onPressed: () => setState(() => _confirmingDelete = false),
                child: Text(l10n.cancel),
              ),
              const Spacer(),
              FilledButton(onPressed: _delete, child: Text(l10n.delete)),
            ],
          ),
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Wie im POI-Blatt: die Etiketten links, die Aktionen rechts. Ausblenden
        // und Entfernen standen als eigene Knöpfe in der Reihe und liegen jetzt
        // im Menü; sichtbar bleibt nur das Bearbeiten.
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    // Kategorie und Besuch sind Etiketten. Zum Antippen ist
                    // hier nichts: Aktionen stehen rechts daneben.
                    Chip(
                      label: Text(categoryName(l10n, place.categoryId)),
                      visualDensity: VisualDensity.compact,
                    ),
                    if (place.visited)
                      Chip(
                        label: Text(l10n.visited),
                        visualDensity: VisualDensity.compact,
                      ),
                  ],
                ),
              ),
            ),
            PanelActionButton(
              tooltip: l10n.edit,
              icon: Icons.edit_outlined,
              onPressed: () => showPlaceEditor(
                context: context,
                state: state,
                point: point,
                existing: place,
              ),
            ),
            PoiOsmMenu(
              state: state,
              title: place.name,
              point: point,
              osmRef: _resolvedRef ?? place.sourceRef,
              placeId: place.id,
              categoryId: place.categoryId,
              newPlace: place.sourceRef == null,
              entries: [
                MenuItemButton(
                  onPressed: () =>
                      state.setHiddenOnMap(place, !place.hiddenOnMap),
                  child: Text(
                    place.hiddenOnMap
                        ? l10n.placeShowOnMap
                        : l10n.placeHideOnMap,
                  ),
                ),
                MenuItemButton(
                  onPressed: () {
                    if (_removalNeedsConfirm(place)) {
                      setState(() => _confirmingDelete = true);
                    } else {
                      _delete();
                    }
                  },
                  child: Text(l10n.delete),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        // Die Koordinaten sind eine Angabe, kein Knopf: sie stehen links unter
        // der Kategorie.
        Text(
          '${place.lat.toStringAsFixed(5)}, ${place.lon.toStringAsFixed(5)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (place.sourceRef != null || _resolvedRef != null)
          PoiInfoSection(
            source: state.details,
            point: point,
            name: place.name,
            sourceRef: _resolvedRef ?? place.sourceRef,
            onCountryCode: _setCountryCode,
            onOsmRef: _setOsmRef,
          ),
        PoiReportSection(
          state: state,
          osmRef: _resolvedRef ?? place.sourceRef,
          placeId: place.id,
        ),
        if (state.wikiNearby)
          WikiSection(
            source: state.wiki,
            point: point,
            name: place.name,
            nameSearch: state.wikiNameSearch,
            countryCode: _countryCode,
          ),
        SectionHeader(l10n.yourReview, icon: Icons.rate_review_outlined),
        OwnReviewSection(
          place: place,
          onSave: state.save,
          publishedImages: _publishedImagesOf(state, subject),
        ),
        if (state.identity != null && state.published != null) ...[
          const SizedBox(height: 8),
          PublishReviewSection(
            place: place,
            state: state,
            identity: state.identity!,
            published: state.published!,
            services: state.services,
            syncSource: ownReviewSourceOf(state.reviews),
            locale: state.locale,
            onLocaleChanged: state.setLocale,
            wikiNearby: state.wikiNearby,
            onWikiNearbyChanged: state.setWikiNearby,
            wikiNameSearch: state.wikiNameSearch,
            onWikiNameSearchChanged: state.setWikiNameSearch,
            onOsmRef: _setOsmRef,
            onSubjectResolved: _setReviewSubject,
            onWritten: (subject) {
              _forgetCachedReviews(state, subject);
              _linkOsmRef();
            },
          ),
        ],
        const SizedBox(height: 12),
        SectionHeader(l10n.reviewsOthers, icon: Icons.star_outline),
        ReviewsSection(subject: subject, source: state.reviews),
        SourcesSection([
          _sourceLine(l10n, place),
          if (place.sourceRef != null || _resolvedRef != null)
            l10n.osmContributors,
          if (state.wikiNearby) l10n.wikiAttribution,
          l10n.mangroveSource,
          l10n.reviewsLicense,
        ]),
      ],
    );
  }
}

String _sourceLine(AppLocalizations l10n, Place place) {
  final ref = place.sourceRef;
  final suffix = ref != null ? ' ($ref)' : '';
  return switch (place.source) {
    PlaceSource.osm => '${l10n.sourceOsm}$suffix · ODbL',
    PlaceSource.photon => '${l10n.sourcePhoton}$suffix',
    PlaceSource.import => l10n.sourceImport,
    PlaceSource.self => l10n.sourceSelf,
  };
}

/// Ein POI aus der Basemap: ansehen, Bewertungen lesen, merken.
Future<void> showPoiDetails({
  required BuildContext context,
  required AppState state,
  required GeoPoint point,
  required String name,
  required String categoryId,
  String? sourceRef,
  bool isAddress = false,
  String? addressLine,
  ValueListenable<bool>? cameraMoving,
  OverlayState? overlay,
}) {
  Future<String?>? resolved;
  Future<String?> address() => resolved ??= addressLine != null
      ? Future.value(addressLine)
      : _addressOf(state, point, name, sourceRef);
  return _showDetailPanel(
    context: context,
    overlay: overlay,
    cameraMoving: cameraMoving,
    point: point,
    address: address,
    title: () => name,
    builder: (_) => _PoiDetails(
      state: state,
      point: point,
      name: name,
      categoryId: categoryId,
      sourceRef: sourceRef,
      isAddress: isAddress,
      address: address,
    ),
  );
}

class _PoiDetails extends StatefulWidget {
  const _PoiDetails({
    required this.state,
    required this.point,
    required this.name,
    required this.categoryId,
    this.sourceRef,
    this.isAddress = false,
    this.address,
  });

  final AppState state;
  final GeoPoint point;
  final String name;
  final String categoryId;
  final String? sourceRef;

  /// Ein Adresstreffer, kein POI: dann darf das Blatt einen neuen OSM-Eintrag
  /// im Haus vorschlagen.
  final bool isAddress;

  /// Die aufgelöste Adresse („Am Marstall 19, 30159 Hannover"), dieselbe, die
  /// die Kopfzeile zeigt. Sie füllt im Vorschlag das Adressfeld vor.
  final Future<String?> Function()? address;

  @override
  State<_PoiDetails> createState() => _PoiDetailsState();
}

class _PoiDetailsState extends State<_PoiDetails> {
  late final Place _draft = Place.create(
    lat: widget.point.lat,
    lon: widget.point.lon,
    name: widget.name,
    categoryId: widget.categoryId,
    source: PlaceSource.osm,
    sourceRef: widget.sourceRef,
  );

  @override
  void initState() {
    super.initState();
    _findExisting();
  }

  /// Sobald eine eigene Bewertung abgegeben wurde, ist der POI ein Ort.
  Place? _ownPlace;
  bool _ownSaved = false;

  /// Zählt „Ort entfernt": der Bewertungsblock bekommt damit einen neuen
  /// Schlüssel und startet leer, statt die Sterne des gelöschten Ortes zu
  /// behalten (er hängt sonst an derselben Kennung wie der Entwurf).
  int _reviewGeneration = 0;

  /// Rückfrage im Blatt, siehe [_remove].
  bool _confirmingForget = false;

  /// Der gespeicherte Ort zu diesem POI, sofern es einen gibt. Über
  /// `sourceRef`, sonst über die Duplikatregel (25 m, gleicher Name).
  Place? _existing;
  bool _looking = true;
  String? _countryCode;
  String? _resolvedRef;

  /// Das aufgelöste Bewertungssubjekt für den Mangrove-Block und die Liste
  /// der fremden Bewertungen.
  String? _reviewSubject;

  void _setOsmRef(String? ref) {
    if (!mounted || !isCompleteOsmRef(ref) || ref == _resolvedRef) return;
    setState(() => _resolvedRef = ref);
    if (_existing != null) return;
    for (final place in widget.state.active) {
      if (place.sourceRef != ref) continue;
      setState(() => _existing = place);
      break;
    }
  }

  void _setReviewSubject(String subject) {
    if (!mounted || subject == _reviewSubject) return;
    setState(() => _reviewSubject = subject);
  }

  /// Zieht die vollständige OSM-Kennung an den Ort, bevor er gespeichert wird.
  Place _withOsmRef(Place place) {
    final ref = _resolvedRef;
    if (!isCompleteOsmRef(ref) || place.sourceRef == ref) return place;
    return place.copyWith(sourceRef: ref);
  }

  /// Nach einem Schreiben die Kennung auch am gespeicherten Ort nachziehen.
  Future<void> _linkExisting() async {
    final ref = _resolvedRef;
    final existing = _existing;
    if (!isCompleteOsmRef(ref) ||
        existing == null ||
        existing.sourceRef == ref) {
      return;
    }
    final linked = existing.copyWith(sourceRef: ref);
    try {
      await widget.state.save(linked);
      if (!mounted) return;
      setState(() {
        _existing = linked;
        if (_ownPlace?.id == linked.id) _ownPlace = linked;
      });
    } catch (_) {
      // Die Kennung ist eine Verbesserung, kein Grund den Ort zu verlieren.
    }
  }

  Future<void> _findExisting() async {
    final state = widget.state;
    Place? found;
    final ref = widget.sourceRef;
    if (ref != null) {
      for (final place in state.active) {
        if (place.sourceRef == ref) {
          found = place;
          break;
        }
      }
    }
    found ??= state.duplicateOf(widget.point, widget.name);
    if (!mounted) return;
    setState(() {
      _existing = found;
      _looking = false;
    });
  }

  void _setCountryCode(String? code) {
    if (!mounted || code == null || code == _countryCode) return;
    setState(() => _countryCode = code);
  }

  /// „Merken": speichert den POI. Danach bleibt das Blatt stehen und der Knopf
  /// wird zum Entfernen.
  Future<void> _remember() async {
    final l10n = AppLocalizations.of(context);
    final place = _withOsmRef(_ownPlace ?? _draft);
    await widget.state.save(place);
    if (!mounted) return;
    setState(() => _existing = place);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(l10n.savedNamed(widget.name))));
  }

  /// „Entfernen" fragt im Blatt selbst nach: ein Dialog läge hinter dem
  /// Overlay-Eintrag des Blattes und wäre nicht bedienbar.
  Future<void> _remove() async {
    final existing = _existing;
    if (existing == null) return;

    // Mit dem Ort geht auch die private Bewertung, sie hängt an diesem
    // Datensatz. Die Bewertung bei Mangrove bleibt, sie lebt beim Server.
    await widget.state.delete(existing);
    if (!mounted) return;
    setState(() {
      _existing = null;
      _ownPlace = null;
      _ownSaved = false;
      _reviewGeneration++;
      _confirmingForget = false;
    });
  }

  Future<void> _saveOwnReview(Place place) async {
    final first = !_ownSaved;
    final linked = _withOsmRef(place);
    _ownSaved = true;
    _ownPlace = linked;
    await widget.state.save(linked);
    if (mounted) setState(() => _existing = linked);
    if (first && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).savedReviewPrivate),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final geo = GeoUri(
      lat: widget.point.lat,
      lon: widget.point.lon,
      query: widget.name,
    );
    final subject = _reviewSubject ?? geo.build();

    // „Merken" bzw. „Ort entfernen" steht rechts neben der Kategorie: dort ist
    // es ohne Scrollen zu sehen. Ein Lesezeichen ohne Beschriftung, wie die
    // übrigen Aktionen; der Kurzhinweis nennt das Wort. Gemerkt ist es innen
    // ausgefüllt, ungemerkt nur umrandet.
    final existing = _existing;
    final saveButton = PanelActionButton(
      tooltip: existing == null ? l10n.remember : l10n.removePlace,
      icon: existing == null
          ? Icons.bookmark_add_outlined
          : Icons.bookmark_remove,
      onPressed: _looking
          ? null
          : (existing == null
              ? _remember
              : () {
                  if (_removalNeedsConfirm(existing)) {
                    setState(() => _confirmingForget = true);
                  } else {
                    _remove();
                  }
                }),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_confirmingForget && existing != null)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.deletePlaceTitle, style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                Text(
                  l10n.deletePlaceBody(existing.name),
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    TextButton(
                      onPressed: () =>
                          setState(() => _confirmingForget = false),
                      child: Text(l10n.cancel),
                    ),
                    const Spacer(),
                    FilledButton(onPressed: _remove, child: Text(l10n.delete)),
                  ],
                ),
              ],
            ),
          )
        else
          Row(
            children: [
              // Die Kategorie ist die einzige bewegliche Zelle: sie bleibt
              // links, die Knöpfe stehen rechts bündig am Rand. Mit zwei
              // biegsamen Zellen (`Flexible` und `Spacer`) blieb der Rest des
              // Platzes rechts liegen, und die Knöpfe standen nicht am Rand.
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Chip(
                    label: Text(
                      categoryName(l10n, widget.categoryId),
                      overflow: TextOverflow.ellipsis,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                ),
              ),
              saveButton,
              PoiOsmMenu(
                state: widget.state,
                title: widget.name,
                point: widget.point,
                osmRef: _resolvedRef ?? widget.sourceRef,
                placeId: _existing?.id,
                categoryId: widget.categoryId,
                suggestNewPlace: widget.isAddress,
                address: widget.address,
              ),
            ],
          ),
        const SizedBox(height: 8),
        PoiInfoSection(
          source: widget.state.details,
          point: widget.point,
          name: widget.name,
          sourceRef: widget.sourceRef,
          onCountryCode: _setCountryCode,
          onOsmRef: _setOsmRef,
        ),
        PoiReportSection(
          state: widget.state,
          osmRef: _resolvedRef ?? widget.sourceRef,
          placeId: _existing?.id,
        ),
        if (widget.state.wikiNearby)
          WikiSection(
            source: widget.state.wiki,
            point: widget.point,
            name: widget.name,
            nameSearch: widget.state.wikiNameSearch,
            countryCode: _countryCode,
          ),
        SectionHeader(l10n.yourReview, icon: Icons.rate_review_outlined),
        OwnReviewSection(
          key: ValueKey(_reviewGeneration),
          place: _ownPlace ?? _draft,
          onSave: _saveOwnReview,
          publishedImages: _publishedImagesOf(widget.state, subject),
        ),
        if (widget.state.identity != null &&
            widget.state.published != null) ...[
          const SizedBox(height: 8),
          PublishReviewSection(
            place: _ownPlace ?? _draft,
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
            askPlaceName: widget.isAddress,
            onOsmRef: _setOsmRef,
            onSubjectResolved: _setReviewSubject,
            onWritten: (subject) {
              _forgetCachedReviews(widget.state, subject);
              _linkExisting();
            },
          ),
        ],
        const SizedBox(height: 12),
        SectionHeader(l10n.reviewsOthers, icon: Icons.star_outline),
        ReviewsSection(subject: subject, source: widget.state.reviews),
        SourcesSection([
          l10n.poiFooter,
          l10n.osmContributors,
          if (widget.state.wikiNearby) l10n.wikiAttribution,
          l10n.mangroveSource,
          l10n.reviewsLicense,
        ]),
      ],
    );
  }
}
