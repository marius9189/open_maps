import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../reviews/passphrase_dialog.dart';
import '../reviews/review_identity_store.dart';
import '../storage/backup_files.dart';
import '../sync/sync_config.dart';
import '../sync/sync_controller.dart';
import 'sync_dialogs.dart';

/// Einstellungen → App → Daten → Synchronisation.
///
/// Zugangsdaten liegen nur in der lokalen Ablage. Die Sync-Passphrase steht
/// nirgends; sie wird beim ersten Abgleich erfragt und bleibt für die Sitzung
/// im Speicher.
class SyncPage extends StatefulWidget {
  const SyncPage({
    super.key,
    required this.sync,
    required this.identity,
    required this.files,
  });

  final SyncController sync;
  final ReviewIdentityStore identity;
  final BackupFiles files;

  @override
  State<SyncPage> createState() => _SyncPageState();
}

class _SyncPageState extends State<SyncPage> {
  late final TextEditingController _url;
  late final TextEditingController _user;
  late final TextEditingController _password;

  late bool _includeIdentity;
  late bool _auto;
  bool _busy = false;
  String? _message;
  String? _error;

  SyncController get _sync => widget.sync;

  @override
  void initState() {
    super.initState();
    final config = _sync.config;
    _url = TextEditingController(text: config.url);
    _user = TextEditingController(text: config.username);
    _password = TextEditingController(text: config.password);
    _includeIdentity = config.includeIdentity;
    _auto = config.autoSync;
    _sync.addListener(_onSyncChanged);
  }

  @override
  void dispose() {
    _sync.removeListener(_onSyncChanged);
    _url.dispose();
    _user.dispose();
    _password.dispose();
    super.dispose();
  }

  void _onSyncChanged() {
    if (!mounted) return;
    setState(() {
      // Ein Konflikt kann „ID ausschließen“ gewählt haben; der Schalter zieht
      // dann nach.
      if (_sync.config.includeIdentity != _includeIdentity) {
        _includeIdentity = _sync.config.includeIdentity;
      }
      if (_sync.config.autoSync != _auto) _auto = _sync.config.autoSync;
    });
  }

  SyncConfig _currentConfig() => SyncConfig(
        url: _url.text.trim(),
        username: _user.text.trim(),
        password: _password.text,
        includeIdentity: _includeIdentity,
        autoSync: _auto,
      );

  /// Speichert die Felder. [validate] ist nur beim ausdrücklichen Speichern
  /// und beim Abgleich an: ein Schalter soll nicht meckern, solange die
  /// Adresse noch halb getippt ist. Eine Ordner-Adresse wird nach einer
  /// Rückfrage um den Dateinamen ergänzt.
  Future<bool> _persist({required bool validate}) async {
    var config = _currentConfig();
    if (validate) {
      final problem = SyncConfig.validateUrl(config.url);
      if (problem != null) {
        setState(() {
          _error = problem;
          _message = null;
        });
        return false;
      }
      if (config.username.isEmpty || config.password.isEmpty) {
        setState(() {
          _error = AppLocalizations.of(context).syncCredentialsMissing;
          _message = null;
        });
        return false;
      }
      if (SyncConfig.looksLikeFolder(config.url)) {
        final fileUrl = SyncConfig.fileUrlFor(config.url);
        if (!await _confirmFileInFolder(fileUrl)) return false;
        if (!mounted) return false;
        _url.text = fileUrl;
        config = _currentConfig();
      }
    }
    await _sync.saveConfig(config);
    return true;
  }

