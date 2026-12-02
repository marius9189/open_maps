import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../config/map_styles.dart';
import '../config/service_overrides.dart';
import '../config/service_probe.dart';
import '../config/services.dart';
import '../language.dart';
import 'service_edit_dialog.dart';
import 'service_messages.dart';

/// „Externe Dienste": was die App anfragt und unter welcher Adresse.
///
/// Die Werte kommen aus [Services], also aus genau der Konfiguration, mit der
/// die Adapter laufen – keine zweite Liste, die auseinanderliefe. Jede Zeile
/// lässt sich ändern; übernommen wird eine Adresse erst nach bestandener
/// Prüfung. „Voreinstellung laden" stellt den Stand des Baus wieder her.
class ServicesPage extends StatefulWidget {
  const ServicesPage({
    super.key,
    required this.services,
    required this.profile,
    required this.defaultProfile,
    required this.onApply,
    required this.onReset,
    this.osmSignedIn = false,
    this.probe,
  });

  final Services services;

  /// Der gerade geladene Kartenstil.
  final ProviderProfile profile;

  /// Das mitgelieferte Profil; Ziel von „Zurücksetzen".
  final ProviderProfile defaultProfile;

  /// Speichert die geprüften Adressen einer Quelle. `false` heißt: nicht
  /// übernommen (etwa weil die OSM-Abmeldung nicht bestätigt wurde).
  final Future<bool> Function(
    ServiceSource source,
    ServiceOverrides candidate, {
    required bool signOutConfirmed,
  }) onApply;

  /// Stellt eine Quelle auf die Vorgabe zurück.
  final Future<bool> Function(
    ServiceSource source, {
    required bool signOutConfirmed,
  }) onReset;

  /// Ob gerade ein OSM-Token liegt: dann braucht ein Serverwechsel eine
  /// ausdrückliche Zustimmung.
  final bool osmSignedIn;

  final ServiceProbe? probe;

  @override
  State<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends State<ServicesPage> {
  late ProviderProfile _profile = widget.profile;
  ServiceProbe? _ownProbe;
  ServiceSource? _busy;
  String? _message;
  String? _error;

  Services get _services => widget.services;

  ServiceProbe get _probe => widget.probe ?? (_ownProbe ??= ServiceProbe());

  /// Ein unbekannter gespeicherter Stil fällt auf die Vorgabe zurück; dann ist
  /// auch nichts „eigen" und der Zurücksetzen-Knopf bleibt aus.
  bool get _mapIsCustom =>
      MapStyles.selectedId(
        widget.defaultProfile,
        _services.overrides.mapStyle,
      ) !=
      widget.defaultProfile.id;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final osm = _services.osm;
    final overpass = _services.overpassEndpoints;
    final osmUrl = osm.apiBase == osm.webBase
        ? osm.webBase
        : '${osm.webBase}\n${osm.apiBase}';

    final rows = <_ServiceRow>[
      _ServiceRow(
        source: ServiceSource.map,
        icon: Icons.map_outlined,
        title: l10n.serviceMap,
        purpose: l10n.serviceMapPurpose,
        url: _profile.style,
      ),
      _ServiceRow(
        source: ServiceSource.photon,
        icon: Icons.search,
        title: l10n.serviceSearch,
        purpose: l10n.serviceSearchPurpose,
        url: _services.photonBase,
      ),
      _ServiceRow(
        source: ServiceSource.nominatim,
        icon: Icons.place_outlined,
        title: l10n.serviceDetails,
        purpose: l10n.serviceDetailsPurpose,
        url: _services.nominatimBase,
      ),
      _ServiceRow(
        source: ServiceSource.wikipedia,
        icon: Icons.article_outlined,
        title: l10n.serviceWikipedia,
        purpose: l10n.serviceWikipediaPurpose,
        url: 'https://${_services.wikipediaHost(Language.code)}',
      ),
      _ServiceRow(
        source: ServiceSource.mangrove,
        icon: Icons.star_outline,
        title: l10n.serviceReviews,
        purpose: l10n.serviceReviewsPurpose,
        url: [
          _services.mangroveBase,
          _services.mangroveUploadBase,
          _services.mangroveFilesBase,
        ].join('\n'),
      ),
      _ServiceRow(
        source: ServiceSource.osm,
        icon: Icons.flag_outlined,
        title: l10n.serviceOsm,
        purpose: l10n.serviceOsmPurpose,
        url: osmUrl,
      ),
      _ServiceRow(
        source: ServiceSource.overpass,
        icon: Icons.travel_explore,
        title: l10n.serviceOverpass,
        purpose: l10n.serviceOverpassPurpose,
        url: overpass.isEmpty ? l10n.serviceNoEndpoint : overpass.join('\n'),
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.servicesExplain, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        _buildOsmBanner(theme, l10n),
        const SizedBox(height: 8),
        if (_error != null) ...[
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 8),
        ] else if (_message != null) ...[
          Text(
            _message!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 8),
        ],
        for (final row in rows)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(row.icon),
            title: Row(
              children: [
                Flexible(child: Text(row.title)),
                if (_isCustom(row.source)) ...[
                  const SizedBox(width: 8),
                  Text(
                    l10n.serviceCustom,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ],
            ),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.purpose),
                const SizedBox(height: 2),
                if (row.source == ServiceSource.map)
                  _buildStyleSelector(theme, l10n)
                else
                  SelectableText(
                    row.url,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
            trailing: _buildActions(row.source, l10n),
          ),
      ],
    );
  }

