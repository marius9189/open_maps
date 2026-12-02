import '../../l10n/generated/app_localizations.dart';
import '../config/service_overrides.dart';
import '../config/service_probe.dart';

/// Übersetzt die rohen Prüf- und Eingabecodes in die Sprache der Oberfläche.
String serviceInputErrorText(
  AppLocalizations l10n,
  ServiceInputError error,
) =>
    switch (error) {
      ServiceInputError.empty => l10n.serviceInputEmpty,
      ServiceInputError.invalid => l10n.serviceInputInvalid,
      ServiceInputError.insecure => l10n.serviceInputInsecure,
      ServiceInputError.credentials => l10n.serviceInputCredentials,
      ServiceInputError.query => l10n.serviceInputQuery,
      ServiceInputError.wikipediaHost => l10n.serviceInputWikipediaHost('{lang}'),
    };

String serviceProbeErrorText(
  AppLocalizations l10n,
  ServiceProbeResult result,
) {
  final url = result.endpoint ?? '';
  return switch (result.issue) {
    null => '',
    ServiceProbeIssue.unreachable => l10n.serviceProbeUnreachable(url),
    ServiceProbeIssue.status =>
      l10n.serviceProbeStatus(url, result.statusCode ?? 0),
    ServiceProbeIssue.content => l10n.serviceProbeContent(
        url,
        serviceExpectationText(l10n, result.expected),
      ),
    ServiceProbeIssue.attribution => l10n.serviceProbeAttribution(url),
  };
}

/// Was an dieser Stelle erwartet wurde – Teil der Fehlermeldung.
String serviceExpectationText(
  AppLocalizations l10n,
  ServiceExpectation? expected,
) =>
    switch (expected) {
      null => '',
      ServiceExpectation.photon => l10n.serviceExpectPhoton,
      ServiceExpectation.nominatim => l10n.serviceExpectNominatim,
      ServiceExpectation.wikipedia => l10n.serviceExpectWikipedia,
      ServiceExpectation.mangrove => l10n.serviceExpectMangrove,
      ServiceExpectation.osm => l10n.serviceExpectOsm,
      ServiceExpectation.overpass => l10n.serviceExpectOverpass,
      ServiceExpectation.mapStyle => l10n.serviceExpectMapStyle,
    };

String serviceProbeWarningText(
  AppLocalizations l10n,
  ServiceProbeWarning warning,
) =>
    switch (warning) {
      ServiceProbeWarning.insecureAssets => l10n.serviceProbeInsecureAssets,
    };
