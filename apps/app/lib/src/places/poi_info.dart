import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';

/// Adresse, Öffnungszeiten, Website und Telefon zu einem Ort. Kommt aus
/// OpenStreetMap; Fehler bleiben still, die Bewertungen stehen darüber.
class PoiInfoSection extends StatefulWidget {
  const PoiInfoSection({
    super.key,
    required this.source,
    required this.point,
    this.name,
    this.sourceRef,
  });

  final PoiDetailsSource source;
  final GeoPoint point;
  final String? name;
  final String? sourceRef;

  @override
  State<PoiInfoSection> createState() => _PoiInfoSectionState();
}

class _PoiInfoSectionState extends State<PoiInfoSection> {
  late Future<PoiDetails?> _future;

  @override
  void initState() {
    super.initState();
    _future = widget.source.forPoi(
      point: widget.point,
      name: widget.name,
      sourceRef: widget.sourceRef,
    );
  }

  @override
  void didUpdateWidget(covariant PoiInfoSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.sourceRef != widget.sourceRef ||
        oldWidget.point != widget.point) {
      _future = widget.source.forPoi(
        point: widget.point,
        name: widget.name,
        sourceRef: widget.sourceRef,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PoiDetails?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: LinearProgressIndicator(minHeight: 2),
          );
        }
        final details = snapshot.data;
        if (details == null || details.isEmpty) {
          return const SizedBox.shrink();
        }
        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: _Body(details: details),
        );
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.details});

  final PoiDetails details;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final rows = <Widget>[
      if (details.description != null)
        _Row(
          icon: Icons.info_outline,
          label: l10n.description,
          value: details.description!,
        ),
      if (details.addressLine != null)
        _Row(
          icon: Icons.place_outlined,
          label: l10n.address,
          value: details.addressLine!,
        ),
      if (details.openingHours != null)
        _Row(
          icon: Icons.schedule_outlined,
          label: l10n.openingHours,
          value: details.openingHours!,
        ),
      if (details.website != null)
        _Row(
          icon: Icons.public,
          label: l10n.website,
          value: details.website!,
          link: details.website,
        ),
      if (details.phone != null)
        _Row(
          icon: Icons.call_outlined,
          label: l10n.phone,
          value: details.phone!,
          link: 'tel:${details.phone!.replaceAll(' ', '')}',
        ),
      if (details.cuisine != null)
        _Row(
          icon: Icons.restaurant_outlined,
          label: l10n.cuisine,
          value: details.cuisine!,
        ),
      if (details.wheelchair != null)
        _Row(
          icon: Icons.accessible_outlined,
          label: l10n.wheelchair,
          value: switch (details.wheelchair!) {
            WheelchairAccess.yes => l10n.wheelchairYes,
            WheelchairAccess.limited => l10n.wheelchairLimited,
            WheelchairAccess.no => l10n.wheelchairNo,
          },
        ),
      if (details.operator != null)
        _Row(
          icon: Icons.business_outlined,
          label: l10n.operator,
          value: details.operator!,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ...rows,
        if (rows.isNotEmpty) const SizedBox(height: 4),
        Text(
          l10n.osmContributors,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _Row extends StatefulWidget {
  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.link,
  });

  final IconData icon;
  final String label;
  final String value;
  final String? link;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  final _menu = MenuController();

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(AppLocalizations.of(context).copied(widget.label))),
    );
  }

  Future<void> _open() async {
    final target = widget.link;
    if (target == null) return;
    final uri = Uri.tryParse(target);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  /// Langes Drücken (Touch) oder Rechtsklick (Desktop) öffnet „Feld
  /// kopieren". Kein Knopf in der Zeile: der nahm das Feld selbst in Beschlag.
  /// `MenuAnchor` statt `showMenu`: sein Menü landet im Overlay hinter dem
  /// Detail-Blatt, das selbst ein Overlay-Eintrag ist – mit `showMenu` wäre es
  /// unsichtbar darüber.
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: MenuAnchor(
        controller: _menu,
        menuChildren: [
          // Das Menü ist ein eigener Overlay-Eintrag über der HTML-Karte.
          PointerInterceptor(
            child: MenuItemButton(
              onPressed: _copy,
              child: Text(AppLocalizations.of(context).copyLabel(widget.label)),
            ),
          ),
        ],
        builder: (context, controller, child) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onLongPressStart: (details) =>
              _openMenuAt(context, controller, details.globalPosition),
          onSecondaryTapDown: (details) =>
              _openMenuAt(context, controller, details.globalPosition),
          child: child!,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                widget.icon,
                size: 18,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  InkWell(
                    onTap: widget.link == null ? null : _open,
                    child: Text(
                      widget.value,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: widget.link == null
                            ? null
                            : theme.colorScheme.primary,
                        decoration: widget.link == null
                            ? null
                            : TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _openMenuAt(
    BuildContext context,
    MenuController controller,
    Offset globalPosition,
  ) {
    final box = context.findRenderObject() as RenderBox?;
    controller.open(
      position: box == null ? null : box.globalToLocal(globalPosition),
    );
  }
}
