import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../widgets/async_section.dart';
import '../widgets/copy_menu.dart';
import '../widgets/section_header.dart';

/// Adresse, Öffnungszeiten, Website und Telefon zu einem Ort. Kommt aus
/// OpenStreetMap; Fehler bleiben still, die Bewertungen stehen darüber.
class PoiInfoSection extends StatefulWidget {
  const PoiInfoSection({
    super.key,
    required this.source,
    required this.point,
    this.name,
    this.sourceRef,
    this.onCountryCode,
    this.onOsmRef,
  });

  final PoiDetailsSource source;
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
      builder: (context, details) => _Body(details: details),
    );
  }
}

/// Die Zeilen des Abschnitts, ohne die Quelle: die steht unten unter „Quellen".
class _Body extends StatelessWidget {
  const _Body({required this.details});

  final PoiDetails details;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(l10n.sectionOsmInfo, icon: Icons.place_outlined),
        if (details.description != null)
          _Row(label: l10n.description, value: details.description!),
        if (details.addressLine != null)
          _Row(label: l10n.address, value: details.addressLine!),
        if (details.openingHours != null)
          _Row(label: l10n.openingHours, value: details.openingHours!),
        if (details.website != null)
          _Row(
            label: l10n.website,
            value: details.website!,
            link: details.website,
          ),
        if (details.phone != null)
          _Row(
            label: l10n.phone,
            value: details.phone!,
            link: 'tel:${details.phone!.replaceAll(' ', '')}',
          ),
        if (details.cuisine != null)
          _Row(label: l10n.cuisine, value: details.cuisine!),
        if (details.wheelchair != null)
          _Row(
            label: l10n.wheelchair,
            value: switch (details.wheelchair!) {
              WheelchairAccess.yes => l10n.wheelchairYes,
              WheelchairAccess.limited => l10n.wheelchairLimited,
              WheelchairAccess.no => l10n.wheelchairNo,
            },
          ),
        if (details.operator != null)
          _Row(label: l10n.operator, value: details.operator!),
      ],
    );
  }
}

/// Eine Angabe: Name links in fester Breite, Wert rechts.
///
/// Vorher stand der Name über dem Wert; acht Angaben waren acht gestapelte
/// Blöcke. Langes Drücken oder Rechtsklick kopiert den Wert weiter.
class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value, this.link});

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
    return CopyMenu(
      value: value,
      label: label,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 92,
              child: Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: link == null ? null : () => _open(context),
                child: Text(
                  value,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: link == null ? null : theme.colorScheme.primary,
                    decoration: link == null ? null : TextDecoration.underline,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
