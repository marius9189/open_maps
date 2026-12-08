import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:open_maps_core/open_maps_core.dart';

import '../../l10n/generated/app_localizations.dart';
import '../app_state.dart';
import '../reviews/mangrove_reviews.dart';
import '../reviews/passphrase_dialog.dart';
import '../reviews/identity_backup.dart';
import '../reviews/published_review_store.dart';
import '../reviews/review_identity_store.dart';
import '../reports/reports_page.dart';
import '../storage/backup_files.dart';
import '../storage/user_data_crypto.dart';
import '../sync/sync_controller.dart';
import '../widgets/progress_dialog.dart';
import '../widgets/smooth_size.dart';
import '../widgets/stars.dart';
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
/// wiederherstellen, sperren), der Nickname je ID und die Lizenzhinweise.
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

  /// Eigene Kopie der Anti-Profil-Einstellungen.
  late bool _preventProfiling;
  late final TextEditingController _reviewsPerIdentity;

  /// `null` zeigt die Übersicht; sonst die gewählte Unterseite.
  _SettingsPage? _page;

  ReviewIdentityStore get _identity => widget.identity;

  @override
  void initState() {
    super.initState();
    _locale = widget.locale;
    _wikiNearby = widget.wikiNearby;
    _wikiNameSearch = widget.wikiNameSearch;
    _osmAsk = widget.state?.osmAskBeforeAnonymous ?? true;
    _reviewPoints = widget.state?.showReviewPoints ?? true;
    _preventProfiling = widget.state?.preventProfiling ?? false;
    _reviewsPerIdentity = TextEditingController(
      text: '${widget.state?.reviewsPerIdentity ?? 7}',
    );
    _page = switch (widget.start) {
      SettingsStart.overview => null,
      SettingsStart.mangroveKey => _SettingsPage.mangrove,
      SettingsStart.services => _SettingsPage.services,
    };
  }

  @override
  void dispose() {
    _pickCancel = null;
    _reviewsPerIdentity.dispose();
    super.dispose();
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

  /// Gemeinsamer Weg für den Knopf und den Import: eigene Bewertungen aller
  /// IDs holen und in [PublishedReviewStore] zusammenführen.
  Future<int> _fetchOwnReviews() async {
    final published = widget.published;
    final source = widget.source;
    if (published == null || source == null) {
      throw StateError('Keine Quelle für eigene Bewertungen.');
    }
    var touched = 0;
    for (final info in _identity.identities) {
      final reviews = await source.byKey(info.kid);
      final deletions = await source.deletionsByKey(info.kid);
      touched += await published.syncFrom(
        reviews: reviews,
        deletions: deletions,
        identity: info.fingerprint,
      );
    }
    return touched;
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

  /// Stellt eine Sicherung wieder her: die einzelne `.mangrove-id`-Datei
  /// **oder** die Sammeldatei „Alle IDs sichern" – dieselbe Hülle wie der
  /// Datenexport, aber ohne Orte und mit einer eigenen Datei-Passphrase. Die
  /// einzelnen Umschläge darin bleiben mit ihrer Mangrove-Passphrase
  /// verschlossen, wie beim Datenimport.
  Future<void> _restore() async {
    final l10n = AppLocalizations.of(context);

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

    if (_isDataEnvelope(text)) {
      await _restoreIdentities(text);
    } else {
      await _restoreSingleIdentity(text);
    }
  }

  /// Ob die Datei ein Datenumschlag ist (Datenexport oder „Alle IDs sichern")
  /// und keine einzelne `.mangrove-id`-Sicherung.
  static bool _isDataEnvelope(String text) {
    try {
      final json = jsonDecode(text);
      return json is Map && json['format'] == UserDataFile.format;
    } on FormatException {
      return false;
    }
  }

  /// Die Sammeldatei: alle IDs in einem Umschlag, mit eigener Passphrase.
  Future<void> _restoreIdentities(String text) async {
    final l10n = AppLocalizations.of(context);
    String? passphrase;
    if (UserDataFile.isEncrypted(text)) {
      passphrase = await askPassphrase(
        context,
        title: l10n.keyRestore,
        body: l10n.identitiesRestoreBody,
        create: false,
      );
      if (passphrase == null) return;
    }
    try {
      final document = await runWithProgress(
        context,
        message: l10n.progressRestoringKey,
        action: () => decodeUserData(
          text,
          passphrase: passphrase,
          useIsolate: _identity.useIsolate,
        ),
      );
      if (!mounted) return;
      final added = await _identity.installVaults(document.identities);
      if (!mounted) return;
      setState(() {
        _error = null;
        final parts = <String>[
          if (added > 0) l10n.identitiesRestored(added),
          if (document.rejectedIdentities > 0)
            l10n.dataImportIdentitiesSkipped(document.rejectedIdentities),
        ];
        _message =
            parts.isEmpty ? l10n.dataImportKeyInstalled : parts.join('\n');
      });
      await _finishIdentityImport();
    } on UserDataException catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed(error.message));
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed(error.message));
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
    }
  }

  /// Die einzelne `.mangrove-id`-Sicherung, mit der Passphrase ihrer ID.
  Future<void> _restoreSingleIdentity(String text) async {
    final l10n = AppLocalizations.of(context);
    final passphrase = await askPassphrase(
      context,
      title: l10n.keyRestore,
      body: l10n.keyBodyUnlock,
      create: false,
      label: l10n.passphraseMangrove,
    );
    if (passphrase == null) return;
    try {
      await runWithProgress(
        context,
        message: l10n.progressRestoringKey,
        action: () => _identity.importBackup(text, passphrase),
      );
      if (!mounted) return;
      setState(() {
        _error = null;
        _message = l10n.keyRestored;
      });
      await _finishIdentityImport();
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
        confirmLabel: l10n.dataExport,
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
              action: () => encodeUserData(
                document,
                passphrase: passphrase,
                useIsolate: widget.identity.useIsolate,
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
              action: () => decodeUserData(
                text!,
                passphrase: passphrase,
                useIsolate: widget.identity.useIsolate,
              ),
            )
          : UserDataFile.decode(text);
      final preview = await state.previewUserData(document);
      if (!mounted) return;
      final choice = preview.needsConfirmation
          ? await _confirmImport(preview)
          : const _ImportChoice(includeIdentity: false);
      if (choice == null) return;
      if (!mounted) return;

      // IDs werden nur ergänzt; entschlüsselt wird erst beim ersten
      // Benutzen. Der Import braucht deshalb keine Mangrove-Passphrase.
      final identityInFile =
          choice.includeIdentity && document.identities.isNotEmpty;

      final result = await state.importUserData(
        document,
        importIdentity: choice.includeIdentity,
      );
      if (!mounted) return;
      setState(() {
        // Das Blatt hält eigene Kopien; sonst zeigt es nach dem Import noch
        // Sprache und Schalter von vorher.
        _locale = state.locale;
        _wikiNearby = state.wikiNearby;
        _wikiNameSearch = state.wikiNameSearch;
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
              if (preview.rejectedIdentities > 0)
                l10n.dataImportIdentitiesSkipped(preview.rejectedIdentities),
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
      _SettingsPage.sync => SyncPage(sync: widget.sync!),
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

  void _showProfilingInfo(AppLocalizations l10n) {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: Text(l10n.preventProfilingInfoTitle),
        content: SingleChildScrollView(
          child: Text(l10n.preventProfilingInfoBody),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  Future<void> _saveReviewsPerIdentity() async {
    final l10n = AppLocalizations.of(context);
    final value = int.tryParse(_reviewsPerIdentity.text.trim());
    if (value == null) {
      setState(() {
        _error = l10n.reviewsPerIdentityInvalid;
        _message = null;
      });
      return;
    }
    final clamped = value.clamp(2, 100);
    await widget.state?.setReviewsPerIdentity(clamped);
    if (!mounted) return;
    setState(() {
      _reviewsPerIdentity.text = '$clamped';
      _error = null;
      _message = l10n.reviewsPerIdentitySaved(clamped);
    });
  }

  Future<void> _createAdditional() async {
    final l10n = AppLocalizations.of(context);
    final own = await showDialog<bool>(
      context: context,
      builder: (context) {
        var own = false;
        return StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            constraints: const BoxConstraints(maxWidth: 560),
            title: Text(l10n.identityNew),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.identityNewExplain),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.identityOwnPassphrase),
                    subtitle: Text(l10n.identityOwnPassphraseExplain),
                    value: own,
                    onChanged: (value) =>
                        setDialogState(() => own = value),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, own),
                child: Text(l10n.identityCreate),
              ),
            ],
          ),
        );
      },
    );
    if (own == null || !mounted) return;

    String? passphrase;
    if (own) {
      passphrase = await askPassphrase(
        context,
        title: l10n.identityNew,
        body: l10n.identityNewPassphraseBody(IdentityVault.minPassphraseLength),
        create: true,
      );
      if (passphrase == null) return;
    } else if (!_identity.hasMasterPassphrase) {
      final master = await askPassphrase(
        context,
        title: l10n.publishKeyTitleUnlock,
        body: l10n.keyBodyUnlock,
        create: false,
        label: l10n.passphraseMangrove,
      );
      if (master == null) return;
      try {
        await runWithProgress(
          context,
          message: l10n.progressUnlocking,
          action: () => _identity.unlockMaster(master),
        );
      } on VaultException catch (error) {
        if (!mounted) return;
        setState(() => _error = error.message);
        return;
      }
    }

    try {
      await runWithProgress(
        context,
        message: l10n.progressCreatingKey,
        action: () => _identity.createAdditional(
          ownPassphrase: own,
          passphrase: passphrase,
        ),
      );
      if (!mounted) return;
      setState(() {
        _error = null;
        _message = l10n.identityCreated;
      });
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
    }
  }

  Future<void> _backupIdentity(String fingerprint) async {
    final l10n = AppLocalizations.of(context);
    if (!widget.files.supported) {
      setState(() => _error = l10n.backupImpossibleTitle);
      return;
    }
    try {
      await _identity.writeBackupFor(fingerprint, widget.files);
      if (!mounted) return;
      setState(() {
        _error = null;
        _message = l10n.backupSaved;
      });
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
    }
  }

  /// Alle IDs in einer Datei – dieselbe Hülle wie der Datenexport, aber ohne
  /// Orte und Listen. So kann das Wiederherstellen keine Ortsdaten
  /// überschreiben.
  Future<void> _backupAllIdentities() async {
    final l10n = AppLocalizations.of(context);
    if (!widget.files.supported) {
      setState(() => _error = l10n.backupImpossibleTitle);
      return;
    }
    if (!_identity.hasIdentity) return;
    try {
      final written = await writeIdentitiesBackup(
        context,
        identity: _identity,
        files: widget.files,
        title: l10n.identitiesBackupTitle,
        body: l10n.identitiesBackupBody(IdentityVault.minPassphraseLength),
        confirmLabel: l10n.identitiesBackupAll,
        progressMessage: l10n.progressEncryptingExport,
        rejectedMessage: l10n.dataExportRejected,
      );
      if (!written || !mounted) return;
      setState(() {
        _error = null;
        _message = l10n.backupSaved;
      });
    } on UserDataException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.dataExportFailed('$error'));
    }
  }

  Future<void> _changeMasterPassphrase() async {
    final l10n = AppLocalizations.of(context);
    final current = await askPassphrase(
      context,
      title: l10n.passphraseChangeTitle,
      body: l10n.passphraseChangeCurrentBody,
      create: false,
      label: l10n.passphraseMangrove,
    );
    if (current == null) return;
    if (!mounted) return;
    final next = await askPassphrase(
      context,
      title: l10n.passphraseChangeTitle,
      body: l10n.passphraseChangeNewBody(IdentityVault.minPassphraseLength),
      create: true,
      label: l10n.passphraseNew,
    );
    if (next == null) return;
    try {
      await runWithProgress(
        context,
        message: l10n.progressReencrypting,
        action: () => _identity.changeMasterPassphrase(current, next),
      );
      if (!mounted) return;
      await _afterPassphraseChange();
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
    }
  }

  Future<void> _changeOwnPassphrase(IdentityInfo info) async {
    final l10n = AppLocalizations.of(context);
    final own = info.passphrase == IdentityPassphrase.own;
    final current = await askPassphrase(
      context,
      title: l10n.passphraseChangeTitle,
      body: l10n.passphraseChangeCurrentBody,
      create: false,
      label: own ? l10n.passphraseOwn : l10n.passphraseMangrove,
    );
    if (current == null) return;
    if (!mounted) return;
    final next = await askPassphrase(
      context,
      title: l10n.passphraseChangeTitle,
      body: l10n.passphraseChangeNewBody(IdentityVault.minPassphraseLength),
      create: true,
      label: l10n.passphraseNew,
    );
    if (next == null) return;
    try {
      await runWithProgress(
        context,
        message: l10n.progressReencrypting,
        action: () =>
            _identity.setOwnPassphrase(info.fingerprint, current, next),
      );
      if (!mounted) return;
      await _afterPassphraseChange(fingerprint: info.fingerprint);
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
    }
  }

  Future<void> _useMasterPassphrase(IdentityInfo info) async {
    final l10n = AppLocalizations.of(context);
    final current = await askPassphrase(
      context,
      title: l10n.passphraseChangeTitle,
      body: l10n.passphraseChangeCurrentBody,
      create: false,
      label: l10n.passphraseOwn,
    );
    if (current == null) return;
    if (!_identity.hasMasterPassphrase) {
      final master = await askPassphrase(
        context,
        title: l10n.publishKeyTitleUnlock,
        body: l10n.keyBodyUnlock,
        create: false,
        label: l10n.passphraseMangrove,
      );
      if (master == null) return;
      try {
        await runWithProgress(
          context,
          message: l10n.progressUnlocking,
          action: () => _identity.unlockMaster(master),
        );
      } on VaultException catch (error) {
        if (!mounted) return;
        setState(() => _error = error.message);
        return;
      }
    }
    try {
      await runWithProgress(
        context,
        message: l10n.progressReencrypting,
        action: () => _identity.useMasterPassphrase(info.fingerprint, current),
      );
      if (!mounted) return;
      await _afterPassphraseChange(fingerprint: info.fingerprint);
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = l10n.backupFailed('$error'));
    }
  }

  /// Nach jeder Passphrase-Änderung: sagen, dass alte Sicherungen weiter mit
  /// der alten Passphrase öffnen, und ein neues Backup anbieten.
  Future<void> _afterPassphraseChange({String? fingerprint}) async {
    final l10n = AppLocalizations.of(context);
    // Die Liste soll den neuen Sicherungsstand zeigen, auch wenn der Nutzer
    // das Backup später macht.
    if (mounted) setState(() {});
    final backup = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: Text(l10n.passphraseChangedTitle),
        content: SingleChildScrollView(
          child: Text(l10n.passphraseChangedBody),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.passphraseChangedLater),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.passphraseChangedBackup),
          ),
        ],
      ),
    );
    if (backup != true || !mounted) return;
    if (fingerprint != null) {
      await _backupIdentity(fingerprint);
    } else {
      await _backupAllIdentities();
    }
  }

  Future<void> _identityPassphrase(IdentityInfo info) async {
    final l10n = AppLocalizations.of(context);
    final action = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(l10n.identityPassphrase),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'own'),
            child: Text(
              info.passphrase == IdentityPassphrase.own
                  ? l10n.identityChangeOwn
                  : l10n.identitySetOwn,
            ),
          ),
          if (info.passphrase == IdentityPassphrase.own)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, 'master'),
              child: Text(l10n.identityUseMaster),
            ),
        ],
      ),
    );
    if (action == 'own') {
      await _changeOwnPassphrase(info);
    } else if (action == 'master') {
      await _useMasterPassphrase(info);
    }
  }

  Future<void> _removeIdentity(IdentityInfo info) async {
    final l10n = AppLocalizations.of(context);
    final count = widget.published?.countFor(info.fingerprint) ?? 0;
    final agreed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.identityRemoveTitle),
        content: Text(
          count == 0
              ? l10n.identityRemoveBody
              : l10n.identityRemoveWithReviews(count),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(l10n.identityRemove),
          ),
        ],
      ),
    );
    if (agreed != true || !mounted) return;
    try {
      await _identity.remove(info.fingerprint);
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
      return;
    }
    // Ihre Bewertungen lassen sich hier nicht mehr ändern oder löschen; sie
    // sollen deshalb auch nicht mehr in „Meine Orte" stehen.
    await widget.published?.forget(info.fingerprint);
    if (!mounted) return;
    setState(() {
      _error = null;
      _message = l10n.identityRemoved;
    });
  }

  /// Nickname dieser ID ändern. Er ist öffentlich, geht mit der ID in Export
  /// und Sicherung und braucht keine Passphrase.
  Future<void> _changeNickname(IdentityInfo info) async {
    final l10n = AppLocalizations.of(context);
    final controller = TextEditingController(text: info.nickname ?? '');
    final value = await showDialog<String?>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: Text(l10n.nicknameSection),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.nicknameExplain),
              const SizedBox(height: 12),
              TextField(
                controller: controller,
                autofocus: true,
                maxLength: ReviewIdentity.maxNicknameLength,
                decoration: InputDecoration(
                  labelText: l10n.nicknameLabel,
                  hintText: l10n.nicknameHint,
                  border: const OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(l10n.save),
          ),
        ],
      ),
    );
    if (value == null || !mounted) return;
    try {
      await _identity.setNicknameFor(info.fingerprint, value);
    } on VaultException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
      return;
    }
    if (!mounted) return;
    setState(() {
      _error = null;
      _message = l10n.nicknameSaved;
    });
  }

  /// Die veröffentlichten Bewertungen einer ID als Liste – über das
  /// Drei-Punkte-Menü der ID. Dieselben Einträge wie im Ordner
  /// „Veröffentlichte Bewertungen" in „Meine Orte", nur auf diese ID
  /// eingegrenzt.
  Future<void> _showIdentityReviews(IdentityInfo info) async {
    final l10n = AppLocalizations.of(context);
    final store = widget.published;
    final reviews = store == null
        ? <PublishedReview>[]
        : store.all
            .where((review) =>
                !review.isDeleted && review.identity == info.fingerprint)
            .toList()
          ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    final name = info.nickname ?? l10n.identityUnnamed;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        constraints: const BoxConstraints(maxWidth: 560),
        title: Text(l10n.identityReviewsTitle(name)),
        content: reviews.isEmpty
            ? Text(l10n.identityReviewsEmpty)
            : SizedBox(
                width: double.maxFinite,
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: reviews.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, index) =>
                      _identityReviewTile(context, reviews[index]),
                ),
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(l10n.close),
          ),
        ],
      ),
    );
  }

  Widget _identityReviewTile(BuildContext context, PublishedReview review) {
    final l10n = AppLocalizations.of(context);
    final parsed = GeoUri.tryParse(review.subject)?.query?.trim();
    final name = parsed == null || parsed.isEmpty ? l10n.placeFallback : parsed;
    final date = DateFormat.yMd(Localizations.localeOf(context).toString())
        .format(review.publishedAt.toLocal());
    final opinion = review.opinion?.trim() ?? '';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: const Icon(Icons.cloud_done_outlined, size: 20),
      title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        opinion.isEmpty ? date : '$opinion\n$date',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      isThreeLine: opinion.isNotEmpty,
      trailing: Stars(value: review.rating.toDouble(), size: 12),
    );
  }

  Future<void> _identityAction(IdentityInfo info, String action) async {
    final l10n = AppLocalizations.of(context);
    switch (action) {
      case 'active':
        try {
          await _identity.setActive(info.fingerprint);
        } on VaultException catch (error) {
          if (!mounted) return;
          setState(() => _error = error.message);
          return;
        }
        if (!mounted) return;
        setState(() {
          _error = null;
          _message = l10n.identityActivated(info.nickname ?? info.shortFingerprint);
        });
      case 'backup':
        await _backupIdentity(info.fingerprint);
      case 'reviews':
        await _showIdentityReviews(info);
      case 'nickname':
        await _changeNickname(info);
      case 'passphrase':
        await _identityPassphrase(info);
      case 'remove':
        await _removeIdentity(info);
    }
  }

  Widget _identityTile(ThemeData theme, AppLocalizations l10n, IdentityInfo info) {
    final count = widget.published?.countFor(info.fingerprint) ?? 0;
    final parts = <String>[
      info.shortFingerprint,
      l10n.identityReviewCount(count),
      info.passphrase == IdentityPassphrase.own
          ? l10n.identityOwnPassphraseShort
          : l10n.identityMasterPassphraseShort,
      if (info.needsBackup) l10n.identityNeedsBackup,
      if (info.backupStale) l10n.identityBackupStale,
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(
        info.isActive ? Icons.check_circle_outline : Icons.key_outlined,
        color: info.isActive ? theme.colorScheme.primary : null,
      ),
      title: Text(info.nickname ?? l10n.identityUnnamed),
      subtitle: Text(parts.join(' · ')),
      trailing: PopupMenuButton<String>(
        tooltip: l10n.identityActions,
        onSelected: (value) => _identityAction(info, value),
        itemBuilder: (context) => [
          if (!info.isActive)
            PopupMenuItem(
              value: 'active',
              child: Text(l10n.identityMakeActive),
            ),
          PopupMenuItem(
            value: 'backup',
            child: Text(l10n.keyBackupNow),
          ),
          PopupMenuItem(
            value: 'reviews',
            child: Text(l10n.identityShowReviews),
          ),
          PopupMenuItem(
            value: 'nickname',
            child: Text(l10n.identityNickname),
          ),
          PopupMenuItem(
            value: 'passphrase',
            child: Text(l10n.identityPassphrase),
          ),
          PopupMenuItem(
            value: 'remove',
            child: Text(l10n.identityRemove),
          ),
        ],
      ),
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
        if (state != null)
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
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Row(
            children: [
              Expanded(child: Text(l10n.preventProfiling)),
              IconButton(
                tooltip: l10n.preventProfilingInfoTooltip,
                icon: const Icon(Icons.info_outline, size: 18),
                onPressed: () => _showProfilingInfo(l10n),
              ),
            ],
          ),
          subtitle: Text(l10n.preventProfilingExplain),
          value: _preventProfiling,
          onChanged: (value) {
            setState(() => _preventProfiling = value);
            state?.setPreventProfiling(value);
          },
        ),
        if (_preventProfiling) ...[
          const SizedBox(height: 4),
          Text(l10n.reviewsPerIdentityExplain,
              style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _reviewsPerIdentity,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.reviewsPerIdentity,
                    border: const OutlineInputBorder(),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: _saveReviewsPerIdentity,
                child: Text(l10n.save),
              ),
            ],
          ),
        ],
        const Divider(height: 24),
        Text(l10n.identitiesSection, style: theme.textTheme.titleSmall),
        if (identity.hasUnreadableVault) ...[
          const SizedBox(height: 6),
          Text(
            l10n.keyUnreadable,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.error,
            ),
          ),
        ],
        const SizedBox(height: 4),
        Text(l10n.identitiesExplain, style: theme.textTheme.bodySmall),
        if (!identity.hasIdentity && !identity.hasUnreadableVault) ...[
          const SizedBox(height: 4),
          Text(l10n.keyNone, style: theme.textTheme.bodySmall),
        ],
        const SizedBox(height: 8),
        for (final info in identity.identities)
          _identityTile(theme, l10n, info),
        if (identity.hasIdentity) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _createAdditional,
                icon: const Icon(Icons.add, size: 18),
                label: Text(l10n.identityNew),
              ),
              if (widget.files.supported)
                OutlinedButton.icon(
                  onPressed: _backupAllIdentities,
                  icon: const Icon(Icons.download_outlined, size: 18),
                  label: Text(l10n.identitiesBackupAll),
                ),
              if (identity.identities.any(
                (info) => info.passphrase == IdentityPassphrase.master,
              ))
                OutlinedButton.icon(
                  onPressed: _changeMasterPassphrase,
                  icon: const Icon(Icons.password_outlined, size: 18),
                  label: Text(l10n.passphraseChangeMaster),
                ),
            ],
          ),
        ],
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
