import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../categories.dart';
import '../widgets/reviews_section.dart';
import 'own_review.dart';
import 'place_editor.dart';
import 'poi_info.dart';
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
  _closeOpenPanel?.call();

  final completer = Completer<void>();
  late final OverlayEntry entry;
  final hostKey = GlobalKey<_DetailPanelHostState>();

  void collapse() => hostKey.currentState?.collapse();

  void close() {
    if (completer.isCompleted) return;
    if (_closeOpenPanel == close) {
      _closeOpenPanel = null;
      openDetailPoint.value = null;
    }
    if (_collapseOpenPanel == collapse) _collapseOpenPanel = null;
    entry.remove();
    entry.dispose();
    completer.complete();
  }

  entry = OverlayEntry(
    builder: (_) => _DetailPanelHost(
      key: hostKey,
      title: title,
      address: address,
      refresh: refresh,
      cameraMoving: cameraMoving,
      onClose: close,
      builder: builder,
    ),
  );
  _closeOpenPanel = close;
  _collapseOpenPanel = collapse;
  openDetailPoint.value = point;
  target.insert(entry);
  return completer.future;
}

class _DetailPanelScope extends InheritedWidget {
  const _DetailPanelScope({
    required this.onClose,
    required this.cameraMoving,
    required super.child,
  });

  final VoidCallback onClose;
  final ValueListenable<bool>? cameraMoving;

  static _DetailPanelScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_DetailPanelScope>();

  @override
  bool updateShouldNotify(_DetailPanelScope oldWidget) =>
      onClose != oldWidget.onClose || cameraMoving != oldWidget.cameraMoving;
}

/// Schließt das Blatt, in dem [context] steckt.
void closeDetailPanel(BuildContext context) =>
    _DetailPanelScope.of(context)?.onClose();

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
  }

  Future<void> _loadAddress() async {
    final load = widget.address;
    if (load == null) return;
    final address = await load();
    if (!mounted || address == null || address.trim().isEmpty) return;
    setState(() => _address = address);
  }

  @override
  void didUpdateWidget(covariant _DetailPanelHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.refresh != widget.refresh) {
      oldWidget.refresh?.removeListener(_onRefresh);
      widget.refresh?.addListener(_onRefresh);
    }
    if (oldWidget.cameraMoving != widget.cameraMoving) {
      oldWidget.cameraMoving?.removeListener(_onCameraMoving);
      widget.cameraMoving?.addListener(_onCameraMoving);
    }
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
            child: _DetailPanelScope(
              onClose: widget.onClose,
              cameraMoving: widget.cameraMoving,
              child: MouseRegion(
                onEnter: (_) => detailPanelHovered.value = true,
                onExit: (_) => detailPanelHovered.value = false,
                // Die Karte ist ein HTML-Element (Platform View) unter der
                // Flutter-Ebene: Ohne diesen Riegel erreichen Wisch- und
                // Mausrad-Gesten des Blattes auch die Karte, und sie bewegt
                // sich beim Scrollen der Informationen mit.
                child: PointerInterceptor(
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
                                    shrinkWrap: true,
                                    padding:
                                        const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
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

class _PlaceDetailsBody extends StatelessWidget {
  const _PlaceDetailsBody({required this.state, required this.place});

  final AppState state;
  final Place place;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final point = GeoPoint(place.lat, place.lon);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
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
        const SizedBox(height: 12),
        Row(
          children: [
            FilledButton.tonalIcon(
              onPressed: () => showPlaceEditor(
                context: context,
                state: state,
                point: point,
                existing: place,
              ),
              icon: const Icon(Icons.edit_outlined),
              label: Text(l10n.edit),
            ),
            const Spacer(),
            Text(
              '${place.lat.toStringAsFixed(5)}, ${place.lon.toStringAsFixed(5)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
        if (place.sourceRef != null)
          PoiInfoSection(
            source: state.details,
            point: point,
            name: place.name,
            sourceRef: place.sourceRef,
          ),
        WikiSection(source: state.wiki, point: point, name: place.name),
        const Divider(height: 32),
        Text(l10n.reviews, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        OwnReviewSection(place: place, onSave: state.save),
        const SizedBox(height: 12),
        ReviewsSection(subject: place.geo.build(), source: state.reviews),
        const SizedBox(height: 12),
        Text(
          _sourceLine(l10n, place),
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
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
  ValueListenable<bool>? cameraMoving,
  OverlayState? overlay,
}) {
  return _showDetailPanel(
    context: context,
    overlay: overlay,
    cameraMoving: cameraMoving,
    point: point,
    address: () => _addressOf(state, point, name, sourceRef),
    title: () => name,
    builder: (_) => _PoiDetails(
      state: state,
      point: point,
      name: name,
      categoryId: categoryId,
      sourceRef: sourceRef,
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
  });

  final AppState state;
  final GeoPoint point;
  final String name;
  final String categoryId;
  final String? sourceRef;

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

  /// Sobald eine eigene Bewertung abgegeben wurde, ist der POI ein Ort.
  Place? _ownPlace;
  bool _ownSaved = false;

  Future<void> _saveOwnReview(Place place) async {
    final first = !_ownSaved;
    _ownSaved = true;
    _ownPlace = place;
    await widget.state.save(place);
    if (first && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppLocalizations.of(context).savedReviewPrivate),
        ),
      );
    }
  }

  Future<void> _save(BuildContext context) async {
    final panel = _DetailPanelScope.of(context);
    final duplicate =
        _ownPlace ?? widget.state.duplicateOf(widget.point, widget.name);
    if (duplicate != null) {
      await showPlaceDetails(
        context: context,
        state: widget.state,
        placeId: duplicate.id,
        cameraMoving: panel?.cameraMoving,
      );
      return;
    }
    final place = Place.create(
      lat: widget.point.lat,
      lon: widget.point.lon,
      name: widget.name,
      categoryId: widget.categoryId,
      source: PlaceSource.osm,
      sourceRef: widget.sourceRef,
    );
    await widget.state.save(place);
    if (!mounted) return;
    final l10n = AppLocalizations.of(this.context);
    final messenger = ScaffoldMessenger.of(this.context);
    closeDetailPanel(this.context);
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.savedNamed(widget.name))),
    );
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Chip(
          label: Text(categoryName(l10n, widget.categoryId)),
          visualDensity: VisualDensity.compact,
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () => _save(context),
          icon: const Icon(Icons.bookmark_add_outlined),
          label: Text(l10n.remember),
        ),
        const SizedBox(height: 8),
        PoiInfoSection(
          source: widget.state.details,
          point: widget.point,
          name: widget.name,
          sourceRef: widget.sourceRef,
        ),
        WikiSection(
          source: widget.state.wiki,
          point: widget.point,
          name: widget.name,
        ),
        const Divider(height: 32),
        Text(l10n.reviews, style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        OwnReviewSection(place: _ownPlace ?? _draft, onSave: _saveOwnReview),
        const SizedBox(height: 12),
        ReviewsSection(subject: geo.build(), source: widget.state.reviews),
        const SizedBox(height: 12),
        Text(
          l10n.poiFooter,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
