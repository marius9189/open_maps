import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../config/services.dart';
import '../widgets/async_section.dart';
import '../widgets/copy_menu.dart';

/// Adresse, Öffnungszeiten, Website und Telefon zu einem Ort. Kommt aus
/// OpenStreetMap; Fehler bleiben still, die Bewertungen stehen darüber.
class PoiInfoSection extends StatefulWidget {
  const PoiInfoSection({
    super.key,
    required this.source,
    required this.point,
    this.services = const Services(),
    this.name,
    this.sourceRef,
    this.onCountryCode,
    this.onOsmRef,
  });

  final PoiDetailsSource source;
  final Services services;
  final GeoPoint point;
  final String? name;
  final String? sourceRef;

  /// Meldet das Land des POI, sobald es bekannt ist – die Wikipedia-Suche
  /// braucht es für die Sprachen des Landes.
  final ValueChanged<String?>? onCountryCode;

  /// Meldet die vollständige OSM-Kennung (`osm:node/123`), sobald sie
  /// feststeht. Der Kachel-Layer liefert nur eine Zahl; erst hier wird daraus
  /// ein Objekt, auf das sich Meldung und Bearbeiten beziehen können.
  final ValueChanged<String?>? onOsmRef;

  @override
  State<PoiInfoSection> createState() => _PoiInfoSectionState();
}

class _PoiInfoSectionState extends State<PoiInfoSection> {
  Future<PoiDetails?> _load() async {
    final details = await widget.source.forPoi(
      point: widget.point,
      name: widget.name,
      sourceRef: widget.sourceRef,
    );
    widget.onCountryCode?.call(details?.countryCode);
    widget.onOsmRef?.call(details?.osmRef);
    return details;
  }

  @override
  Widget build(BuildContext context) {
    return AsyncSection<PoiDetails>(
      request: (widget.point, widget.name, widget.sourceRef),
      load: _load,
      isEmpty: (details) => details.isEmpty,
      builder: (context, details) => Padding(
        padding: const EdgeInsets.only(top: 12),
        child: _Body(details: details, point: widget.point, services: widget.services),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.details,
    required this.point,
    required this.services,
  });

  final PoiDetails details;
  final GeoPoint point;
  final Services services;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final edit = services.osm.editUri(
      type: details.osmType,
      id: details.osmId,
      point: point,
    );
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
        if (edit != null)
          Tooltip(
            message: l10n.osmEditHint,
            child: TextButton.icon(
              onPressed: () =>
                  launchUrl(edit, mode: LaunchMode.externalApplication),
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: Text(l10n.osmEditAction),
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
            ),
          ),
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

class _Row extends StatelessWidget {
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

  Future<void> _open(BuildContext context) async {
    final target = link;
    if (target == null) return;
    final uri = Uri.tryParse(target);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: CopyMenu(
        value: value,
        label: label,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(
                icon,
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
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  InkWell(
                    onTap: link == null ? null : () => _open(context),
                    child: Text(
                      value,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: link == null
                            ? null
                            : theme.colorScheme.primary,
                        decoration: link == null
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
}
