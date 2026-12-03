import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:open_maps_core/open_maps_core.dart';

import '../app_state.dart';
import '../storage/settings_store.dart';
import 'sync_config.dart';
import 'webdav_client.dart';

/// WebDAV im Browser ist an CORS gescheitert: Nextcloud (und die meisten
/// anderen Ziele) erlauben den Vorflug für `PUT` und `Authorization` nicht.
/// Deshalb gibt es den Abgleich nur in den nativen Apps; im Browser bleiben
/// Export und Import als Weg. Da `kIsWeb` eine Konstante ist, fällt der
/// ungenutzte Pfad im Web-Bau weg.
const bool syncSupported = !kIsWeb;

/// Was beim Sync schiefging – so, wie es die Oberfläche unterscheiden muss.
enum SyncProblemKind {
  notConfigured,
  passphraseNeeded,
  auth,
  network,
  folderMissing,
  server,
  wrongPassphrase,

  /// Der automatische Lauf hat angehalten, weil eine Entscheidung fehlt.
  conflictPending,
  identityPending,
  other,
}

class SyncException implements Exception {
  SyncException(this.kind, this.message);

  final SyncProblemKind kind;
  final String message;

  @override
  String toString() => message;
}

/// Was der Nutzer im Konfliktdialog entschieden hat.
class SyncAnswers {
  const SyncAnswers({
    this.fields = const {},
    this.identity,
  });

  final Map<String, SyncChoice> fields;
  final SyncIdentityChoice? identity;
}

enum SyncIdentityChoice {
  /// Die ID aus dem Sync ersetzt den lokalen Schlüssel.
  useRemote,

  /// Die lokale ID gilt und wird hochgeladen.
  useLocal,

  /// Die ID gar nicht mehr mitsynchronisieren.
  exclude,
}

class SyncIdentityConflict {
  const SyncIdentityConflict({
    required this.localFingerprint,
    required this.remoteFingerprint,
  });

  final String localFingerprint;
  final String remoteFingerprint;
}

typedef SyncResolver = Future<SyncAnswers?> Function(
  List<SyncConflict> conflicts,
  SyncIdentityConflict? identity,
);

/// Was ein Lauf getan hat – für die Zeile „Letzte Synchronisation".
class SyncOutcome {
  const SyncOutcome({
    required this.at,
    required this.placesAdded,
    required this.placesUpdated,
    required this.placesKept,
    required this.listsAdded,
    required this.listsUpdated,
    required this.reportsAdded,
    required this.reportsUpdated,
    required this.fieldsMerged,
    required this.settingsConflicts,
    required this.conflictsCopied,
    required this.identityFromServer,
    required this.identityToServer,
    required this.identityExcluded,
  });

  final DateTime at;
  final int placesAdded;
  final int placesUpdated;
  final int placesKept;
  final int listsAdded;
  final int listsUpdated;
  final int reportsAdded;
  final int reportsUpdated;
  final int fieldsMerged;
  final List<String> settingsConflicts;
  final int conflictsCopied;
  final bool identityFromServer;
  final bool identityToServer;
  final bool identityExcluded;
}

enum SyncCheck { found, empty }

/// Führt den Abgleich aus: holen, mischen, fragen, hochladen, lokal schreiben.
///
/// Der Ablauf schreibt **nichts**, solange ein Konflikt offen ist. Erst nach
/// der Entscheidung (oder wenn es keinen gibt) geht die Datei zum Server und
/// danach in die lokale Ablage. Die Basis wandert erst nach erfolgreichem
/// Schreiben.
class SyncController extends ChangeNotifier {
  SyncController({
    required AppState state,
    required SettingsStore settings,
    WebDavClient? client,
    this.debounce = const Duration(seconds: 2),
  })  : _state = state,
        _settings = settings,
        _client = client ?? WebDavClient(http.Client());

  static const baseKey = 'sync.base';
  static const lastSyncKey = 'sync.last';

  final AppState _state;
  final SettingsStore _settings;
  final WebDavClient _client;
  final Duration debounce;

  SyncConfig config = const SyncConfig();
  SyncBase? _base;
  DateTime? lastSyncAt;
  SyncOutcome? lastOutcome;
  SyncProblemKind? lastProblem;
  String? lastProblemMessage;
  int pendingConflicts = 0;
  bool busy = false;

  String? _passphrase;
  bool _applying = false;
  bool _dirty = false;
  Timer? _debounceTimer;

