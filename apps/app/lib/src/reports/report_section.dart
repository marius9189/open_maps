import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import 'osm_note_url.dart';
import 'osm_notes.dart';
import 'report_labels.dart';
import 'report_sheet.dart';

/// Zeile im Ortsblatt: was gemeldet wurde und wie es bei OSM steht.
///
/// Ohne Meldung führt ein Knopf in den Melde-Ablauf; mit Meldung bleibt der
/// Weg zur Notiz dauerhaft sichtbar. Eine fehlgeschlagene Meldung lässt sich
/// hier erneut senden – ohne Zeitgeber, ausdrücklich.
class PoiReportSection extends StatefulWidget {
  const PoiReportSection({
    super.key,
    required this.state,
    required this.title,
    required this.point,
    this.osmRef,
    this.placeId,
    this.categoryId,
    this.newPlace = false,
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
    final uri = osmNoteUri(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  void _compose() {
    showReportSheet(
      context: context,
      state: widget.state,
      title: widget.title,
      point: widget.point,
      osmRef: widget.osmRef,
      placeId: widget.placeId,
      categoryId: widget.categoryId,
      newPlace: widget.newPlace,
    );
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

    if (report == null) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: _compose,
          icon: const Icon(Icons.flag_outlined, size: 18),
          label: Text(
            widget.newPlace ? l10n.poiReportNewPlace : l10n.poiReportAction,
          ),
        ),
      );
    }

    final date = DateFormat.yMd(
      Localizations.localeOf(context).toString(),
    ).format(report.createdAt.toLocal());
    final canOpen = report.noteUrl != null;
    final canRetry = report.state == PoiReportState.failed;

    return Padding(
      padding: const EdgeInsets.only(top: 8),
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