  Widget _buildOsmBanner(ThemeData theme, AppLocalizations l10n) {
    final osm = _services.osm;
    return Container(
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
                osm.isProduction ? Icons.public : Icons.science_outlined,
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                osm.isProduction ? l10n.servicesProduction : l10n.servicesDev,
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
          if (!osm.isProduction) ...[
            const SizedBox(height: 4),
            Text(l10n.servicesDevNotice, style: theme.textTheme.bodySmall),
          ],
        ],
      ),
    );
  }

  Widget _buildStyleSelector(ThemeData theme, AppLocalizations l10n) {
    final selected = MapStyles.selectedId(
      widget.defaultProfile,
      _services.overrides.mapStyle,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButton<String>(
          value: selected,
          isDense: true,
          underline: const SizedBox.shrink(),
          onChanged: _busy == null
              ? (id) {
                  if (id == null) return;
                  if (id == customMapStyleId) {
                    _editMapStyle();
                  } else {
                    _selectStyle(id);
                  }
                }
              : null,
          items: [
            for (final preset in MapStyles.presets(widget.defaultProfile))
              DropdownMenuItem(value: preset.id, child: Text(preset.label)),
            DropdownMenuItem(
              value: customMapStyleId,
              child: Text(l10n.serviceStyleCustom),
            ),
          ],
        ),
        SelectableText(
          _profile.style,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }

  Widget _buildActions(ServiceSource source, AppLocalizations l10n) {
    final busy = _busy != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_busy == source)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        // Der Knopf steht bei jeder Quelle; ohne eigene Adresse ist er
        // deaktiviert statt zu verschwinden.
        IconButton(
          icon: const Icon(Icons.settings_backup_restore),
          tooltip: l10n.serviceReset,
          onPressed: busy || !_isCustom(source)
              ? null
              : () => _reset(source),
        ),
        // Beim Kartenstil öffnet schon das Menü den Eingabedialog; eine eigene
        // Adresse bekommt hier trotzdem ihren Stift, um sie zu ändern.
        if (source != ServiceSource.map || _mapIsCustom)
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: l10n.serviceEdit,
            onPressed: busy ? null : () => _edit(source),
          ),
      ],
    );
  }

  /// Die Probe braucht die Adressen, die nach dem Speichern gälten – sonst
  /// würde sie die alten prüfen.
  Future<ServiceProbeResult> _probeCandidate(
    ServiceSource source,
    ServiceOverrides candidate,
  ) {
    if (source == ServiceSource.map) {
      final profile = MapStyles.profileFor(
        widget.defaultProfile,
        candidate.mapStyle,
        missingAttribution: candidate.mapAttribution ?? '',
      );
      return _probe.checkMapStyle(
        profile.style,
        fallbackAttribution: profile.attribution,
      );
    }
    final merged = Services.withOverrides(
      _services.normalizeOverrides(_services.overrides.merge(source, candidate)),
    );
    return _probe.check(source, merged);
  }

  Future<void> _edit(ServiceSource source) async {
    final l10n = AppLocalizations.of(context);
    final services = _services;

    final fields = <ServiceField>[];
    late ServiceOverrides Function(List<String> values) build;
    switch (source) {
      case ServiceSource.photon:
        fields.add(ServiceField(
          label: l10n.serviceFieldUrl,
          initial: services.photonBase,
          hint: 'https://',
        ));
        build = (values) =>
            ServiceOverrides(photonBase: normalizeBaseUrl(values[0]));
      case ServiceSource.nominatim:
        fields.add(ServiceField(
          label: l10n.serviceFieldUrl,
          initial: services.nominatimBase,
          hint: 'https://',
        ));
        build = (values) =>
            ServiceOverrides(nominatimBase: normalizeBaseUrl(values[0]));
      case ServiceSource.wikipedia:
        fields.add(ServiceField(
          label: l10n.serviceFieldWikipedia,
          initial: services.wikipediaHostPattern,
          hint: l10n.serviceFieldWikipediaHint('{lang}'),
        ));
        build = (values) => ServiceOverrides(
              wikipediaHost: normalizeWikipediaHost(values[0]),
            );
      case ServiceSource.mangrove:
        fields.addAll([
          ServiceField(
            label: l10n.serviceFieldMangroveApi,
            initial: services.mangroveBase,
            hint: 'https://',
          ),
          ServiceField(
            label: l10n.serviceFieldMangroveUpload,
            initial: services.mangroveUploadBase,
            hint: 'https://',
          ),
          ServiceField(
            label: l10n.serviceFieldMangroveFiles,
            initial: services.mangroveFilesBase,
            hint: 'https://',
          ),
        ]);
        build = (values) => ServiceOverrides(
              mangroveBase: normalizeBaseUrl(values[0]),
              mangroveUploadBase: normalizeBaseUrl(values[1]),
              mangroveFilesBase: normalizeBaseUrl(values[2]),
            );
      case ServiceSource.osm:
        fields.addAll([
          ServiceField(
            label: l10n.serviceFieldOsmWeb,
            initial: services.osm.webBase,
            hint: 'https://',
          ),
          ServiceField(
            label: l10n.serviceFieldOsmApi,
            initial: services.osm.apiBase,
            hint: 'https://',
          ),
          ServiceField(
            label: l10n.serviceFieldOsmHistory,
            initial: services.osmHistoryBase,
            hint: 'https://',
          ),
        ]);
        build = (values) => ServiceOverrides(
              osmWebBase: normalizeBaseUrl(values[0]),
              osmApiBase: normalizeBaseUrl(values[1]),
              osmHistoryBase: normalizeBaseUrl(values[2]),
            );
      case ServiceSource.overpass:
        fields.add(ServiceField(
          label: l10n.serviceFieldOverpass,
          initial: services.overpassEndpoints.join('\n'),
          hint: l10n.serviceFieldOverpassHint,
          multiline: true,
        ));
        build = (values) =>
            ServiceOverrides(overpassEndpoints: normalizeOverpassList(values[0]));
      case ServiceSource.map:
        return _editMapStyle();
    }

    final result = await showDialog<ServiceEditResult>(
      context: context,
      builder: (context) => ServiceEditDialog(
        title: l10n.serviceEditTitle(_titleFor(source, l10n)),
        fields: fields,
        build: build,
        probe: (candidate) => _probeCandidate(source, candidate),
      ),
    );
    if (result == null || !mounted) return;
    await _apply(source, result.overrides, warning: result.warning);
  }

  Future<void> _editMapStyle() async {
    final l10n = AppLocalizations.of(context);
    final result = await showDialog<ServiceEditResult>(
      context: context,
      builder: (context) => ServiceEditDialog(
        title: l10n.serviceEditTitle(l10n.serviceMap),
        fields: [
          ServiceField(
            label: l10n.serviceFieldStyle,
            initial: _profile.style,
            hint: l10n.serviceFieldStyleHint,
          ),
          ServiceField(
            label: l10n.serviceFieldAttribution,
            initial: _mapIsCustom
                ? (_services.overrides.mapAttribution ?? '')
                : '',
            hint: l10n.serviceFieldAttributionHint,
          ),
        ],
        build: (values) {
          final attribution = values[1].trim();
          return ServiceOverrides(
            mapStyle: normalizeBaseUrl(values[0]),
            mapAttribution: attribution.isEmpty ? null : attribution,
          );
        },
        probe: (candidate) {
          final profile = MapStyles.profileFor(
            widget.defaultProfile,
            candidate.mapStyle,
            missingAttribution: candidate.mapAttribution ?? '',
          );
          return _probe.checkMapStyle(
            profile.style,
            fallbackAttribution: profile.attribution,
          );
        },
      ),
    );
    if (result == null || !mounted) return;
    await _apply(ServiceSource.map, result.overrides, warning: result.warning);
  }

  Future<void> _selectStyle(String id) async {
    final l10n = AppLocalizations.of(context);
    final stored = MapStyles.storedValue(widget.defaultProfile, id);
    final candidate = ServiceOverrides(mapStyle: stored);
    setState(() {
      _busy = ServiceSource.map;
      _message = null;
      _error = null;
    });
    final result = await _probeCandidate(ServiceSource.map, candidate);
    if (!mounted) return;
    if (!result.ok) {
      setState(() {
        _busy = null;
        _error = serviceProbeErrorText(l10n, result);
      });
      return;
    }
    await _apply(ServiceSource.map, candidate, warning: result.warning);
  }

  Future<void> _apply(
    ServiceSource source,
    ServiceOverrides candidate, {
    ServiceProbeWarning? warning,
  }) async {
    final l10n = AppLocalizations.of(context);
    setState(() {
      _busy = source;
      _message = null;
      _error = null;
    });
    try {
      var confirmed = false;
      if (source == ServiceSource.osm &&
          _osmHostChanges(candidate) &&
          widget.osmSignedIn) {
        final yes = await _confirmSignOut(l10n);
        if (!mounted) return;
        if (!yes) {
          setState(() {
            _busy = null;
            _message = l10n.serviceSignOutKept;
          });
          return;
        }
        confirmed = true;
      }

      final applied = await widget.onApply(
        source,
        candidate,
        signOutConfirmed: confirmed,
      );
      if (!mounted) return;
      if (!applied) {
        setState(() {
          _busy = null;
          _error = l10n.serviceSignOutKept;
        });
        return;
      }
      if (source == ServiceSource.map) {
        _profile = MapStyles.profileFor(
          widget.defaultProfile,
          candidate.mapStyle,
          missingAttribution: candidate.mapAttribution ?? '',
        );
      }
      setState(() {
        _busy = null;
        _message = warning == null
            ? l10n.serviceSaved
            : serviceProbeWarningText(l10n, warning);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _error = '$error';
      });
    }
  }

  Future<void> _reset(ServiceSource source) async {
    final l10n = AppLocalizations.of(context);
    final prospect = Services.withOverrides(
      _services.normalizeOverrides(_services.overrides.without(source)),
    );
    setState(() {
      _busy = source;
      _message = null;
      _error = null;
    });
    try {
      var confirmed = false;
      if (source == ServiceSource.osm &&
          widget.osmSignedIn &&
          (prospect.osm.webBase != _services.osm.webBase ||
              prospect.osm.apiBase != _services.osm.apiBase)) {
        final yes = await _confirmSignOut(l10n);
        if (!mounted) return;
        if (!yes) {
          setState(() {
            _busy = null;
            _message = l10n.serviceSignOutKept;
          });
          return;
        }
        confirmed = true;
      }

      final applied = await widget.onReset(
        source,
        signOutConfirmed: confirmed,
      );
      if (!mounted) return;
      if (!applied) {
        setState(() {
          _busy = null;
          _error = l10n.serviceSignOutKept;
        });
        return;
      }
      setState(() {
        _busy = null;
        if (source == ServiceSource.map) _profile = widget.defaultProfile;
        _message = l10n.serviceResetDone;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = null;
        _error = '$error';
      });
    }
  }

  /// Wechselt die künftige OSM-Adresse den Host? Nur dann ist die Anmeldung
  /// betroffen.
  bool _osmHostChanges(ServiceOverrides candidate) {
    final next = Services.withOverrides(
      _services.normalizeOverrides(
        _services.overrides.merge(ServiceSource.osm, candidate),
      ),
    ).osm;
    final current = _services.osm;
    return next.webBase != current.webBase || next.apiBase != current.apiBase;
  }

  Future<bool> _confirmSignOut(AppLocalizations l10n) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: Text(l10n.serviceSignOutTitle),
        content: Text(l10n.serviceSignOutBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.serviceSignOutCancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.serviceSignOutConfirm),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  bool _isCustom(ServiceSource source) =>
      source == ServiceSource.map ? _mapIsCustom : _services.isCustom(source);

  String _titleFor(ServiceSource source, AppLocalizations l10n) =>
      switch (source) {
        ServiceSource.map => l10n.serviceMap,
        ServiceSource.photon => l10n.serviceSearch,
        ServiceSource.nominatim => l10n.serviceDetails,
        ServiceSource.wikipedia => l10n.serviceWikipedia,
        ServiceSource.mangrove => l10n.serviceReviews,
        ServiceSource.osm => l10n.serviceOsm,
        ServiceSource.overpass => l10n.serviceOverpass,
      };
}

class _ServiceRow {
  const _ServiceRow({
    required this.source,
    required this.icon,
    required this.title,
    required this.purpose,
    required this.url,
  });

  final ServiceSource source;
  final IconData icon;
  final String title;
  final String purpose;
  final String url;
}
