import 'dart:async';

import 'package:flutter/material.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../reviews/mangrove_reviews.dart';
import '../reviews/passphrase_dialog.dart';
import '../reviews/published_review_store.dart';
import '../reviews/review_identity_store.dart';
import '../reports/reports_page.dart';
import '../storage/backup_files.dart';
import '../sync/sync_controller.dart';
import '../widgets/progress_dialog.dart';
import '../widgets/smooth_size.dart';
import 'services_page.dart';
import 'sync_page.dart';

/// Womit das Einstellungsblatt öffnet.
enum SettingsStart {
  overview,

  /// Direkt beim Signaturschlüssel (Mangrove-Bewertungen) – etwa aus dem
  /// Hinweis „Schlüssel anlegen oder importieren".
  mangroveKey,

  /// Direkt bei den externen Diensten. Nur der Prüfpunkt `?settings=1` nutzt
  /// das, damit sich die Adressen ohne Klickweg ansehen lassen.
  services,
}

/// Einstellungen der App. Heute steht hier der Signaturschlüssel, mit dem
/// Bewertungen bei Mangrove veröffentlicht werden (anlegen, sichern,
/// wiederherstellen, sperren), der Nickname und die Lizenzhinweise.
Future<void> showSettings({
  required BuildContext context,
  required ReviewIdentityStore identity,
  AppState? state,
  PublishedReviewStore? published,
  OwnReviewSource? source,
  Locale? locale,
  ValueChanged<Locale?>? onLocaleChanged,
  bool wikiNearby = true,
  ValueChanged<bool>? onWikiNearbyChanged,
  bool wikiNameSearch = true,
  ValueChanged<bool>? onWikiNameSearchChanged,
  BackupFiles files = const BrowserBackupFiles(),
  SyncController? sync,
  SettingsStart start = SettingsStart.overview,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _SettingsSheet(
      identity: identity,
      state: state,
      published: published,
      source: source,
      locale: locale,
      onLocaleChanged: onLocaleChanged,
      wikiNearby: wikiNearby,
      onWikiNearbyChanged: onWikiNearbyChanged,
      wikiNameSearch: wikiNameSearch,
      onWikiNameSearchChanged: onWikiNameSearchChanged,
      files: files,
      sync: sync,
      start: start,
    ),
  );
}

class _SettingsSheet extends StatefulWidget {
  const _SettingsSheet({
    required this.identity,
    required this.files,
    this.state,
    this.published,
    this.source,
    this.sync,
    this.locale,
    this.onLocaleChanged,
    this.wikiNearby = true,
    this.onWikiNearbyChanged,
    this.wikiNameSearch = true,
    this.onWikiNameSearchChanged,
    this.start = SettingsStart.overview,
  });

  final ReviewIdentityStore identity;
  final BackupFiles files;

  /// Womit das Blatt öffnet.
  final SettingsStart start;

  /// Für Datenexport und -import. Fehlt er, gibt es den Abschnitt nicht.
  final AppState? state;

  /// Zum Abrufen der eigenen Bewertungen; fehlt eines davon, gibt es den
  /// Knopf nicht.
  final PublishedReviewStore? published;
  final OwnReviewSource? source;

  /// Für den WebDAV-Abgleich. Fehlt er, gibt es den Abschnitt nicht.
  final SyncController? sync;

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
  String _pickingLabel = '';
  bool _syncing = false;
  Completer<void>? _pickCancel;

  /// Eigene Kopie: die Sprache wechselt sofort, das Blatt hält aber den Wert
  /// vom Öffnen.
  Locale? _locale;

  /// Eigene Kopie des Wikipedia-Schalters, aus demselben Grund.
  late bool _wikiNearby;
  late bool _wikiNameSearch;

  /// Eigene Kopie des OSM-Schalters.
  late bool _osmAsk;

  /// Eigene Kopie des Karten-Schalters für Bewertungspunkte.
  late bool _reviewPoints;

  /// `null` zeigt die Übersicht; sonst die gewählte Unterseite.
  _SettingsPage? _page;

  ReviewIdentityStore get _identity => widget.identity;