  bool get hasPassphrase => _passphrase != null;
  bool get canAutoSync =>
      config.autoSync && config.isConfigured && _passphrase != null;

  Future<void> load() async {
    config = await SyncConfigStore(_settings).load();
    final rawBase = await _settings.read(baseKey);
    if (rawBase != null && rawBase.isNotEmpty) {
      try {
        _base = SyncBase.tryFromJson(jsonDecode(rawBase));
      } on FormatException {
        _base = null;
      }
    }
    final rawLast = await _settings.read(lastSyncKey);
    lastSyncAt = rawLast == null ? null : DateTime.tryParse(rawLast)?.toUtc();
    notifyListeners();
  }

  Future<void> saveConfig(SyncConfig next) async {
    config = next;
    await SyncConfigStore(_settings).save(next);
    notifyListeners();
  }

  /// Zugangsdaten vergessen, Sync-Passphrase aus dem Speicher werfen.
  Future<void> clearConfig() async {
    await SyncConfigStore(_settings).clear();
    config = const SyncConfig();
    _passphrase = null;
    pendingConflicts = 0;
    lastProblem = null;
    lastProblemMessage = null;
    // Ohne Zugangsdaten ist auch der gemeinsame Stand wertlos: ein anderes
    // Ziel hätte eine andere Basis.
    _base = null;
    await _settings.write(baseKey, '');
    await _settings.write(lastSyncKey, '');
    lastSyncAt = null;
    lastOutcome = null;
    notifyListeners();
  }

  /// Die Passphrase bleibt nur im Arbeitsspeicher. Nach einem Neustart ist sie
  /// weg; der automatische Sync wartet dann, statt ungefragt nach ihr zu
  /// fragen.
  void rememberPassphrase(String? passphrase) {
    _passphrase = (passphrase == null || passphrase.isEmpty) ? null : passphrase;
    notifyListeners();
  }

  Future<SyncCheck> check() async {
    final uri = config.uri;
    if (uri == null || !config.isConfigured) {
      throw SyncException(
        SyncProblemKind.notConfigured,
        'Bitte Adresse, Benutzer und App-Passwort eintragen.',
      );
    }
    try {
      final file = await _client.read(
        uri,
        username: config.username.trim(),
        password: config.password,
      );
      return file == null ? SyncCheck.empty : SyncCheck.found;
    } on WebDavException catch (error) {
      throw _translate(error);
    }
  }

  /// Startet den Abgleich. [automatic] bricht bei einem Konflikt ab, ohne zu
  /// schreiben; der Knopf in den Einstellungen fragt stattdessen.
  Future<SyncOutcome?> run({
    bool automatic = false,
    SyncResolver? resolve,
    String conflictCopySuffix = ' (Konflikt)',
  }) async {
    if (busy) return null;
    final uri = config.uri;
    if (uri == null || !config.isConfigured) {
      throw SyncException(
        SyncProblemKind.notConfigured,
        'Bitte Adresse, Benutzer und App-Passwort eintragen.',
      );
    }
    final passphrase = _passphrase;
    if (passphrase == null) {
      throw SyncException(
        SyncProblemKind.passphraseNeeded,
        'Für den Sync wird die Sync-Passphrase gebraucht.',
      );
    }
    if (_base == null) {
      final raw = await _settings.read(baseKey);
      if (raw != null && raw.isNotEmpty) {
        try {
          _base = SyncBase.tryFromJson(jsonDecode(raw));
        } on FormatException {
          _base = null;
        }
      }
    }

    busy = true;
    notifyListeners();
    try {
      return await _run(
        uri: uri,
        passphrase: passphrase,
        automatic: automatic,
        resolve: resolve,
        conflictCopySuffix: conflictCopySuffix,
      );
    } on WebDavException catch (error) {
      throw _translate(error);
    } on UserDataException catch (error) {
      throw SyncException(SyncProblemKind.wrongPassphrase, error.message);
    } finally {
      busy = false;
      notifyListeners();
      if (_dirty) {
        _dirty = false;
        if (canAutoSync) _schedule();
      }
    }
  }