  Future<bool> _confirmFileInFolder(String fileUrl) async {
    final l10n = AppLocalizations.of(context);
    final answer = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.syncFolderTitle),
        content: Text(
          l10n.syncFolderBody(SyncConfig.defaultFileName, fileUrl),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.syncFolderConfirm),
          ),
        ],
      ),
    );
    return answer == true;
  }

  Future<void> _save() async {
    if (!await _persist(validate: true)) return;
    if (!mounted) return;
    setState(() {
      _error = null;
      _message = AppLocalizations.of(context).syncSaved;
    });
  }

  Future<void> _check() async {
    if (!await _persist(validate: true)) return;
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = null;
    });
    try {
      final result = await _sync.check();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context);
      setState(() {
        _message = result == SyncCheck.found
            ? l10n.syncCheckFound
            : l10n.syncCheckEmpty;
      });
    } on SyncException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _run() async {
    if (!await _persist(validate: true)) return;
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);

    if (!_sync.hasPassphrase) {
      final entered = await askPassphrase(
        context,
        title: l10n.syncPassphraseTitle,
        body: l10n.syncPassphraseBody(IdentityVault.minPassphraseLength),
        create: false,
        label: l10n.syncPassphraseLabel,
      );
      if (entered == null) return;
      _sync.rememberPassphrase(entered);
    }
    if (!mounted) return;
    setState(() {
      _busy = true;
      _error = null;
      _message = l10n.syncBusy;
    });

    try {
      final outcome = await _sync.run(
        conflictCopySuffix: l10n.syncCopySuffix,
        resolve: (conflicts, identity) => showSyncConflictDialog(
          context,
          conflicts: conflicts,
          identity: identity,
          backup: widget.identity.hasIdentity
              ? () async {
                  try {
                    await widget.identity.writeBackup(widget.files);
                    return true;
                  } catch (_) {
                    return false;
                  }
                }
              : null,
        ),
      );
      if (!mounted) return;
      setState(() {
        _message = outcome == null ? l10n.syncCanceled : _summary(l10n, outcome);
      });
    } on SyncException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _message = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = l10n.syncFailed('$error');
        _message = null;
      });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _summary(AppLocalizations l10n, SyncOutcome outcome) {
    final lines = <String>[
      l10n.syncResultPlaces(outcome.placesAdded, outcome.placesUpdated),
      if (outcome.listsAdded > 0 || outcome.listsUpdated > 0)
        l10n.syncResultLists(outcome.listsAdded, outcome.listsUpdated),
      if (outcome.reportsAdded > 0 || outcome.reportsUpdated > 0)
        l10n.syncResultReports(outcome.reportsAdded, outcome.reportsUpdated),
      if (outcome.fieldsMerged > 0)
        l10n.syncResultFields(outcome.fieldsMerged),
      if (outcome.conflictsCopied > 0)
        l10n.syncResultCopies(outcome.conflictsCopied),
      if (outcome.settingsConflicts.isNotEmpty)
        l10n.syncResultSettings(outcome.settingsConflicts.join(', ')),
      if (outcome.identityFromServer) l10n.syncResultIdentityFrom,
      if (outcome.identityToServer) l10n.syncResultIdentityTo,
      if (outcome.identityExcluded) l10n.syncResultIdentityOff,
    ];
    return lines.join('\n');
  }

  Future<void> _forget() async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.syncForgetTitle),
        content: Text(l10n.syncForgetBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.syncForget),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _sync.clearConfig();
    if (!mounted) return;
    setState(() {
      _url.text = '';
      _user.text = '';
      _password.text = '';
      _includeIdentity = true;
      _auto = false;
      _message = null;
      _error = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final fieldsEnabled = !_busy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.syncExplain, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        TextField(
          controller: _url,
          enabled: fieldsEnabled,
          keyboardType: TextInputType.url,
          autocorrect: false,
          enableSuggestions: false,
          decoration: InputDecoration(
            labelText: l10n.syncUrlLabel,
            hintText: l10n.syncUrlHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _user,
          enabled: fieldsEnabled,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: const [AutofillHints.username],
          decoration: InputDecoration(
            labelText: l10n.syncUsernameLabel,
            helperText: l10n.syncUsernameHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _password,
          enabled: fieldsEnabled,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          autofillHints: const [AutofillHints.password],
          decoration: InputDecoration(
            labelText: l10n.syncPasswordLabel,
            hintText: l10n.syncPasswordHint,
            border: const OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 4),
        Text(l10n.syncPasswordHint, style: theme.textTheme.bodySmall),
        const Divider(height: 28),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _includeIdentity,
          onChanged: _busy
              ? null
              : (value) async {
                  setState(() => _includeIdentity = value);
                  await _persist(validate: false);
                },
          title: Text(l10n.syncIncludeIdentity),
          subtitle: Text(l10n.syncIncludeIdentityHint),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          value: _auto,
          onChanged: _busy
              ? null
              : (value) async {
                  setState(() => _auto = value);
                  await _persist(validate: false);
                },
          title: Text(l10n.syncAuto),
          subtitle: Text(l10n.syncAutoHint),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              onPressed: _busy ? null : _run,
              icon: const Icon(Icons.sync, size: 18),
              label: Text(l10n.syncNow),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _save,
              icon: const Icon(Icons.save_outlined, size: 18),
              label: Text(l10n.syncSave),
            ),
            OutlinedButton.icon(
              onPressed: _busy ? null : _check,
              icon: const Icon(Icons.lan_outlined, size: 18),
              label: Text(l10n.syncCheck),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: _busy ? null : _forget,
            icon: const Icon(Icons.delete_outline, size: 18),
            label: Text(l10n.syncForget),
          ),
        ),
        const Divider(height: 28),
        if (_busy) ...[
          const LinearProgressIndicator(),
          const SizedBox(height: 12),
        ],
        if (_error != null) ...[
          Text(
            _error!,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.error),
          ),
          const SizedBox(height: 8),
        ] else if (_message != null) ...[
          Text(
            _message!,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.primary),
          ),
          const SizedBox(height: 8),
        ],
        if (_sync.pendingConflicts > 0 && _error == null) ...[
          Text(
            l10n.syncPending(_sync.pendingConflicts),
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.error),
          ),
          const SizedBox(height: 8),
        ],
        Text(
          _sync.lastSyncAt == null
              ? l10n.syncNever
              : l10n.syncLast(_formatTime(context, _sync.lastSyncAt!)),
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

String _formatTime(BuildContext context, DateTime at) {
  final local = at.toLocal();
  final material = MaterialLocalizations.of(context);
  return '${material.formatShortDate(local)} '
      '${material.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
