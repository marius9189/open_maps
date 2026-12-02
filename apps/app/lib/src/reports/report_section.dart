import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../widgets/panel_action.dart';
import 'osm_notes.dart';
import 'report_labels.dart';
import 'report_sheet.dart';

/// Die beiden Wege nach OpenStreetMap hinter dem Drei-Punkte-Knopf:
/// „In OSM bearbeiten" (mit Konto, ändert die Karte) und „Korrektur
/// vorschlagen" (Notiz, auch anonym).
///
/// Sie standen als zwei beschriftete Knöpfe unter den Angaben. Im Blatt stehen
/// sie jetzt neben dem Lesezeichen; die Angaben bleiben dadurch ruhig, und der
/// Unterschied der beiden Wege erklärt sich aus ihren Namen.
class PoiOsmMenu extends StatelessWidget {
  const PoiOsmMenu({
    super.key,
    required this.state,
    required this.title,
    required this.point,
    this.osmRef,
    this.placeId,
    this.categoryId,
    this.newPlace = false,
    this.suggestNewPlace = false,
    this.address,
    this.entries = const [],
  });

  final AppState state;
  final String title;
  final GeoPoint point;
  final String? osmRef;
  final String? placeId;
  final String? categoryId;

  /// Ein eigener Ort ohne OSM-Herkunft: dann heißt die Aktion „Bei OSM
  /// vorschlagen" und der Typ ist fest.
  final bool newPlace;

  /// Eine Adresse: neben der Korrektur darf auch ein neuer Ort im Haus
  /// vorgeschlagen werden (etwa ein Geschäft, das dort sitzt).
  final bool suggestNewPlace;

  /// Die aufgelöste Adresse des Blatts („Am Marstall 19, 30159 Hannover").
  /// Sie füllt beim Vorschlag das Adressfeld vor; fehlt sie, bleibt [title].
  final Future<String?> Function()? address;

  /// Weitere Einträge hinter den beiden Wegen nach OSM, abgetrennt durch eine
  /// Linie: beim gemerkten Ort etwa „Auf Karte ausblenden" und „Entfernen".
  final List<Widget> entries;

  /// Nur bei vollständiger Kennung: sonst gäbe es kein Objekt zu bearbeiten.
  Uri? _editUri() {
    final match = RegExp(r'^osm:(node|way|relation)/(\d+)$')
        .firstMatch(osmRef ?? '');
    if (match == null) return null;
    return state.services.osm.editUri(
      type: match.group(1),
      id: int.tryParse(match.group(2)!),
      point: point,
    );
  }

