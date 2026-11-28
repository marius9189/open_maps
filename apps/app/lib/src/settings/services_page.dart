import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../config/services.dart';
import '../language.dart';

/// „Externe Dienste": was die App anfragt und unter welcher Adresse.
///
/// Die Werte kommen aus [Services], also aus genau der Konfiguration, mit der
/// die Adapter laufen – keine zweite Liste, die auseinanderliefe. Die Karte
/// steht mit ihrem Style aus dem Provider-Profil dabei; die Kachel-Hosts
/// liefert der Style selbst.
class ServicesPage extends StatelessWidget {
  const ServicesPage({
    super.key,
    required this.services,
    required this.profile,
  });

  final Services services;
  final ProviderProfile profile;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final osm = services.osm;
    final osmUrl = osm.apiBase == osm.webBase
        ? osm.webBase
        : '${osm.webBase}\n${osm.apiBase}';
    final overpass = services.overpassEndpoints;

    final rows = <({IconData icon, String title, String purpose, String url})>[
      (
        icon: Icons.map_outlined,
        title: l10n.serviceMap,
        purpose: l10n.serviceMapPurpose,
        url: profile.style,
      ),
      (
        icon: Icons.search,
        title: l10n.serviceSearch,
        purpose: l10n.serviceSearchPurpose,
        url: services.photonBase,
      ),
      (
        icon: Icons.place_outlined,
        title: l10n.serviceDetails,
        purpose: l10n.serviceDetailsPurpose,
        url: services.nominatimBase,
      ),
      (
        icon: Icons.article_outlined,
        title: l10n.serviceWikipedia,
        purpose: l10n.serviceWikipediaPurpose,
        url: 'https://${services.wikipediaHost(Language.code)}',
      ),
      (
        icon: Icons.star_outline,
        title: l10n.serviceReviews,
        purpose: l10n.serviceReviewsPurpose,
        url: services.mangroveBase,
      ),
      (
        icon: Icons.flag_outlined,
        title: l10n.serviceOsm,
        purpose: l10n.serviceOsmPurpose,
        url: osmUrl,
      ),
      (
        icon: Icons.travel_explore,
        title: l10n.serviceOverpass,
        purpose: l10n.serviceOverpassPurpose,
        url: overpass.isEmpty ? l10n.serviceNoEndpoint : overpass.join('\n'),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.servicesExplain,
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: osm.isProduction
                ? theme.colorScheme.surfaceContainerHighest
                : theme.colorScheme.tertiaryContainer,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    osm.isProduction
                        ? Icons.public
                        : Icons.science_outlined,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    osm.isProduction
                        ? l10n.servicesProduction
                        : l10n.servicesDev,
                    style: theme.textTheme.labelLarge,
                  ),
                ],
              ),
              if (!osm.isProduction) ...[
                const SizedBox(height: 4),
                Text(
                  l10n.servicesDevNotice,
                  style: theme.textTheme.bodySmall,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (final row in rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(row.icon),
            title: Text(row.title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.purpose),
                const SizedBox(height: 2),
                SelectableText(
                  row.url,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
