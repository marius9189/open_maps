import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../widgets/smooth_size.dart';
import 'osm_notes.dart';
import 'report_labels.dart';

/// Meldung an OpenStreetMap verfassen: Typ wählen, Angabe ergänzen, Text
/// ansehen, absenden.
///
/// Die Warnung steht bewusst über dem Knopf, nicht in einem zweiten Dialog:
/// Eine Notiz ist öffentlich und lässt sich nicht zurücknehmen.
Future<void> showReportSheet({
  required BuildContext context,
  required AppState state,
  required String title,
  required GeoPoint point,
  String? osmRef,
  String? placeId,
  String? categoryId,
  bool newPlace = false,
  String? newPlaceName,
  PoiReport? draft,
  Map<String, String> attributes = const {},
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(
      state: state,
      title: title,
      point: point,
      osmRef: osmRef,
      placeId: placeId,
      categoryId: categoryId,
      newPlace: newPlace,
      newPlaceName: newPlaceName,
      draft: draft,
      attributes: attributes,
    ),
  );
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({
    required this.state,
    required this.title,
    required this.point,
    this.osmRef,
    this.placeId,
    this.categoryId,
    this.newPlace = false,
    this.newPlaceName,
    this.draft,
    this.attributes = const {},
  });

  final AppState state;
  final String title;
  final GeoPoint point;
  final String? osmRef;
  final String? placeId;
  final String? categoryId;
  final bool newPlace;

  /// Name des neuen Ortes, wenn er nicht schon im [title] steht – etwa bei
  /// einem Vorschlag von einer Hausadresse aus. Leer heißt: selbst eingeben.
  final String? newPlaceName;
  final PoiReport? draft;

  /// Was am Ort schon steht (Adresse, Website, Telefon, Öffnungszeiten) und im
  /// Formular vorgelegt wird. Ein Entwurf schlägt sie: dort steht, was der
  /// Nutzer zuletzt getippt hat.
  final Map<String, String> attributes;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  late PoiReportKind _kind;
  late final String _id;
  late final DateTime _createdAt;
  late final TextEditingController _value;
  late final TextEditingController _message;
  late final TextEditingController _name;
  late final TextEditingController _address;
  late final TextEditingController _website;
  late final TextEditingController _phone;
  late final TextEditingController _hours;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _kind = widget.draft?.kind ??
        (widget.newPlace ? PoiReportKind.newPlace : PoiReportKind.closed);
    // Kennung und Anlagezeit bleiben über alle Tippschritte gleich; sonst
    // bekäme jeder Vorschauaufbau einen neuen Entwurf.
    _id = widget.draft?.id ?? newId();
    _createdAt = widget.draft?.createdAt ?? DateTime.now().toUtc();
    _value = TextEditingController(text: widget.draft?.newValue ?? '');
    _message = TextEditingController(text: widget.draft?.message ?? '');
    _name = TextEditingController(
      text: widget.draft?.title ?? widget.newPlaceName ?? widget.title,
    );
    final attributes = widget.draft?.attributes ?? widget.attributes;
    _address = TextEditingController(text: attributes['addr'] ?? '');
    _website = TextEditingController(text: attributes['website'] ?? '');
    _phone = TextEditingController(text: attributes['phone'] ?? '');
    _hours = TextEditingController(text: attributes['opening_hours'] ?? '');
  }

  @override
  void dispose() {
    _value.dispose();
    _message.dispose();
    _name.dispose();
    _address.dispose();
    _website.dispose();
    _phone.dispose();
    _hours.dispose();
    super.dispose();
  }

  List<PoiReportKind> get _kinds => widget.newPlace
      ? const [PoiReportKind.newPlace]
      : const [
          PoiReportKind.closed,
          PoiReportKind.moved,
          PoiReportKind.hours,
          PoiReportKind.name,
          PoiReportKind.address,
          PoiReportKind.duplicate,
          PoiReportKind.other,
        ];

  bool get _hasValue => switch (_kind) {
        PoiReportKind.moved ||
        PoiReportKind.hours ||
        PoiReportKind.name ||
        PoiReportKind.address =>
          true,
        _ => false,
      };

  PoiReport _build() {
    final newValue = _hasValue ? _value.text.trim() : null;
    final message = _message.text.trim();
    final name = widget.newPlace ? _name.text.trim() : '';
    final attributes = <String, String>{
      for (final entry in {
        'addr': _address.text.trim(),
        'website': _website.text.trim(),
        'phone': _phone.text.trim(),
        'opening_hours': _hours.text.trim(),
      }.entries)
        if (entry.value.isNotEmpty) entry.key: entry.value,
    };
    final report = PoiReport(
      id: _id,
      kind: _kind,
      title: name.isEmpty ? widget.title : name,
      point: widget.point,
      categoryId: widget.categoryId,
      osmRef: widget.osmRef,
      placeId: widget.placeId,
      newValue: newValue == null || newValue.isEmpty ? null : newValue,
      attributes: widget.newPlace && attributes.isNotEmpty ? attributes : null,
      message: message.isEmpty ? null : message,
      createdAt: _createdAt,
      updatedAt: DateTime.now().toUtc(),
    );
    return report.copyWith(
      text: OsmNoteText.build(
        report,
        locale: Localizations.localeOf(context).languageCode,
      ),
    );
  }

  Future<void> _send() async {
    final l10n = AppLocalizations.of(context);
    final locale = Localizations.localeOf(context).languageCode;
    final state = widget.state;

    if (widget.newPlace && _name.text.trim().isEmpty) {
      setState(() => _error = l10n.reportNameRequired);
      return;
    }

    final report = _build();

    if (state.reports == null) return;

    final osm = state.osm;
    if (osm != null &&
        osm.isConfigured &&
        !osm.isSignedIn &&
        state.osmAskBeforeAnonymous) {
      final answer = await _askLogin(l10n);
      if (answer == null) return;
      if (answer.neverAsk) await state.setOsmAskBeforeAnonymous(false);
      if (answer.signIn && mounted) {
        // Der Entwurf überlebt die Weiterleitung; gesendet wird erst danach
        // und wieder von Hand.
        await state.reports!.save(report);
        if (!mounted) return;
        final navigator = Navigator.of(context);
        final messenger = ScaffoldMessenger.of(context);
        navigator.pop();
        // Vor dem Absprung zeigen: `signIn` ersetzt die Seite, danach wäre der
        // Hinweis nicht mehr zu sehen.
        messenger.showSnackBar(
          SnackBar(content: Text(l10n.reportLoginThenSend)),
        );
        await osm.signIn();
        return;
      }
    }

    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final sent = await state.sendReport(report, locale);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.reportSent(sent.noteId ?? 0))),
      );
    } on OsmNotesException catch (error) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = _messageFor(l10n, error);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _sending = false;
        _error = l10n.reportSendFailed;
      });
    }
  }

  String _messageFor(AppLocalizations l10n, OsmNotesException error) {
    if (error.statusCode == 401) return l10n.reportAuthExpired;
    if (error.rateLimited) return l10n.reportRateLimited;
    return l10n.reportSendFailed;
  }

  Future<_LoginAnswer?> _askLogin(AppLocalizations l10n) async {    var neverAsk = false;
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setInner) => AlertDialog(
          title: Text(l10n.reportLoginTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.reportLoginBody),
              const SizedBox(height: 8),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: neverAsk,
                title: Text(l10n.reportNeverAsk),
                onChanged: (value) =>
                    setInner(() => neverAsk = value ?? false),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(l10n.cancel),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(l10n.reportAnonymousAction),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(l10n.reportLoginAction),
            ),
          ],
        ),
      ),
    );
    if (result == null) return null;
    return _LoginAnswer(signIn: result, neverAsk: neverAsk);
  }

  String _kindLabel(AppLocalizations l10n, PoiReportKind kind) =>
      poiReportKindLabel(l10n, kind);

  String _valueLabel(AppLocalizations l10n) => switch (_kind) {
        PoiReportKind.moved => l10n.reportValuePosition,
        PoiReportKind.hours => l10n.reportValueHours,
        PoiReportKind.name => l10n.reportValueName,
        PoiReportKind.address => l10n.reportValueAddress,
        _ => l10n.reportHintLabel,
      };

  Widget _attributeField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          isDense: true,
        ),
        onChanged: (_) => setState(() {}),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final preview = _build().text;

    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 16,
      ),
      child: SmoothSize(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Text(l10n.reportTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              widget.title,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 16),
            Text(l10n.reportIntro, style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final kind in _kinds)
                  ChoiceChip(
                    label: Text(_kindLabel(l10n, kind)),
                    selected: _kind == kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
            if (_hasValue) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _value,
                decoration: InputDecoration(
                  labelText: _valueLabel(l10n),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
              ),
            ],
            if (widget.newPlace) ...[
              const SizedBox(height: 16),
              _attributeField(_name, l10n.reportNameLabel),
              const SizedBox(height: 16),
              Text(
                l10n.reportNewPlaceDetails,
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              _attributeField(_address, l10n.reportAddressLabel),
              const SizedBox(height: 8),
              _attributeField(_website, l10n.reportWebsiteLabel),
              const SizedBox(height: 8),
              _attributeField(_phone, l10n.reportPhoneLabel),
              const SizedBox(height: 8),
              _attributeField(_hours, l10n.reportHoursLabel),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _message,
              minLines: 2,
              maxLines: 4,
              maxLength: 600,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: l10n.reportHintLabel,
                border: const OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            Text(l10n.reportPreviewTitle, style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: SelectableText(
                preview,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.reportPublicWarning,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed:
                      _sending ? null : () => Navigator.of(context).pop(),
                  child: Text(l10n.cancel),
                ),
                const Spacer(),
                FilledButton.icon(
                  onPressed: _sending ? null : _send,
                  icon: _sending
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.send_outlined, size: 18),
                  label: Text(l10n.reportSend),
                ),
              ],
            ),
          ],
        ),
        ),
      ),
    );
  }
}

class _LoginAnswer {
  const _LoginAnswer({required this.signIn, required this.neverAsk});

  final bool signIn;
  final bool neverAsk;
}
