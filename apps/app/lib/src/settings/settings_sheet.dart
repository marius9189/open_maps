import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../reviews/mangrove_reviews.dart';
import '../reviews/passphrase_dialog.dart';
import '../reviews/published_review_store.dart';
import '../reviews/review_identity_store.dart';
import '../storage/backup_files.dart';

/// Einstellungen der App. Heute steht hier der Signaturschlüssel, mit dem
/// Bewertungen bei Mangrove veröffentlicht werden (anlegen, sichern,
/// wiederherstellen, sperren), der Nickname und die Lizenzhinweise.
Future<void> showSettings({
  required BuildContext context,
  required ReviewIdentityStore identity,
  PublishedReviewStore? published,
  OwnReviewSource? source,
  Locale? locale,
  ValueChanged<Locale?>? onLocaleChanged,
  bool wikiNearby = true,
  ValueChanged<bool>? onWikiNearbyChanged,
  bool wikiNameSearch = true,
  ValueChanged<bool>? onWikiNameSearchChanged,
  BackupFiles files = const BrowserBackupFiles(),
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _SettingsSheet(
      identity: identity,
      published: published,
      source: source,
      locale: locale,
      onLocaleChanged: onLocaleChanged,
      wikiNearby: wikiNearby,
      onWikiNearbyChanged: onWikiNearbyChanged,
      wikiNameSearch: wikiNameSearch,
      onWikiNameSearchChanged: onWikiNameSearchChanged,
      files: files,
    ),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.identity,
    required this.files,
    this.published,
    this.source,
    this.locale,
    this.onLocaleChanged,
    this.wikiNearby = true,
    this.onWikiNearbyChanged,
    this.wikiNameSearch = true,
    this.onWikiNameSearchChanged,
  });

  final ReviewIdentityStore identity;
  final BackupFiles files;

  /// Zum Abrufen der eigenen Bewertungen; fehlt eines davon, gibt es den
  /// Knopf nicht.
  final PublishedReviewStore? published;
  final OwnReviewSource? source;

  /// Sprache der Oberfläche; ohne Rückruf gibt es den Abschnitt nicht.
  final Locale? locale;
  final ValueChanged<Locale?>? onLocaleChanged;

  /// Ob der Wikipedia-Abschnitt erscheint; ohne Rückruf gibt es den Schalter
  /// nicht.
  final bool wikiNearby;
  final ValueChanged<bool>? onWikiNearbyChanged;

  /// Ob der Abschnitt per Namenssuche nach Ketten sucht.
  final bool wikiNameSearch;
  final ValueChanged<bool>? onWikiNameSearchChanged;

  @override
  State<_SettingsSheet> createState() => _SettingsSheetState();
}

class _SettingsSheetState extends State<_SettingsSheet> {
  String? _message;
  String? _error;
  late final TextEditingController _nickname;
  bool _picking = false;
  bool _syncing = false;
  Completer<void>? _pickCancel;

  /// Eigene Kopie: die Sprache wechselt sofort, das Blatt hält aber den Wert
  /// vom Öffnen.
  Locale? _locale;

  /// Eigene Kopie des Wikipedia-Schalters, aus demselben Grund.
  late bool _wikiNearby;
  late bool _wikiNameSearch;

  ReviewIdentityStore get _identity => widget.identity;

  @override
  void initState() {
    super.initState();
    _nickname = TextEditingController(text: _identity.nickname ?? '');
    _locale = widget.locale;
    _wikiNearby = widget.wikiNearby;
    _wikiNameSearch = widget.wikiNameSearch;
  }

  @override
  void dispose() {
    _pickCancel = null;
    _nickname.dispose();
    super.dispose();
  }

  Future<void> _saveNickname() async {
    final l10n = AppLocalizations.of(context);
    await _identity.setNickname(_nickname.text);
    if (!mounted) return;
    setState(() {
      _nickname.text = _identity.nickname ?? '';
      _error = null;
      _message = l10n.nicknameSaved;
    });
  }

  /// Systemsprache und die beiden gepflegten Sprachen.
  static const _languageChoices = <Locale?>[null, Locale('de'), Locale('en')];

  /// Der Eigenname bleibt unübersetzt, die Systemsprache nicht.
  String _languageLabel(AppLocalizations l10n, Locale? locale) {
    if (locale == null) return l10n.languageSystem;
    return switch (locale.languageCode) {
      'de' => 'Deutsch',
      'en' => 'English',
      _ => locale.languageCode,
    };
  }

