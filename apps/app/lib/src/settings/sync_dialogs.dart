import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../sync/sync_controller.dart';

/// Fragt je Konflikt, welche Fassung gilt, und bei zwei verschiedenen
/// Mangrove-IDs, welche bleibt. `null` heißt: abbrechen, es wird nichts
/// geschrieben.
Future<SyncAnswers?> showSyncConflictDialog(
  BuildContext context, {
  required List<SyncConflict> conflicts,
  SyncIdentityConflict? identity,
  Future<bool> Function()? backup,
}) {
  return showDialog<SyncAnswers>(
    context: context,
    builder: (_) => _SyncConflictDialog(
      conflicts: conflicts,
      identity: identity,
      backup: backup,
    ),
  );
}

class _SyncConflictDialog extends StatefulWidget {
  const _SyncConflictDialog({
    required this.conflicts,
    this.identity,
    this.backup,
  });

  final List<SyncConflict> conflicts;
  final SyncIdentityConflict? identity;
  final Future<bool> Function()? backup;

  @override
  State<_SyncConflictDialog> createState() => _SyncConflictDialogState();
}

class _SyncConflictDialogState extends State<_SyncConflictDialog> {
  late final Map<String, SyncChoice> _choices = {
    for (final conflict in widget.conflicts)
      conflict.key:
          conflict.localIsNewer ? SyncChoice.local : SyncChoice.remote,
  };
  late SyncIdentityChoice _identityChoice = SyncIdentityChoice.useRemote;
  bool _backedUp = false;
  bool _backingUp = false;
  String? _backupProblem;

  Future<void> _backup() async {
    final backup = widget.backup;
    if (backup == null) return;
    setState(() {
      _backingUp = true;
      _backupProblem = null;
    });
    final ok = await backup();
    if (!mounted) return;
    setState(() {
      _backingUp = false;
      _backedUp = ok;
      if (!ok) _backupProblem = AppLocalizations.of(context).syncBackupFailed;
    });
  }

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
    final identity = widget.identity;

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
              if (identity != null) ...[
                _IdentityChoice(
                  identity: identity,
                  choice: _identityChoice,
                  onChanged: (choice) =>
                      setState(() => _identityChoice = choice),
                  backedUp: _backedUp,
                  backingUp: _backingUp,
                  backupProblem: _backupProblem,
                  onBackup: widget.backup == null ? null : _backup,
                ),
                const Divider(height: 32),
              ],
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
            SyncAnswers(
              fields: Map.of(_choices),
              identity: identity == null ? null : _identityChoice,
            ),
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

class _IdentityChoice extends StatelessWidget {
  const _IdentityChoice({
    required this.identity,
    required this.choice,
    required this.onChanged,
    required this.backedUp,
    required this.backingUp,
    required this.backupProblem,
    required this.onBackup,
  });

  final SyncIdentityConflict identity;
  final SyncIdentityChoice choice;
  final ValueChanged<SyncIdentityChoice> onChanged;
  final bool backedUp;
  final bool backingUp;
  final String? backupProblem;
  final VoidCallback? onBackup;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.syncIdentityTitle, style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          l10n.syncIdentityBody(
            identity.localFingerprint,
            identity.remoteFingerprint,
          ),
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: onBackup == null || backingUp ? null : onBackup,
              icon: const Icon(Icons.save_alt_outlined, size: 18),
              label: Text(l10n.syncIdentityBackup),
            ),
            if (backingUp)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else if (backedUp)
              Text(l10n.syncIdentityBackedUp,
                  style: theme.textTheme.bodySmall),
          ],
        ),
        if (backupProblem != null)
          Text(
            backupProblem!,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.error),
          ),
        RadioGroup<SyncIdentityChoice>(
          groupValue: choice,
          onChanged: (value) {
            if (value != null) onChanged(value);
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              RadioListTile<SyncIdentityChoice>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: SyncIdentityChoice.useRemote,
                title: Text(l10n.syncIdentityUseRemote),
                subtitle: Text(l10n.syncIdentityUseRemoteHint),
              ),
              if (choice == SyncIdentityChoice.useRemote && !backedUp)
                Padding(
                  padding: const EdgeInsets.only(left: 16, bottom: 4),
                  child: Text(
                    l10n.syncIdentityWarning,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.error),
                  ),
                ),
              RadioListTile<SyncIdentityChoice>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: SyncIdentityChoice.useLocal,
                title: Text(l10n.syncIdentityUseLocal),
                subtitle: Text(l10n.syncIdentityUseLocalHint),
              ),
              RadioListTile<SyncIdentityChoice>(
                contentPadding: EdgeInsets.zero,
                dense: true,
                value: SyncIdentityChoice.exclude,
                title: Text(l10n.syncIdentityExclude),
                subtitle: Text(l10n.syncIdentityExcludeHint),
              ),
            ],
          ),
        ),
      ],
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