  @override
  void initState() {
    super.initState();
    _nickname = TextEditingController(text: _identity.nickname ?? '');
    _locale = widget.locale;
    _wikiNearby = widget.wikiNearby;
    _wikiNameSearch = widget.wikiNameSearch;
    _osmAsk = widget.state?.osmAskBeforeAnonymous ?? true;
    _reviewPoints = widget.state?.showReviewPoints ?? true;
    _page = switch (widget.start) {
      SettingsStart.overview => null,
      SettingsStart.mangroveKey => _SettingsPage.mangrove,
      SettingsStart.services => _SettingsPage.services,
    };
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
    if (_identity.kid == null ||
        widget.published == null ||
        widget.source == null) {
      return;
    }

    setState(() {
      _syncing = true;
      _error = null;
      _message = null;
    });
    try {
      final touched = await _fetchOwnReviews();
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

  /// Gemeinsamer Weg für den Knopf und den Import: eigene Bewertungen holen
  /// und in [PublishedReviewStore] zusammenführen.
  Future<int> _fetchOwnReviews() async {
    final kid = _identity.kid;
    final published = widget.published;
    final source = widget.source;
    if (kid == null || published == null || source == null) {
      throw StateError('Keine Quelle für eigene Bewertungen.');
    }
    final reviews = await source.byKey(kid);
    final deletions = await source.deletionsByKey(kid);
    return published.syncFrom(reviews: reviews, deletions: deletions);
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
      await runWithProgress(
        context,
        message: l10n.progressCreatingKey,
        action: () => _identity.create(passphrase),
      );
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

    String? text;
    try {
      // `_message` bleibt stehen: eine gerade bestätigte Sicherung soll nicht
      // verschwinden, nur weil die Auswahl beginnt.
      text = await _pickFile(l10n.backupPicking);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
      return;
    }
    if (!mounted || text == null) return;

    final passphrase = await askPassphrase(
      context,
      title: l10n.keyRestore,
      body: l10n.keyBodyUnlock,
      create: false,
      label: l10n.passphraseMangrove,
    );
    if (passphrase == null) return;
    try {
      final previousKey = _identity.fingerprint;
      await runWithProgress(
        context,
        message: l10n.progressRestoringKey,
        action: () => _identity.importBackup(
          text!,
          passphrase,
          replaceExisting: true,
        ),
      );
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

  /// Datei wählen und dabei einen abbrechbaren Ladezustand zeigen – für die
  /// Schlüsselsicherung und den Datenimport derselbe Weg.
  Future<String?> _pickFile(String label) async {
    final cancel = Completer<void>();
    setState(() {
      _picking = true;
      _pickingLabel = label;
      _pickCancel = cancel;
      _error = null;
    });
    try {
      return await Future.any<String?>([
        widget.files.pick(abort: cancel.future),
        cancel.future.then((_) => null),
      ]);
    } finally {
      if (mounted) {
        setState(() {
          _picking = false;
          _pickingLabel = '';
          _pickCancel = null;
        });
      }
    }
  }

  /// Orte, Listen und Einstellungen als Datei – wahlweise offen oder hinter
  /// einer Passphrase (PBKDF2 + AES-256-GCM, wie die Schlüsselsicherung). Der
  /// Signaturschlüssel ist optional und nur mit Mangrove-Passphrase wieder zu
  /// entsperren.
  Future<void> _exportData() async {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    if (state == null) return;

    final hasIdentity = widget.identity.hasIdentity;
    final choice = await showDialog<_ExportChoice>(
      context: context,
      builder: (context) {
        var includeIdentity = hasIdentity;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            constraints: const BoxConstraints(maxWidth: 560),
            title: Text(l10n.dataExportTitle),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.dataExportExplain),
                  if (hasIdentity) ...[
                    const SizedBox(height: 8),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: includeIdentity,
                      onChanged: (value) => setDialogState(
                        () => includeIdentity = value ?? false,
                      ),
                      title: Text(l10n.dataExportIncludeIdentity),
                      subtitle: Text(l10n.dataExportIdentityNeedsPassphrase),
                    ),
                    if (!includeIdentity)
                      Text(
                        l10n.dataExportWithoutIdentity,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              OutlinedButton(
                onPressed: () => Navigator.pop(
                  context,
                  _ExportChoice(
                    encrypted: false,
                    includeIdentity: includeIdentity,
                  ),
                ),
                child: Text(l10n.dataExportPlain),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  _ExportChoice(
                    encrypted: true,
                    includeIdentity: includeIdentity,
                  ),
                ),
                child: Text(l10n.dataExportEncrypted),
              ),
            ],
          ),
        );
      },
    );
    if (choice == null) return;

    String? passphrase;
    if (choice.encrypted) {
      if (!mounted) return;
      passphrase = await askPassphrase(
        context,
        title: l10n.dataExportPassphraseTitle,
        body: l10n.dataExportPassphraseBody(IdentityVault.minPassphraseLength),
        create: true,
      );
      if (passphrase == null) return;
    }

    try {
      final document = await state.collectUserData(
        includeIdentity: choice.includeIdentity,
      );
      if (!mounted) return;
      final text = choice.encrypted
          ? await runWithProgress(
              context,
              message: l10n.progressEncryptingExport,
              action: () => UserDataFile.encode(
                document,
                passphrase: passphrase,
              ),
            )
          : UserDataFile.encode(document);
      final name = _dataFileName(encrypted: choice.encrypted);
      if (!widget.files.save(name, text)) {
        throw UserDataException(l10n.dataExportRejected);
      }
      if (!mounted) return;
      setState(() {
        _error = null;
        _message = l10n.dataExportSaved(name);
      });
    } on UserDataException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _message = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = l10n.dataExportFailed('$error');
        _message = null;
      });
    }
  }

  /// Eine Exportdatei einlesen und über die jüngere Fassung je Eintrag
  /// zusammenführen.
  Future<void> _importData() async {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    if (state == null) return;

    String? text;
    try {
      text = await _pickFile(l10n.dataPicking);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.dataImportFailed('$error'));
      return;
    }
    if (!mounted || text == null) return;

    try {
      String? passphrase;
      final encrypted = UserDataFile.isEncrypted(text);
      if (encrypted) {
        passphrase = await askPassphrase(
          context,
          title: l10n.dataImportPassphraseTitle,
          body: l10n.dataImportPassphraseBody,
          create: false,
        );
        if (passphrase == null) return;
      }
      if (!mounted) return;
      final document = encrypted
          ? await runWithProgress(
              context,
              message: l10n.progressDecryptingImport,
              action: () => UserDataFile.decode(text!, passphrase: passphrase),
            )
          : UserDataFile.decode(text);
      final preview = await state.previewUserData(document);
      if (!mounted) return;
      final choice = preview.needsConfirmation
          ? await _confirmImport(preview)
          : const _ImportChoice(includeIdentity: false);
      if (choice == null) return;
      if (!mounted) return;

      // Die Mangrove-ID wird schon jetzt geprüft, nicht erst nach dem
      // Schreiben: schlägt das Entsperren fehl oder bricht der Nutzer ab, ist
      // noch nichts importiert und der ganze Vorgang kann sauber scheitern.
      ReviewIdentity? unlocked;
      final identityInFile =
          choice.includeIdentity && document.identity != null;
      if (identityInFile) {
        final incoming = _fingerprintOfVault(document.identity!);
        final sameUnlocked = _identity.isUnlocked &&
            _identity.fingerprint != null &&
            incoming != null &&
            _identity.fingerprint == incoming;
        if (!sameUnlocked) {
          final passphrase = await askPassphrase(
            context,
            title: l10n.dataImportUnlockTitle,
            body: l10n.dataImportUnlockBody,
            create: false,
            label: l10n.passphraseMangrove,
          );
          if (passphrase == null) {
            if (!mounted) return;
            await _showImportAborted();
            return;
          }
          try {
            unlocked = await runWithProgress(
              context,
              message: l10n.progressUnlocking,
              action: () => IdentityVault.open(
                document.identity!,
                passphrase,
              ),
            );
          } on VaultException {
            if (!mounted) return;
            await _showImportAborted();
            return;
          }
        }
      }

      final result = await state.importUserData(
        document,
        importIdentity: choice.includeIdentity,
        unlockedIdentity: unlocked,
      );
      if (!mounted) return;
      setState(() {
        // Das Blatt hält eigene Kopien; sonst zeigt es nach dem Import noch
        // Sprache und Schalter von vorher.
        _locale = state.locale;
        _wikiNearby = state.wikiNearby;
        _wikiNameSearch = state.wikiNameSearch;
        _nickname.text = _identity.nickname ?? '';
        _error = null;
        final parts = <String>[
          if (result.saved > 0) l10n.dataImportDone(result.saved, result.kept),
          if (preview.settingsChange) l10n.dataImportSettingsChange,
          if (preview.osmSignOut) l10n.dataImportOsmSignOut,
          if (result.identityInstalled) l10n.dataImportKeyInstalled,
        ];
        _message = parts.isEmpty ? l10n.dataImportNothing : parts.join('\n');
      });
      if (identityInFile) {
        await _finishIdentityImport();
      }
    } on UserDataException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.dataImportFailed('$error'));
    }
  }

  static String _dataFileName({required bool encrypted}) {
    final day = DateTime.now().toUtc().toIso8601String().split('T').first;
    return encrypted
        ? 'open-maps-data-$day.enc.json'
        : 'open-maps-data-$day.json';
  }

  /// Nach dem Import der Mangrove-ID: sofort die eigenen Bewertungen holen.
  /// Entsperrt wurde davor, damit ein Fehlschlag den Import nicht halb
  /// ausführt.
  Future<void> _finishIdentityImport() async {
    final l10n = AppLocalizations.of(context);
    if (widget.source == null ||
        widget.published == null ||
        _identity.kid == null ||
        !_identity.isUnlocked) {
      return;
    }

    try {
      final touched = await runWithProgress(
        context,
        message: l10n.progressFetchingReviews,
        action: _fetchOwnReviews,
      );
      if (!mounted) return;
      setState(() {
        _appendMessage(
          touched == 0 ? l10n.syncReviewsEmpty : l10n.syncReviewsDone(touched),
        );
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.syncReviewsFailed('$error'));
    }
  }

  /// Der Nutzer hat die Mangrove-Passphrase abgebrochen oder falsch eingegeben.
  /// Dann wurde noch nichts geschrieben; der Hinweis sagt das und nennt die
  /// beiden Auswege.
  Future<void> _showImportAborted() async {
    final l10n = AppLocalizations.of(context);
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: Text(l10n.dataImportAbortedTitle),
        content: Text(l10n.dataImportAbortedBody),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
    if (!mounted) return;
    setState(() {
      _message = null;
      _error = null;
    });
  }

  static String? _fingerprintOfVault(Map<String, dynamic> vault) {
    final kid = IdentityVault.kidOf(vault);
    if (kid == null) return null;
    try {
      return ReviewIdentity.fingerprintOfPem(kid);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  void _appendMessage(String line) {
    final current = _message;
    _message = current == null || current.isEmpty ? line : '$current\n$line';
  }

  /// Vor dem Import warnen: was ersetzt wird, dass der Stand vorher gesichert
  /// werden kann und ob der Signaturschlüssel mitkommt.
  Future<_ImportChoice?> _confirmImport(UserDataImportPreview preview) async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<_ImportChoice>(
      context: context,
      builder: (context) {
        var includeIdentity = preview.hasIdentityInFile;
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final lines = <String>[
              if (preview.saved > 0)
                l10n.dataImportConfirmBody(preview.saved, preview.kept),
              if (preview.overwritten > 0)
                l10n.dataImportOverwriteWarning(preview.overwritten),
              if (preview.settingsChange) l10n.dataImportSettingsChange,
              if (preview.osmSignOut) l10n.dataImportOsmSignOut,
              if (includeIdentity && preview.addsIdentity)
                l10n.dataImportIdentityIncluded,
              if (includeIdentity && preview.replacesIdentity)
                l10n.dataImportIdentityReplaced,
              if (preview.hasIdentityInFile && !includeIdentity)
                l10n.dataImportWithoutIdentity,
              l10n.dataImportExportFirstHint,
            ];
            return AlertDialog(
              constraints: const BoxConstraints(maxWidth: 560),
              title: Text(l10n.dataImportConfirmTitle),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (preview.hasIdentityInFile)
                      CheckboxListTile(
                        contentPadding: EdgeInsets.zero,
                        value: includeIdentity,
                        onChanged: (value) => setDialogState(
                          () => includeIdentity = value ?? false,
                        ),
                        title: Text(l10n.dataImportIncludeIdentity),
                        subtitle: Text(l10n.dataImportIdentityNeedsPassphrase),
                      ),
                    for (var i = 0; i < lines.length; i++) ...[
                      Text(lines[i]),
                      if (i < lines.length - 1) const SizedBox(height: 12),
                    ],
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(l10n.cancel),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(
                    context,
                    _ImportChoice(
                      includeIdentity: includeIdentity,
                      exportFirst: true,
                    ),
                  ),
                  child: Text(l10n.dataImportExportFirst),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(
                    context,
                    _ImportChoice(includeIdentity: includeIdentity),
                  ),
                  child: Text(l10n.dataImportConfirm),
                ),
              ],
            );
          },
        );
      },
    );
    if (choice == null) return null;
    if (choice.exportFirst) {
      // Erst sichern; der Import startet danach neu, damit niemand versehentlich
      // einen halben Ablauf bekommt.
      await _exportData();
      return null;
    }
    return choice;
  }

  /// Warnen, das Sichern des vorhandenen Schlüssels anbieten und ausdrückliche
  /// Zustimmung zum Ersetzen verlangen.
  Future<bool> _confirmReplace() async {
    final l10n = AppLocalizations.of(context);
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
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
    return SafeArea(
      child: SmoothSize(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          child: _page == null
              ? _buildMenu(theme, l10n)
              : _buildDetail(theme, l10n, _page!),
        ),
      ),
    );
  }

  void _open(_SettingsPage page) {
    setState(() {
      _page = page;
      _message = null;
      _error = null;
    });
  }

  void _back() {
    setState(() {
      _page = _parentOf(_page);
      _message = null;
      _error = null;
    });
  }

  /// Wohin „Zurück" führt: aus einer Unterseite in ihre Gruppe, aus der Gruppe
  /// in die Übersicht.
  static _SettingsPage? _parentOf(_SettingsPage? page) => switch (page) {
        _SettingsPage.language ||
        _SettingsPage.data ||
        _SettingsPage.services ||
        _SettingsPage.legal =>
          _SettingsPage.app,
        _SettingsPage.sync => _SettingsPage.data,
        _SettingsPage.reports || _SettingsPage.osm => _SettingsPage.openStreetMap,
        _ => null,
      };

  Widget _buildMenu(ThemeData theme, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.settingsTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        _sectionTile(
          icon: Icons.tune,
          title: l10n.settingsAppTitle,
          subtitle: l10n.settingsAppHint,
          page: _SettingsPage.app,
        ),
        _sectionTile(
          icon: Icons.key_outlined,
          title: l10n.settingsMangroveTitle,
          subtitle: l10n.settingsMangroveHint,
          page: _SettingsPage.mangrove,
        ),
        _sectionTile(
          icon: Icons.public,
          title: l10n.settingsOsmGroupTitle,
          subtitle: l10n.settingsOsmGroupHint,
          page: _SettingsPage.openStreetMap,
        ),
        if (widget.onWikiNearbyChanged != null)
          _sectionTile(
            icon: Icons.article_outlined,
            title: l10n.settingsWikipediaTitle,
            subtitle: l10n.settingsWikipediaHint,
            page: _SettingsPage.wikipedia,
          ),
      ],
    );
  }

  Widget _sectionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required _SettingsPage page,
  }) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => _open(page),
      );

  Widget _buildAppMenu(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.onLocaleChanged != null)
          _sectionTile(
            icon: Icons.translate,
            title: l10n.languageSection,
            subtitle: _languageLabel(l10n, _locale),
            page: _SettingsPage.language,
          ),
        if (widget.state != null && widget.files.supported)
          _sectionTile(
            icon: Icons.save_alt_outlined,
            title: l10n.settingsDataTitle,
            subtitle: l10n.settingsDataHint,
            page: _SettingsPage.data,
          ),
        if (widget.state != null)
          _sectionTile(
            icon: Icons.dns_outlined,
            title: l10n.settingsServicesTitle,
            subtitle: l10n.settingsServicesHint,
            page: _SettingsPage.services,
          ),
        _sectionTile(
          icon: Icons.gavel_outlined,
          title: l10n.settingsLegalTitle,
          subtitle: l10n.settingsLegalHint,
          page: _SettingsPage.legal,
        ),
      ],
    );
  }

  Widget _buildOsmMenu(AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.state?.reports != null)
          _sectionTile(
            icon: Icons.flag_outlined,
            title: l10n.settingsReportsTitle,
            subtitle: l10n.settingsReportsHint,
            page: _SettingsPage.reports,
          ),
        if (widget.state?.osm != null)
          _sectionTile(
            icon: Icons.person_outline,
            title: l10n.settingsOsmTitle,
            subtitle: l10n.settingsOsmHint,
            page: _SettingsPage.osm,
          ),
      ],
    );
  }

  Widget _buildDetail(
    ThemeData theme,
    AppLocalizations l10n,
    _SettingsPage page,
  ) {
    final title = switch (page) {
      _SettingsPage.app => l10n.settingsAppTitle,
      _SettingsPage.openStreetMap => l10n.settingsOsmGroupTitle,
      _SettingsPage.mangrove => l10n.settingsMangroveTitle,
      _SettingsPage.data => l10n.settingsDataTitle,
      _SettingsPage.sync => l10n.settingsSyncTitle,
      _SettingsPage.reports => l10n.settingsReportsTitle,
      _SettingsPage.osm => l10n.settingsOsmTitle,
      _SettingsPage.services => l10n.settingsServicesTitle,
      _SettingsPage.wikipedia => l10n.settingsWikipediaTitle,
      _SettingsPage.language => l10n.languageSection,
      _SettingsPage.legal => l10n.settingsLegalTitle,
    };
    final content = switch (page) {
      _SettingsPage.app => _buildAppMenu(l10n),
      _SettingsPage.openStreetMap => _buildOsmMenu(l10n),
      _SettingsPage.mangrove => _buildMangrove(theme, l10n),
      _SettingsPage.data => _buildData(theme, l10n),
      _SettingsPage.sync => SyncPage(
          sync: widget.sync!,
          identity: widget.identity,
          files: widget.files,
        ),
      _SettingsPage.reports => ReportsPage(state: widget.state!),
      _SettingsPage.osm => _buildOsm(theme, l10n),
      _SettingsPage.services => ServicesPage(
          services: widget.state!.services,
          profile: widget.state!.profile,
          defaultProfile: widget.state!.defaultProfile,
          osmSignedIn: widget.state!.osmSignedIn,
          probe: widget.state!.probe,
          onApply: (source, candidate, {required signOutConfirmed}) =>
              widget.state!.applyService(
            source,
            candidate,
            signOutConfirmed: signOutConfirmed,
          ),
          onReset: (source, {required signOutConfirmed}) =>
              widget.state!.resetService(
            source,
            signOutConfirmed: signOutConfirmed,
          ),
        ),
      _SettingsPage.wikipedia => _buildWikipedia(theme, l10n),
      _SettingsPage.language => _buildLanguage(theme, l10n),
      _SettingsPage.legal => _buildLegal(l10n),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              onPressed: _back,
              icon: const Icon(Icons.arrow_back),
              tooltip: l10n.settingsBack,
            ),
            Expanded(child: Text(title, style: theme.textTheme.titleLarge)),
          ],
        ),
        const SizedBox(height: 8),
        if (_error != null) ...[
          Text(
            _error!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
          const SizedBox(height: 12),
        ] else if (_message != null) ...[
          Text(
            _message!,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 12),
        ],
        content,
      ],
    );
  }

  Widget _buildMangrove(ThemeData theme, AppLocalizations l10n) {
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

    final state = widget.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (state != null) ...[
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(l10n.mapReviewPoints),
            subtitle: Text(l10n.mapReviewPointsExplain),
            value: _reviewPoints,
            onChanged: (value) {
              setState(() => _reviewPoints = value);
              state.setShowReviewPoints(value);
            },
          ),
          const Divider(height: 24),
        ],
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
        const SizedBox(height: 28),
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
        const SizedBox(height: 16),
        _buildActions(l10n, buttons),
      ],
    );
  }

  Widget _buildData(ThemeData theme, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.dataSection, style: theme.textTheme.titleSmall),
        const SizedBox(height: 4),
        Text(l10n.dataExplain, style: theme.textTheme.bodySmall),
        const SizedBox(height: 8),
        _buildActions(l10n, [
          OutlinedButton.icon(
            onPressed: _picking ? null : _exportData,
            icon: const Icon(Icons.save_alt_outlined, size: 18),
            label: Text(l10n.dataExport),
          ),
          OutlinedButton.icon(
            onPressed: _picking ? null : _importData,
            icon: const Icon(Icons.restore_outlined, size: 18),
            label: Text(l10n.dataImport),
          ),
        ]),
        if (widget.sync != null) ...[
          const Divider(height: 24),
          _sectionTile(
            icon: Icons.sync,
            title: l10n.settingsSyncTitle,
            subtitle: l10n.settingsSyncHint,
            page: _SettingsPage.sync,
          ),
        ],
      ],
    );
  }

  Widget _buildOsm(ThemeData theme, AppLocalizations l10n) {
    final osm = widget.state?.osm;
    if (osm == null) return const SizedBox.shrink();
    final configured = osm.isConfigured;
    final signedIn = osm.isSignedIn;
    final name = osm.username ?? widget.state?.osmUsername;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.settingsOsmHint, style: theme.textTheme.bodySmall),
        const SizedBox(height: 12),
        if (!configured)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(l10n.settingsOsmUnconfigured,
                style: theme.textTheme.bodySmall),
          )
        else ...[
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(
              signedIn ? Icons.check_circle_outline : Icons.person_outline,
            ),
            title: Text(
              signedIn && name != null
                  ? l10n.settingsOsmConnected(name)
                  : l10n.settingsOsmNotConnected,
            ),
            subtitle: Text(l10n.settingsOsmTokenNote),
          ),
          const SizedBox(height: 8),
          _buildActions(l10n, [
            if (signedIn)
              OutlinedButton.icon(
                onPressed: () async {
                  await osm.signOut();
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.logout, size: 18),
                label: Text(l10n.settingsOsmDisconnect),
              )
            else
              FilledButton.icon(
                onPressed: () async {
                  await osm.signIn();
                  if (mounted) setState(() {});
                },
                icon: const Icon(Icons.login, size: 18),
                label: Text(l10n.settingsOsmConnect),
              ),
          ]),
        ],
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.settingsOsmAsk),
          subtitle: Text(l10n.settingsOsmAskHint),
          value: _osmAsk,
          onChanged: configured
              ? (value) {
                  setState(() => _osmAsk = value);
                  widget.state?.setOsmAskBeforeAnonymous(value);
                }
              : null,
        ),
      ],
    );
  }

  Widget _buildWikipedia(ThemeData theme, AppLocalizations l10n) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
    );
  }

  Widget _buildLanguage(ThemeData theme, AppLocalizations l10n) {
    return Wrap(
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
    );
  }

  Widget _buildLegal(AppLocalizations l10n) {
    return TextButton.icon(
      onPressed: () =>
          showLicensePage(context: context, applicationName: l10n.appTitle),
      icon: const Icon(Icons.article_outlined, size: 18),
      label: Text(l10n.licensesTitle),
    );
  }

  /// Während einer Dateiauswahl läuft ein Fortschrittsring; sonst stehen die
  /// Knöpfe. Key- und Datenbereich nutzen denselben Ablauf.
  Widget _buildActions(AppLocalizations l10n, List<Widget> buttons) {
    if (!_picking) {
      return Wrap(spacing: 8, runSpacing: 8, children: buttons);
    }
    final theme = Theme.of(context);
    return Row(
      children: [
        const SizedBox(
          width: 16,
          height: 16,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(_pickingLabel, style: theme.textTheme.bodySmall)),
        TextButton(
          onPressed: () {
            final cancel = _pickCancel;
            if (cancel != null && !cancel.isCompleted) cancel.complete();
          },
          child: Text(l10n.cancel),
        ),
      ],
    );
  }
}

/// Die Unterseiten der Einstellungen.
enum _SettingsPage {
  app,
  mangrove,
  openStreetMap,
  wikipedia,
  data,
  reports,
  osm,
  services,
  language,
  legal,
  sync,
}

/// Ergebnis des Export-Dialogs: Verschlüsselung und ob die Mangrove-ID
/// mitkommt.
class _ExportChoice {
  const _ExportChoice({required this.encrypted, required this.includeIdentity});

  final bool encrypted;
  final bool includeIdentity;
}

/// Ergebnis des Import-Dialogs. [exportFirst] heißt: nicht importieren, sondern
/// erst den aktuellen Stand sichern.
class _ImportChoice {
  const _ImportChoice({
    required this.includeIdentity,
    this.exportFirst = false,
  });

  final bool includeIdentity;
  final bool exportFirst;
}