  Future<void> _openEdit(BuildContext context, Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  Future<void> _compose(BuildContext context, {bool proposeNew = false}) async {
    String? addressLine;
    if (proposeNew) {
      // Dieselbe aufgelöste Adresse wie in der Kopfzeile; fehlt sie, bleibt
      // wenigstens der Titel als Adresse.
      addressLine = await address?.call();
      if (!context.mounted) return;
    }
    final line = addressLine == null || addressLine.trim().isEmpty
        ? title
        : addressLine;
    showReportSheet(
      context: context,
      state: state,
      title: title,
      point: point,
      osmRef: osmRef,
      placeId: placeId,
      categoryId: categoryId,
      newPlace: newPlace || proposeNew,
      // Von einer Adresse aus ist der Name noch offen; bei einem gemerkten Ort
      // steht er schon als Titel.
      newPlaceName: proposeNew ? '' : null,
      // Der Ort an dieser Adresse; beim gemerkten Ort, was dort schon steht.
      attributes: proposeNew
          ? {if (line.isNotEmpty) 'addr': line}
          : _placeAttributes(),
    );
  }

  Map<String, String> _placeAttributes() {
    final id = placeId;
    if (id == null) return const {};
    return state.byId(id)?.osmAttributes ?? const {};
  }

  @override
  Widget build(BuildContext context) {
    final reports = state.reports;
    // Ohne Meldungsablage bleibt der Knopf, wenn der Aufrufer eigene Einträge
    // mitbringt; die Meldung ändert sich auch von außen (Liste, Wiederholen),
    // deshalb hört der Knopf auf den Bestand.
    if (reports == null) return _buildMenu(context);
    return AnimatedBuilder(
      animation: reports,
      builder: (context, _) => _buildMenu(context),
    );
  }

  Widget _buildMenu(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final report = state.reportFor(osmRef: osmRef, placeId: placeId);
    final edit = newPlace ? null : _editUri();
    final osm = [
      if (edit != null)
        MenuItemButton(
          onPressed: () => _openEdit(context, edit),
          child: Text(l10n.osmEditAction),
        ),
      // Ohne Meldungsablage gäbe es nichts zu senden: dann steht der Weg in den
      // Melde-Ablauf auch nicht da.
      if (state.reports != null && report == null) ...[
        if (!newPlace)
          MenuItemButton(
            onPressed: () => _compose(context),
            child: Text(l10n.poiReportAction),
          ),
        if (newPlace || suggestNewPlace)
          MenuItemButton(
            onPressed: () => _compose(context, proposeNew: !newPlace),
            child: Text(l10n.poiReportNewPlace),
          ),
      ],
    ];
    final all = [
      ...osm,
      if (osm.isNotEmpty && entries.isNotEmpty) const Divider(height: 1),
      ...entries,
    ];
    if (all.isEmpty) return const SizedBox.shrink();
    return Padding(
      // Der Abstand zum Lesezeichen gehört hierher, nicht neben den Knopf in
      // die Aktionsreihe: sonst bliebe er als Leerraum stehen, wenn nichts
      // anzubieten ist, und die Knöpfe stünden nicht bündig am Rand.
      padding: const EdgeInsets.only(left: 8),
      child: PanelActionMenu(tooltip: l10n.moreActions, entries: all),
    );
  }
}

/// Zeile im Ortsblatt: was gemeldet wurde und wie es bei OSM steht.
///
/// Ohne Meldung steht hier nichts – die Wege nach OSM öffnet [PoiOsmMenu]. Mit
/// Meldung bleibt der Weg zur Notiz dauerhaft sichtbar, und eine
/// fehlgeschlagene Meldung lässt sich hier erneut senden: ohne Zeitgeber,
/// ausdrücklich.
class PoiReportSection extends StatefulWidget {
  const PoiReportSection({super.key, required this.state, this.osmRef, this.placeId});

  final AppState state;
  final String? osmRef;
  final String? placeId;

  @override
  State<PoiReportSection> createState() => _PoiReportSectionState();
}

class _PoiReportSectionState extends State<PoiReportSection> {
  bool _sending = false;

  Future<void> _retry(PoiReport report) async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    setState(() => _sending = true);
    try {
      final sent = await widget.state.sendReport(report, locale);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.reportSent(sent.noteId ?? 0))),
      );
    } on OsmNotesException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error.statusCode == 401
                ? l10n.reportAuthExpired
                : error.rateLimited
                ? l10n.reportRateLimited
                : l10n.reportSendFailed,
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _open(String url) async {
    final uri = widget.state.services.osm.safeNoteUri(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final reports = widget.state.reports;
    if (reports == null) return const SizedBox.shrink();
    // Die Meldung ändert sich auch von außen (Liste, Wiederholen): die Zeile
    // hört deshalb auf den Bestand, nicht nur auf ihren eigenen Zustand.
    return AnimatedBuilder(
      animation: reports,
      builder: (context, _) => _buildRow(context),
    );
  }

  Widget _buildRow(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final report = widget.state.reportFor(
      osmRef: widget.osmRef,
      placeId: widget.placeId,
    );

    if (report == null) return const SizedBox.shrink();

    final date = DateFormat.yMd(Localizations.localeOf(context).toString())
        .format(report.createdAt.toLocal());
    final canOpen = report.noteUrl != null;
    final canRetry = report.state == PoiReportState.failed;

    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: canOpen
            ? () => _open(report.noteUrl!)
            : (canRetry ? () => _retry(report) : null),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(
                canRetry ? Icons.error_outline : Icons.flag_outlined,
                size: 18,
                color: canRetry
                    ? theme.colorScheme.error
                    : theme.colorScheme.onSurfaceVariant,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.reportsReportedOn(date),
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      '${poiReportKindLabel(l10n, report.kind)} · '
                      '${poiReportStatusLabel(l10n, report.state)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: canRetry
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (report.lastComment != null)
                      Text(
                        l10n.reportsLastComment(report.lastComment!),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (_sending)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else if (canRetry)
                IconButton(
                  tooltip: l10n.reportsSend,
                  onPressed: () => _retry(report),
                  icon: const Icon(Icons.refresh, size: 18),
                )
              else if (canOpen)
                IconButton(
                  tooltip: l10n.reportsOpen,
                  onPressed: () => _open(report.noteUrl!),
                  icon: const Icon(Icons.open_in_new, size: 18),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