  Future<SyncOutcome?> _run({
    required Uri uri,
    required String passphrase,
    required bool automatic,
    required SyncResolver? resolve,
    required String conflictCopySuffix,
  }) async {
    for (var attempt = 0; attempt < 2; attempt++) {
      final pulled = await _client.read(
        uri,
        username: config.username.trim(),
        password: config.password,
      );
      UserDataDocument? remote;
      if (pulled != null) {
        remote = UserDataFile.decode(pulled.text, passphrase: passphrase);
      }

      final local = await _state.collectUserData(includeIdentity: true);
      var merge = SyncMerge.run(
        local: local,
        remote: remote,
        base: _base,
        conflictCopySuffix: conflictCopySuffix,
      );
      var identity = _identityPlan(
        local: local.identity,
        remote: remote?.identity,
        include: config.includeIdentity,
      );

      if (merge.conflicts.isNotEmpty || identity.conflict != null) {
        if (automatic) {
          pendingConflicts = merge.conflicts.length +
              (identity.conflict == null ? 0 : 1);
          lastProblem = identity.conflict == null
              ? SyncProblemKind.conflictPending
              : SyncProblemKind.identityPending;
          lastProblemMessage = 'Der Sync wurde angehalten, damit nichts '
              'überschrieben wird. Bitte in den Einstellungen entscheiden.';
          notifyListeners();
          throw SyncException(lastProblem!, lastProblemMessage!);
        }
        if (resolve == null) {
          throw SyncException(
            SyncProblemKind.conflictPending,
            'Für diesen Abgleich fehlt die Konfliktentscheidung.',
          );
        }
        final answers = await resolve(
          List.unmodifiable(merge.conflicts),
          identity.conflict,
        );
        if (answers == null) return null;
        if (merge.conflicts.isNotEmpty) {
          merge = SyncMerge.run(
            local: local,
            remote: remote,
            base: _base,
            choices: answers.fields,
            conflictCopySuffix: conflictCopySuffix,
          );
        }
        if (answers.identity == SyncIdentityChoice.exclude &&
            config.includeIdentity) {
          await saveConfig(config.copyWith(includeIdentity: false));
        }
        identity = _identityPlan(
          local: local.identity,
          remote: remote?.identity,
          include: config.includeIdentity,
          choice: answers.identity ?? SyncIdentityChoice.useLocal,
        );
        if (identity.conflict != null) {
          throw SyncException(
            SyncProblemKind.identityPending,
            'Die Identitätsfrage wurde nicht entschieden.',
          );
        }
      }

      final document = UserDataDocument(
        exportedAt: DateTime.now().toUtc(),
        places: merge.places,
        lists: merge.lists,
        reports: merge.reports,
        settings: merge.settings,
        identity: identity.push,
      );
      final text = UserDataFile.encode(document, passphrase: passphrase);

      if (pulled == null) {
        await _client.ensureFolder(
          uri,
          username: config.username.trim(),
          password: config.password,
        );
      }

      try {
        await _client.write(
          uri,
          text,
          username: config.username.trim(),
          password: config.password,
          etag: pulled?.etag,
          create: pulled == null,
        );
      } on WebDavException catch (error) {
        if (error.kind == WebDavErrorKind.precondition && attempt == 0) {
          // Ein anderes Gerät war schneller: mit derselben Basis neu holen und
          // neu mischen. Die Basis ist noch nicht fortgeschrieben.
          continue;
        }
        rethrow;
      }

      await _apply(merge, document, importIdentity: identity.importRemote);
      final base = SyncBase.of(document);
      _base = base;
      await _settings.write(baseKey, jsonEncode(base.toJson()));
      lastSyncAt = DateTime.now().toUtc();
      await _settings.write(lastSyncKey, lastSyncAt!.toIso8601String());
      pendingConflicts = 0;
      lastProblem = null;
      lastProblemMessage = null;

      final outcome = SyncOutcome(
        at: lastSyncAt!,
        placesAdded: merge.placesAdded,
        placesUpdated: merge.placesUpdated,
        placesKept: merge.placesKept,
        listsAdded: merge.listsAdded,
        listsUpdated: merge.listsUpdated,
        reportsAdded: merge.reportsAdded,
        reportsUpdated: merge.reportsUpdated,
        fieldsMerged: merge.fieldsMerged,
        settingsConflicts: merge.settingsConflicts,
        conflictsCopied: merge.copies,
        identityFromServer: identity.fromServer,
        identityToServer: identity.toServer,
        identityExcluded: !config.includeIdentity,
      );
      lastOutcome = outcome;
      notifyListeners();
      return outcome;
    }
    throw SyncException(
      SyncProblemKind.server,
      'Die Sync-Datei wurde zweimal hintereinander von einem anderen Gerät '
      'geändert. Bitte den Abgleich erneut starten.',
    );
  }

