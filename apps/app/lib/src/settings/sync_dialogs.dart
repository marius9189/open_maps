import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../sync/sync_controller.dart';

/// Fragt je Konflikt, welche Fassung gilt. `null` heißt: abbrechen, es wird
/// nichts geschrieben.
Future<SyncAnswers?> showSyncConflictDialog(
  BuildContext context, {
  required List<SyncConflict> conflicts,
}) {
  return showDialog<SyncAnswers>(
    context: context,
    builder: (_) => _SyncConflictDialog(conflicts: conflicts),
  );
}

class _SyncConflictDialog extends StatefulWidget {
  const _SyncConflictDialog({required this.conflicts});

  final List<SyncConflict> conflicts;

  @override
  State<_SyncConflictDialog> createState() => _SyncConflictDialogState();
}

class _SyncConflictDialogState extends State<_SyncConflictDialog> {
  late final Map<String, SyncChoice> _choices = {
    for (final conflict in widget.conflicts)
      conflict.key:
          conflict.localIsNewer ? SyncChoice.local : SyncChoice.remote,
  };

  void _applyNewest() {
    setState(() {
      for (final conflict in widget.conflicts) {
        _choices[conflict.key] =
            conflict.localIsNewer ? SyncChoice.local : SyncChoice.remote;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);

    return AlertDialog(
      constraints: const BoxConstraints(maxWidth: 640),
      title: Text(l10n.syncConflictTitle),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.conflicts.isNotEmpty) ...[
                Text(
                  l10n.syncConflictIntro(widget.conflicts.length),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _applyNewest,
                    icon: const Icon(Icons.schedule, size: 16),
                    label: Text(l10n.syncConflictNewest),
                  ),
                ),
                const SizedBox(height: 8),
                for (final conflict in widget.conflicts) ...[
                  _ConflictTile(
                    conflict: conflict,
                    choice: _choices[conflict.key]!,
                    onChanged: (choice) => setState(
                      () => _choices[conflict.key] = choice,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(
            context,
            SyncAnswers(fields: Map.of(_choices)),
          ),
          child: Text(l10n.syncConflictApply),
        ),
      ],
    );
  }
}

class _ConflictTile extends StatelessWidget {
  const _ConflictTile({
    required this.conflict,
    required this.choice,
    required this.onChanged,
  });

  final SyncConflict conflict;
  final SyncChoice choice;
  final ValueChanged<SyncChoice> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final whole = conflict.field.isEmpty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            whole
                ? conflict.title
                : '${conflict.title} · ${fieldLabel(l10n, conflict.field)}',
            style: theme.textTheme.titleSmall,
          ),
          if (whole)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.syncConflictNoBase,
                style: theme.textTheme.bodySmall,
              ),
            ),
          const SizedBox(height: 4),
          RadioGroup<SyncChoice>(
            groupValue: choice,
            onChanged: (value) {
              if (value != null) onChanged(value);
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                RadioListTile<SyncChoice>(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: SyncChoice.local,
                  title: Text(l10n.syncConflictLocal),
                  subtitle: Text(
                    whole
                        ? _time(context, conflict.localTime)
                        : '${_valueText(context, conflict.localValue)}\n'
                            '${_time(context, conflict.localTime)}',
                  ),
                ),
                RadioListTile<SyncChoice>(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: SyncChoice.remote,
                  title: Text(l10n.syncConflictServer),
                  subtitle: Text(
                    whole
                        ? _time(context, conflict.remoteTime)
                        : '${_valueText(context, conflict.remoteValue)}\n'
                            '${_time(context, conflict.remoteTime)}',
                  ),
                ),
                RadioListTile<SyncChoice>(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  value: SyncChoice.keepBoth,
                  title: Text(l10n.syncConflictKeepBoth),
                  subtitle: Text(l10n.syncConflictKeepBothHint),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String fieldLabel(AppLocalizations l10n, String key) => switch (key) {
      'name' => l10n.syncFieldName,
      'note' => l10n.syncFieldNote,
      'myRating' => l10n.syncFieldRating,
      'visited' => l10n.syncFieldVisited,
      'listId' => l10n.syncFieldList,
      'category' => l10n.syncFieldCategory,
      'address' => l10n.syncFieldAddress,
      'website' => l10n.syncFieldWebsite,
      'phone' => l10n.syncFieldPhone,
      'openingHours' => l10n.syncFieldHours,
      'images' => l10n.syncFieldImages,
      'tags' => l10n.syncFieldTags,
      'hiddenOnMap' => l10n.syncFieldHidden,
      'sort' => l10n.syncFieldSort,
      _ => key,
    };

String _valueText(BuildContext context, Object? value) {
  final l10n = AppLocalizations.of(context);
  if (value == null) return l10n.syncConflictNothing;
  if (value is bool) return value ? '✓' : '—';
  if (value is List) {
    return value.isEmpty
        ? l10n.syncConflictNothing
        : value.length == 1
            ? '${value.single}'
            : '${value.length} ×';
  }
  if (value is Map) {
    final text = jsonEncode(value);
    return text.length > 160 ? '${text.substring(0, 160)}…' : text;
  }
  final text = '$value';
  return text.length > 240 ? '${text.substring(0, 240)}…' : text;
}

String _time(BuildContext context, DateTime? at) {
  if (at == null) return '';
  final local = at.toLocal();
  final material = MaterialLocalizations.of(context);
  return '${material.formatShortDate(local)} '
      '${material.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
