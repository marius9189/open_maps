import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_maps_core/open_maps_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import 'osm_notes.dart';
import 'report_labels.dart';

/// „Meine OSM-Meldungen" in den Einstellungen: der Ausgang, der OSM-Stand und der
/// Schalter, ob ein gemeldeter Ort auf Karte und Suche erscheint.
class ReportsPage extends StatefulWidget {
  const ReportsPage({super.key, required this.state});

  final AppState state;

  @override
  State<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends State<ReportsPage> {
  bool _checking = false;
  String? _message;
  final Set<String> _sending = {};

  @override
  void initState() {
    super.initState();
    // Beim Öffnen einmal den Stand holen; kein Hintergrundabruf.
    WidgetsBinding.instance.addPostFrameCallback((_) => _refresh());
  }

  Future<void> _refresh({bool force = false}) async {
    final reports = widget.state.reports;
    if (reports == null || _checking) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _checking = true;
      _message = null;
    });
    final changed = await reports.refreshOpen(force: force);
    if (!mounted) return;
    setState(() {
      _checking = false;
      _message = l10n.reportsRefreshDone(changed);
    });
  }

  Future<void> _send(PoiReport report) async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    setState(() => _sending.add(report.id));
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
      if (mounted) setState(() => _sending.remove(report.id));
    }
  }

  Future<void> _open(String url) async {
    final uri = widget.state.services.osm.safeNoteUri(url);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final reports = widget.state.reports;
    if (reports == null) return const SizedBox.shrink();

    final all = reports.all;
    final date = DateFormat.yMd(Localizations.localeOf(context).toString());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.settingsReportsHint,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 8),
            TextButton.icon(
              onPressed: _checking ? null : () => _refresh(force: true),
              icon: _checking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh, size: 18),
              label: Text(l10n.reportsRefresh),
            ),
          ],
        ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              _message!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        if (all.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(l10n.reportsEmpty),
          ),
        for (final report in all)
          _ReportRow(
            report: report,
            place: report.placeId == null
                ? null
                : widget.state.byId(report.placeId!),
            date: date.format(report.createdAt.toLocal()),
            sending: _sending.contains(report.id),
            onSend: () => _send(report),
            onOpen: report.noteUrl == null
                ? null
                : () => _open(report.noteUrl!),
            onHiddenChanged: (visible) async {
              final place = report.placeId == null
                  ? null
                  : widget.state.byId(report.placeId!);
              if (place == null) return;
              // Der Schalter sagt „sichtbar"; gespeichert wird das Gegenteil.
              await widget.state.setHiddenOnMap(place, !visible);
              if (!mounted) return;
              setState(() {});
              // Ohne Text wüsste man auf einem Touch-Gerät nicht, was der
              // Schalter gerade getan hat.
              final l10n = AppLocalizations.of(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    visible
                        ? l10n.placeShownOnMapToast(place.name)
                        : l10n.placeHiddenOnMapToast(place.name),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}

class _ReportRow extends StatelessWidget {
  const _ReportRow({
    required this.report,
    required this.place,
    required this.date,
    required this.sending,
    required this.onSend,
    required this.onOpen,
    required this.onHiddenChanged,
  });

  final PoiReport report;
  final Place? place;
  final String date;
  final bool sending;
  final VoidCallback onSend;
  final VoidCallback? onOpen;

  /// Bekommt den neuen Wert des Schalters: `true` heißt sichtbar.
  final ValueChanged<bool> onHiddenChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final canSend = report.state == PoiReportState.draft ||
        report.state == PoiReportState.failed;

    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: place == null
          ? const Icon(Icons.flag_outlined)
          : Tooltip(
              message: place!.hiddenOnMap
                  ? l10n.placeShowOnMap
                  : l10n.placeHideOnMap,
              child: Switch(
                value: !place!.hiddenOnMap,
                onChanged: onHiddenChanged,
              ),
            ),
      title: Text(
        '${poiReportKindLabel(l10n, report.kind)} · ${report.title}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$date · ${poiReportStatusLabel(l10n, report.state)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: report.state == PoiReportState.failed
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
      trailing: sending
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canSend)
                  IconButton(
                    tooltip: l10n.reportsSend,
                    onPressed: onSend,
                    icon: const Icon(Icons.send_outlined, size: 18),
                  ),
                if (onOpen != null)
                  IconButton(
                    tooltip: l10n.reportsOpen,
                    onPressed: onOpen,
                    icon: const Icon(Icons.open_in_new, size: 18),
                  ),
              ],
            ),
    );
  }
}