  /// Synchronisiert im Hintergrund, wenn der Schalter an ist. Fehlschläge
  /// landen in der Statuszeile, nicht in einem Dialog – niemand soll beim
  /// Tippen unterbrochen werden.
  void onAppChanged() {
    if (!canAutoSync || _applying) return;
    if (busy) {
      _dirty = true;
      return;
    }
    _schedule();
  }

  void _schedule() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () {
      if (!canAutoSync) return;
      if (busy) {
        _dirty = true;
        return;
      }
      unawaited(_autoRun());
    });
  }

  Future<void> _autoRun() async {
    try {
      await run(automatic: true);
    } on SyncException catch (error) {
      lastProblem = error.kind;
      lastProblemMessage = error.message;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  Future<void> _apply(
    SyncMergeResult merge,
    UserDataDocument document, {
    required bool importIdentity,
  }) async {
    _applying = true;
    try {
      // Erst genau den Stand schreiben, der gerade hochgeladen wurde. Der
      // anschließende Import darf dafür nicht den LWW-Weg nehmen: gemischte
      // Fassungen tragen bewusst den Zeitstempel der neueren Seite.
      for (final place in merge.places) {
        await _state.store.save(place);
      }
      for (final list in merge.lists) {
        await _state.store.saveList(list);
      }
      await _state.reports?.saveAll(merge.reports);
      await _state.importUserData(document, importIdentity: importIdentity);
      // Die Ablage meldet eigene Schreibvorgänge über ihren Stream erst im
      // nächsten Microtask. Der Riegel bleibt deshalb noch einen Takt stehen,
      // sonst startet der eigene Schreibvorgang den nächsten Auto-Sync.
      await Future<void>.delayed(Duration.zero);
    } finally {
      _applying = false;
    }
  }

  _IdentityPlan _identityPlan({
    required Map<String, dynamic>? local,
    required Map<String, dynamic>? remote,
    required bool include,
    SyncIdentityChoice? choice,
  }) {
    if (!include) {
      // Nicht lesen und nicht schreiben: eine ID auf dem Server bleibt, wie sie
      // ist, damit andere Geräte nicht stolpern.
      return _IdentityPlan(push: remote, importRemote: false);
    }
    if (local == null) {
      return _IdentityPlan(
        push: remote,
        importRemote: remote != null,
        fromServer: remote != null,
      );
    }
    if (remote == null) {
      return _IdentityPlan(push: local, importRemote: false, toServer: true);
    }
    final localFp = _fingerprint(local);
    final remoteFp = _fingerprint(remote);
    if (localFp != null && localFp == remoteFp) {
      return _IdentityPlan(push: local, importRemote: false);
    }
    final conflict = SyncIdentityConflict(
      localFingerprint: localFp ?? 'unbekannt',
      remoteFingerprint: remoteFp ?? 'unbekannt',
    );
    return switch (choice) {
      SyncIdentityChoice.useRemote =>
        _IdentityPlan(push: remote, importRemote: true, fromServer: true),
      SyncIdentityChoice.useLocal =>
        _IdentityPlan(push: local, importRemote: false, toServer: true),
      SyncIdentityChoice.exclude =>
        _IdentityPlan(push: remote, importRemote: false),
      null => _IdentityPlan(push: local, importRemote: false, conflict: conflict),
    };
  }

  static String? _fingerprint(Map<String, dynamic> vault) {
    try {
      final kid = IdentityVault.kidOf(vault);
      if (kid == null) return null;
      return ReviewIdentity.fingerprintOfPem(kid);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
  }

  SyncException _translate(WebDavException error) {
    final kind = switch (error.kind) {
      WebDavErrorKind.auth => SyncProblemKind.auth,
      WebDavErrorKind.network => SyncProblemKind.network,
      WebDavErrorKind.folderMissing => SyncProblemKind.folderMissing,
      _ => SyncProblemKind.server,
    };
    return SyncException(kind, error.message);
  }
}

class _IdentityPlan {
  const _IdentityPlan({
    required this.push,
    required this.importRemote,
    this.fromServer = false,
    this.toServer = false,
    this.conflict,
  });

  final Map<String, dynamic>? push;
  final bool importRemote;
  final bool fromServer;
  final bool toServer;
  final SyncIdentityConflict? conflict;
}