  /// Die eigenen Bewertungen von Mangrove holen: was dort mit dem eigenen
  /// Schlüssel unterschrieben steht, auch von anderen Geräten. Nur die Kennung
  /// wird gebraucht, nicht die Passphrase.
  Future<void> _sync() async {
    final l10n = AppLocalizations.of(context);
    final kid = _identity.kid;
    final published = widget.published;
    final source = widget.source;
    if (kid == null || published == null || source == null) return;

    setState(() {
      _syncing = true;
      _error = null;
      _message = null;
    });
    try {
      final reviews = await source.byKey(kid);
      final deletions = await source.deletionsByKey(kid);
      final touched = await published.syncFrom(
        reviews: reviews,
        deletions: deletions,
      );
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _message = touched == 0
            ? l10n.syncReviewsEmpty
            : l10n.syncReviewsDone(touched);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _error = l10n.syncReviewsFailed('$error');
      });
    }
  }

  Future<void> _create() async {
    final l10n = AppLocalizations.of(context);
    final passphrase = await askPassphrase(
      context,
      title: l10n.keyCreate,
      body: l10n.keyBodyCreate(IdentityVault.minPassphraseLength),
      create: true,
    );
    if (passphrase == null) return;
    try {
      await _identity.create(passphrase);
      if (!mounted) return;
      setState(() {
        _error = null;
        _message = l10n.keyCreated;
      });
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    }
  }

  /// Gibt zurück, ob eine Sicherungsdatei entstanden ist.
  Future<bool> _backup() async {
    final l10n = AppLocalizations.of(context);
    try {
      await _identity.writeBackup(widget.files);
      if (!mounted) return true;
      setState(() {
        _error = null;
        _message = l10n.backupSaved;
      });
      return true;
    } on VaultException catch (error) {
      if (!mounted) return false;
      setState(() => _error = error.message);
      return false;
    } catch (error) {
      if (!mounted) return false;
      setState(() => _error = l10n.backupFailed('$error'));
      return false;
    }
  }

  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);

    // Vor der Arbeit fragen: ein Ersatz lässt sich nicht zurücknehmen.
    if (_identity.hasIdentity && !await _confirmReplace()) return;
    if (!mounted) return;

    final cancel = Completer<void>();
    setState(() {
      _picking = true;
      _pickCancel = cancel;
      // `_message` bleibt stehen: eine gerade bestätigte Sicherung soll nicht
      // verschwinden, nur weil die Auswahl beginnt.
      _error = null;
    });

    String? text;
    try {
      text = await Future.any<String?>([
        widget.files.pick(abort: cancel.future),
        cancel.future.then((_) => null),
      ]);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
      return;
    } finally {
      if (mounted) {
        setState(() {
          _picking = false;
          _pickCancel = null;
        });
      }
    }
    if (!mounted || text == null) return;

    final passphrase = await askPassphrase(
      context,
      title: l10n.keyRestore,
      body: l10n.keyBodyUnlock,
      create: false,
    );
    if (passphrase == null) return;
    try {
      final previousKey = _identity.fingerprint;
      await _identity.importBackup(text, passphrase, replaceExisting: true);
      // Ein anderer Schlüssel macht die gemerkten Signaturen unbrauchbar.
      if (previousKey == null || _identity.fingerprint != previousKey) {
        await widget.published?.clear();
      }
      if (!mounted) return;
      setState(() {
        _error = null;
        _message = l10n.keyRestored;
      });
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed(error.message));
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
    }
  }

  /// Warnen, das Sichern des vorhandenen Schlüssels anbieten und ausdrückliche
  /// Zustimmung zum Ersetzen verlangen.
  Future<bool> _confirmReplace() async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.keyReplaceTitle),
        content: Text(l10n.keyReplaceBody(_identity.fingerprint ?? '')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          if (widget.files.supported)
            TextButton(
              onPressed: () => Navigator.pop(context, 'backup'),
              child: Text(l10n.keyReplaceBackupFirst),
            ),
          FilledButton(
            onPressed: () => Navigator.pop(context, 'replace'),
            child: Text(l10n.keyReplaceConfirm),
          ),
        ],
      ),
    );
    if (choice == 'backup') return _backup();
    return choice == 'replace';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context);
    final identity = _identity;

    final buttons = <Widget>[
      if (!identity.hasIdentity)
        FilledButton.icon(
          onPressed: _create,
          icon: const Icon(Icons.key_outlined, size: 18),
          label: Text(l10n.keyCreate),
        ),
      if (identity.hasIdentity && widget.files.supported)
        FilledButton.icon(
          onPressed: () => _backup(),
          icon: const Icon(Icons.download_outlined, size: 18),
          label: Text(l10n.keyBackupNow),
        ),
      if (!_picking && widget.files.supported)
        OutlinedButton.icon(
          onPressed: _restore,
          icon: const Icon(Icons.upload_outlined, size: 18),
          label: Text(l10n.keyRestore),
        ),
      if (!_picking && identity.isUnlocked)
        OutlinedButton.icon(
          onPressed: () => setState(() {
            identity.lock();
            _message = l10n.keyLocked;
            _error = null;
          }),
          icon: const Icon(Icons.lock_outline, size: 18),
          label: Text(l10n.publishLock),
        ),
      if (!_picking && identity.hasIdentity && widget.source != null)
        OutlinedButton.icon(
          onPressed: _syncing ? null : _sync,
          icon: _syncing
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.sync, size: 18),
          label: Text(l10n.syncReviews),
        ),
    ];

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(l10n.settingsTitle, style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Text(l10n.keySection, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(l10n.keyExplain, style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            Text(
              !identity.hasIdentity
                  ? l10n.keyNone
                  : identity.needsBackup
                      ? l10n.keyNeedsBackup(identity.fingerprint ?? '')
                      : l10n.keyStored(identity.fingerprint ?? ''),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: identity.hasIdentity && identity.needsBackup
                    ? theme.colorScheme.error
                    : null,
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
            ] else if (_message != null) ...[
              const SizedBox(height: 8),
              Text(
                _message!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (_picking)
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      l10n.backupPicking,
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      final cancel = _pickCancel;
                      if (cancel != null && !cancel.isCompleted) {
                        cancel.complete();
                      }
                    },
                    child: Text(l10n.cancel),
                  ),
                ],
              )
            else
              Wrap(spacing: 8, runSpacing: 8, children: buttons),

            const SizedBox(height: 28),
            Text(l10n.nicknameSection, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            Text(l10n.nicknameExplain, style: theme.textTheme.bodySmall),
            const SizedBox(height: 8),
            TextField(
              controller: _nickname,
              maxLength: ReviewIdentity.maxNicknameLength,
              decoration: InputDecoration(
                labelText: l10n.nicknameLabel,
                hintText: l10n.nicknameHint,
                border: const OutlineInputBorder(),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.tonal(
                onPressed: _saveNickname,
                child: Text(l10n.save),
              ),
            ),

            if (widget.onLocaleChanged != null) ...[
              const SizedBox(height: 28),
              Text(l10n.languageSection, style: theme.textTheme.titleSmall),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  for (final choice in _languageChoices)
                    ChoiceChip(
                      label: Text(_languageLabel(l10n, choice)),
                      selected: _locale == choice,
                      onSelected: (_) {
                        setState(() => _locale = choice);
                        widget.onLocaleChanged!(choice);
                      },
                    ),
                ],
              ),
            ],

            if (widget.onWikiNearbyChanged != null) ...[
              const SizedBox(height: 28),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(l10n.wikipedia),
                subtitle: Text(l10n.wikiNearbyExplain),
                value: _wikiNearby,
                onChanged: (value) {
                  setState(() => _wikiNearby = value);
                  widget.onWikiNearbyChanged!(value);
                },
              ),
              if (_wikiNearby && widget.onWikiNameSearchChanged != null)
                SwitchListTile(
                  contentPadding: const EdgeInsets.only(left: 16),
                  title: Text(l10n.wikiNameSearch),
                  subtitle: Text(l10n.wikiNameSearchExplain),
                  value: _wikiNameSearch,
                  onChanged: (value) {
                    setState(() => _wikiNameSearch = value);
                    widget.onWikiNameSearchChanged!(value);
                  },
                ),
            ],

            const SizedBox(height: 20),
            TextButton.icon(
              onPressed: () => showLicensePage(
                context: context,
                applicationName: l10n.appTitle,
              ),
              icon: const Icon(Icons.article_outlined, size: 18),
              label: Text(l10n.licensesTitle),
            ),
          ],
        ),
      ),
    );
  }
}
