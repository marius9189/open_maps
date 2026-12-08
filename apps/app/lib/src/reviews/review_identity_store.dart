import 'dart:convert';

import 'package:open_maps_core/open_maps_core.dart';

import '../storage/backup_files.dart';
import '../storage/settings_store.dart';
import 'identity_crypto.dart';

/// Wie eine ID entsperrt wird.
enum IdentityPassphrase {
  /// Mit der gemeinsamen Master-Passphrase.
  master,

  /// Mit einer eigenen Passphrase nur für diese ID.
  own,
}

/// Eine ID, wie die Oberfläche sie braucht – ohne den privaten Schlüssel.
class IdentityInfo {
  const IdentityInfo({
    required this.fingerprint,
    required this.kid,
    required this.nickname,
    required this.backedUpAt,
    required this.backupStale,
    required this.passphrase,
    required this.isActive,
  });

  final String fingerprint;
  final String kid;
  final String? nickname;
  final DateTime? backedUpAt;
  final bool backupStale;
  final IdentityPassphrase passphrase;
  final bool isActive;

  bool get needsBackup => backedUpAt == null;

  /// Die ersten acht Zeichen reichen, um IDs auseinanderzuhalten.
  String get shortFingerprint =>
      fingerprint.length <= 8 ? fingerprint : fingerprint.substring(0, 8);
}

/// Die eigenen Bewertungs-Identitäten: die umhüllten Schlüssel liegen in der
/// Ablage, die entsperrten nur im Arbeitsspeicher.
///
/// Jede ID hat einen eigenen Umschlag. Die Passphrase ist entweder die
/// gemeinsame Master-Passphrase oder eine eigene; in beiden Fällen bleibt die
/// ID für sich allein wiederherstellbar. Ein Neustart der App sperrt alles.
class ReviewIdentityStore {
  ReviewIdentityStore(
    this._settings, {
    this.argonMemoryKiB = IdentityVault.argonMemoryKiB,
    this.argonIterations = IdentityVault.argonIterations,
    this.argonLanes = IdentityVault.argonLanes,
    this.useIsolate = false,
  });

  /// Die Liste der Umschläge samt Haupt-ID.
  static const storageKey = 'mangrove.identities';

  /// Die alte Ablage mit genau einem Umschlag. Wird beim ersten Start
  /// übernommen und danach nicht mehr geschrieben.
  static const legacyStorageKey = 'mangrove.identity';

  /// Rohdaten, die nicht vollständig gelesen werden konnten. Sie bleiben
  /// liegen, damit ein späterer Schreibvorgang sie nicht stillschweigend
  /// ersetzt.
  static const brokenKey = 'mangrove.identities.broken';

  /// Öffentliche Metadaten am Umschlag: ob diese ID die Master-Passphrase
  /// oder eine eigene verwendet. Sie reist in Export und Sync mit.
  static const passphraseKindKey = 'passphraseKind';

  /// Der alte globale Nickname. Wandert bei der Übernahme an die erste ID.
  static const nicknameKey = 'mangrove.nickname';

  final SettingsStore _settings;

  /// Argon2id-Parameter für neue Umschläge. Nur Tests drehen sie herunter.
  final int argonMemoryKiB;
  final int argonIterations;
  final int argonLanes;

  /// KDF im Isolate rechnen. Auf dem Gerät spart das den blockierten
  /// UI-Thread; im Browser gibt es keine echten Isolates und der Wert bleibt
  /// wirkungslos. Tests lassen ihn aus.
  final bool useIsolate;

  final List<_StoredIdentity> _identities = [];
  String? _active;
  bool _activePinned = false;
  String? _masterPassphrase;
  final Map<String, String> _ownPassphrases = {};
  String? _pendingNickname;
  bool _loadFailed = false;
  bool _recovering = false;

  bool get hasIdentity => _identities.isNotEmpty;
  bool get isUnlocked => _activeIdentity?.unlocked != null;

  /// Die gespeicherte Ablage war nicht lesbar. Solange das gilt, darf kein
  /// neuer Schlüssel angelegt werden: er überschriebe die einzige Kopie.
  bool get hasUnreadableVault => _loadFailed;

  /// Öffentlicher Schlüssel der Haupt-ID.
  String? get kid => _activeIdentity?.kid;

  /// Kennung der Haupt-ID, ebenfalls ohne Passphrase lesbar.
  String? get fingerprint => _active;

  /// Kennung der Haupt-ID. Neuer Name für dieselbe Sache.
  String? get activeFingerprint => _active;

  /// Kennungen aller IDs.
  Set<String> get fingerprints =>
      {for (final identity in _identities) identity.fingerprint};

  /// Die zuerst angelegte ID. Einträge aus der Zeit vor den mehreren IDs
  /// gehören zu ihr.
  String? get oldestFingerprint =>
      _identities.isEmpty ? null : _identities.first.fingerprint;

  /// Der öffentliche Name an der Bewertung der Haupt-ID. `null` heißt: kein
  /// Name, dann erscheint die Bewertung anonym. Solange noch keine ID da ist,
  /// bleibt ein eingegebener Name als Vormerkung liegen.
  String? get nickname =>
      _activeIdentity?.nickname ??
      (_identities.isEmpty ? _pendingNickname : null);

  String? nicknameFor(String? fingerprint) {
    if (fingerprint == null && _identities.isEmpty) return _pendingNickname;
    final identity = _find(fingerprint ?? _active);
    return identity?.nickname;
  }

  /// Ob die Master-Passphrase in dieser Sitzung schon bekannt ist.
  bool get hasMasterPassphrase => _masterPassphrase != null;

  bool isUnlockedFor(String? fingerprint) =>
      _find(fingerprint ?? _active)?.unlocked != null;

  List<IdentityInfo> get identities {
    final sorted = [..._identities]..sort((a, b) {
        final ac = a.createdAt ?? _epoch;
        final bc = b.createdAt ?? _epoch;
        final byDate = bc.compareTo(ac);
        return byDate != 0 ? byDate : a.fingerprint.compareTo(b.fingerprint);
      });
    return [
      for (final identity in sorted)
        IdentityInfo(
          fingerprint: identity.fingerprint,
          kid: identity.kid,
          nickname: identity.nickname,
          backedUpAt: identity.backedUpAt,
          backupStale: identity.backupStale,
          passphrase: identity.passphrase,
          isActive: identity.fingerprint == _active,
        ),
    ];
  }

  _StoredIdentity? get _activeIdentity => _find(_active);

  _StoredIdentity? _find(String? fingerprint) {
    if (fingerprint == null) return null;
    for (final identity in _identities) {
      if (identity.fingerprint == fingerprint) return identity;
    }
    return null;
  }

  Future<void> load() async {
    _identities.clear();
    _active = null;
    _activePinned = false;
    _masterPassphrase = null;
    _ownPassphrases.clear();
    _loadFailed = false;
    _recovering = false;
    final legacyNickname = await _settings.read(nicknameKey);
    _pendingNickname =
        (legacyNickname == null || legacyNickname.isEmpty) ? null : legacyNickname;

    final raw = await _settings.read(storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final json = jsonDecode(raw);
        if (json is Map && json['identities'] is List) {
          final invalid = _readStore(json.cast<String, dynamic>());
          if (invalid) {
            _loadFailed = true;
            // Die Rohdaten bleiben so erhalten, auch wenn ein späterer
            // Schreibvorgang den lesbaren Teil fortschreibt.
            await _settings.write(brokenKey, raw);
          }
          // Der alte globale Name ist in die Umschläge gewandert.
          _pendingNickname = null;
          _ensureActive();
          return;
        }
      } on FormatException {
        // Fällt in den Fehlerzweig unten.
      }
      _loadFailed = true;
      await _settings.write(brokenKey, raw);
      return;
    }

    // Einmalige Übernahme aus der Zeit mit genau einer ID.
    final legacy = await _settings.read(legacyStorageKey);
    if (legacy == null || legacy.isEmpty) return;
    try {
      final json = jsonDecode(legacy);
      if (json is! Map || !IdentityVault.isWellFormed(json)) {
        _loadFailed = true;
        await _settings.write(brokenKey, legacy);
        return;
      }
      final vault = json.cast<String, dynamic>();
      final nickname = await _settings.read(nicknameKey);
      if (nickname != null &&
          nickname.isNotEmpty &&
          IdentityVault.nicknameOf(vault) == null) {
        vault['nickname'] = nickname;
      }
      final identity = _fromVault(vault, IdentityPassphrase.master);
      if (identity == null) {
        _loadFailed = true;
        await _settings.write(brokenKey, legacy);
        return;
      }
      _identities.add(identity);
      _active = identity.fingerprint;
      _ensureActive();
      await _settings.write(nicknameKey, '');
      await _write();
    } on FormatException {
      _loadFailed = true;
      await _settings.write(brokenKey, legacy);
    }
  }

  bool _readStore(Map<String, dynamic> json) {
    var invalid = false;
    final rows = json['identities'];
    if (rows is List) {
      for (final row in rows) {
        if (row is! Map) {
          invalid = true;
          continue;
        }
        final entry = row.cast<String, dynamic>();
        final rawVault = entry['vault'];
        if (rawVault is! Map) {
          invalid = true;
          continue;
        }
        final vault = rawVault.cast<String, dynamic>();
        final kind = entry['passphrase'] == 'own'
            ? IdentityPassphrase.own
            : IdentityPassphrase.master;
        final identity = _fromVault(vault, kind);
        if (identity == null) {
          invalid = true;
          continue;
        }
        if (_find(identity.fingerprint) != null) continue;
        _identities.add(identity);
      }
    } else {
      invalid = true;
    }
    final active = json['active'];
    if (active is String) _active = active;
    _activePinned = json['activePinned'] == true;
    return invalid;
  }

  /// Erst Schlüssel anlegen. Ein zweiter Aufruf würde die bestehende ID und
  /// damit jede damit signierte Bewertung verlieren – deshalb wird er
  /// verweigert.
  Future<void> create(String passphrase) async {
    if (_loadFailed) {
      throw VaultException(
        'Die gespeicherte Schlüsseldatei ist unlesbar. Lege keinen neuen '
        'Schlüssel an, sondern stelle die vorhandene aus einer Sicherung '
        'wieder her – sonst ist sie unwiederbringlich verloren.',
      );
    }
    if (_identities.isNotEmpty) {
      throw VaultException('Es gibt schon einen Schlüssel.');
    }
    final identity = ReviewIdentity.generate();
    final vault = await sealVaultV2(
      identity: identity,
      passphrase: passphrase,
      memoryKiB: argonMemoryKiB,
      iterations: argonIterations,
      lanes: argonLanes,
      useIsolate: useIsolate,
    );
    vault[passphraseKindKey] = IdentityPassphrase.master.name;
    final stored = _fromVault(vault, IdentityPassphrase.master);
    if (stored == null) throw VaultException('Der Schlüssel ist unbrauchbar.');
    stored.unlocked = identity;
    _identities.add(stored);
    _active = stored.fingerprint;
    _activePinned = false;
    _masterPassphrase = passphrase;
    if (_pendingNickname != null) {
      stored.vault['nickname'] = _pendingNickname;
      _pendingNickname = null;
      await _settings.write(nicknameKey, '');
    }
    await _write();
  }

  /// Eine weitere ID. Ohne eigene Passphrase wird die bekannte
  /// Master-Passphrase verwendet; sie muss dafür in dieser Sitzung schon
  /// entsperrt sein.
  Future<String> createAdditional({
    bool ownPassphrase = false,
    String? passphrase,
  }) async {
    if (_loadFailed) {
      throw VaultException(
        'Die gespeicherte Schlüsseldatei ist unlesbar. Lege keinen neuen '
        'Schlüssel an, sondern stelle die vorhandene aus einer Sicherung '
        'wieder her.',
      );
    }
    if (_identities.isEmpty) {
      throw VaultException('Es gibt noch keinen Schlüssel.');
    }
    final kind =
        ownPassphrase ? IdentityPassphrase.own : IdentityPassphrase.master;
    final secret = ownPassphrase ? passphrase : _masterPassphrase;
    if (secret == null || secret.isEmpty) {
      throw VaultException(
        ownPassphrase
            ? 'Für eine eigene Passphrase fehlt die Eingabe.'
            : 'Die Master-Passphrase ist nicht entsperrt.',
      );
    }
    final identity = ReviewIdentity.generate();
    final vault = await sealVaultV2(
      identity: identity,
      passphrase: secret,
      memoryKiB: argonMemoryKiB,
      iterations: argonIterations,
      lanes: argonLanes,
      useIsolate: useIsolate,
    );
    vault[passphraseKindKey] = kind.name;
    final stored = _fromVault(vault, kind);
    if (stored == null) throw VaultException('Der Schlüssel ist unbrauchbar.');
    stored.unlocked = identity;
    _identities.add(stored);
    if (ownPassphrase) {
      _ownPassphrases[stored.fingerprint] = secret;
    } else {
      _masterPassphrase = secret;
    }
    _active = stored.fingerprint;
    _activePinned = false;
    await _write();
    return stored.fingerprint;
  }

  /// Die Haupt-ID entsperren. Die Passphrase bleibt für die Sitzung im
  /// Speicher, damit weitere IDs nicht erneut fragen.
  Future<void> unlock(String passphrase) async {
    final identity = _activeIdentity;
    if (identity == null) throw VaultException('Kein Schlüssel vorhanden.');
    await _open(identity, passphrase);
    _rememberPassphrase(identity, passphrase);
  }

  /// Eine bestimmte ID entsperren, etwa für eine alte Bewertung.
  Future<void> unlockOne(String fingerprint, String passphrase) async {
    final identity = _find(fingerprint);
    if (identity == null) throw VaultException('Unbekannte ID.');
    await _open(identity, passphrase);
    // Eine importierte ID kann eine andere Passphrase haben als die
    // Master-Passphrase. Dann gehört sie ab jetzt zu den eigenen, sonst
    // würde ihr Geheimnis die anderen Master-IDs überschreiben.
    if (identity.passphrase == IdentityPassphrase.master &&
        _masterPassphrase != null &&
        _masterPassphrase != passphrase) {
      identity.passphrase = IdentityPassphrase.own;
      _ownPassphrases[identity.fingerprint] = passphrase;
      await _write();
    } else {
      _rememberPassphrase(identity, passphrase);
    }
  }

  /// Die Master-Passphrase prüfen, ohne eine bestimmte ID zu meinen.
  Future<void> unlockMaster(String passphrase) async {
    _StoredIdentity? master;
    for (final identity in _identities) {
      if (identity.passphrase == IdentityPassphrase.master) {
        master = identity;
        break;
      }
    }
    if (master == null) {
      throw VaultException('Keine ID verwendet die Master-Passphrase.');
    }
    await _open(master, passphrase);
    _masterPassphrase = passphrase;
  }

  /// Entsperrt [fingerprint] mit der gemerkten Passphrase. Fehlt sie, wird
  /// [PassphraseRequired] geworfen; die Oberfläche fragt dann gezielt nach.
  Future<void> ensureUnlocked([String? fingerprint]) async {
    final identity = _find(fingerprint ?? _active);
    if (identity == null) throw VaultException('Unbekannte ID.');
    if (identity.unlocked != null) return;
    final cached = identity.passphrase == IdentityPassphrase.master
        ? _masterPassphrase
        : _ownPassphrases[identity.fingerprint];
    if (cached == null) {
      throw PassphraseRequired(identity.fingerprint, identity.passphrase);
    }
    try {
      await _open(identity, cached);
    } on VaultException catch (error) {
      if (!error.wrongPassphrase) rethrow;
      // Die gemerkte Passphrase passt nicht mehr (etwa nach einem Import mit
      // einer anderen Passphrase). Vergessen und die Oberfläche gezielt
      // fragen lassen, statt sie mit „stimmt nicht“ abblitzen zu lassen.
      if (identity.passphrase == IdentityPassphrase.master) {
        _masterPassphrase = null;
      } else {
        _ownPassphrases.remove(identity.fingerprint);
      }
      throw PassphraseRequired(identity.fingerprint, identity.passphrase);
    }
  }

  Future<void> _open(_StoredIdentity identity, String passphrase) async {
    identity.unlocked = await openVault(
      identity.vault,
      passphrase,
      useIsolate: useIsolate,
    );
  }

  void _rememberPassphrase(_StoredIdentity identity, String passphrase) {
    if (identity.passphrase == IdentityPassphrase.master) {
      _masterPassphrase = passphrase;
    } else {
      _ownPassphrases[identity.fingerprint] = passphrase;
    }
  }

  /// Nur benutzbar, solange entsperrt wurde.
  ReviewIdentity get identity {
    final active = _activeIdentity;
    if (active?.unlocked == null) {
      throw VaultException('Der Schlüssel ist gesperrt.');
    }
    return active!.unlocked!;
  }

  /// Der entsperrte Schlüssel einer bestimmten ID.
  ReviewIdentity identityFor(String? fingerprint) {
    final identity = _find(fingerprint ?? _active);
    if (identity?.unlocked == null) {
      throw VaultException('Der Schlüssel ist gesperrt.');
    }
    return identity!.unlocked!;
  }

  /// Haupt-ID wechseln. Eine manuelle Wahl bleibt bei späteren Importen
  /// bestehen.
  Future<void> setActive(String fingerprint) async {
    if (_find(fingerprint) == null) throw VaultException('Unbekannte ID.');
    _active = fingerprint;
    _activePinned = true;
    await _write();
  }

  /// Nickname der Haupt-ID. Er ist öffentlich und braucht keine Passphrase.
  /// Solange noch keine ID existiert, wird der Name vorgemerkt.
  Future<void> setNickname(String? value) async {
    final next = value?.trim();
    final clean = (next == null || next.isEmpty) ? null : next;
    if (_identities.isEmpty) {
      _pendingNickname = clean;
      await _settings.write(nicknameKey, clean ?? '');
      return;
    }
    await setNicknameFor(_active, clean);
  }

  Future<void> setNicknameFor(String? fingerprint, String? value) async {
    final identity = _find(fingerprint ?? _active);
    if (identity == null) throw VaultException('Unbekannte ID.');
    final next = value?.trim();
    if (next == null || next.isEmpty) {
      identity.vault.remove('nickname');
    } else {
      identity.vault['nickname'] = next;
    }
    await _write();
  }

  /// Eine ID mit eigener Passphrase neu versiegeln. Die bisherige Passphrase
  /// muss dafür stimmen.
  Future<void> setOwnPassphrase(
    String fingerprint,
    String currentPassphrase,
    String nextPassphrase,
  ) async {
    final identity = _find(fingerprint);
    if (identity == null) throw VaultException('Unbekannte ID.');
    final unlocked = identity.unlocked ??
        await openVault(
          identity.vault,
          currentPassphrase,
          useIsolate: useIsolate,
        );
    final sealed = await sealVaultV2(
      identity: unlocked,
      passphrase: nextPassphrase,
      memoryKiB: argonMemoryKiB,
      iterations: argonIterations,
      lanes: argonLanes,
      createdAt: identity.createdAt,
      nickname: identity.nickname,
      useIsolate: useIsolate,
    );
    _keepBackupState(identity, sealed);
    sealed[passphraseKindKey] = IdentityPassphrase.own.name;
    final next = _fromVault(sealed, IdentityPassphrase.own);
    if (next == null) throw VaultException('Der Schlüssel ist unbrauchbar.');
    next.unlocked = unlocked;
    await _replace(identity, next);
    _ownPassphrases[fingerprint] = nextPassphrase;
  }

  /// Eine ID zurück auf die Master-Passphrase holen. Die Master-Passphrase
  /// muss in dieser Sitzung bekannt sein.
  Future<void> useMasterPassphrase(
    String fingerprint,
    String currentPassphrase,
  ) async {
    final master = _masterPassphrase;
    if (master == null || master.isEmpty) {
      throw VaultException('Die Master-Passphrase ist nicht entsperrt.');
    }
    final identity = _find(fingerprint);
    if (identity == null) throw VaultException('Unbekannte ID.');
    final unlocked = identity.unlocked ??
        await openVault(
          identity.vault,
          currentPassphrase,
          useIsolate: useIsolate,
        );
    final sealed = await sealVaultV2(
      identity: unlocked,
      passphrase: master,
      memoryKiB: argonMemoryKiB,
      iterations: argonIterations,
      lanes: argonLanes,
      createdAt: identity.createdAt,
      nickname: identity.nickname,
      useIsolate: useIsolate,
    );
    _keepBackupState(identity, sealed);
    sealed[passphraseKindKey] = IdentityPassphrase.master.name;
    final next = _fromVault(sealed, IdentityPassphrase.master);
    if (next == null) throw VaultException('Der Schlüssel ist unbrauchbar.');
    next.unlocked = unlocked;
    await _replace(identity, next);
    _ownPassphrases.remove(fingerprint);
  }

  /// Die gemeinsame Passphrase aller Master-IDs ändern. Baut alle Umschläge
  /// im Speicher neu und schreibt erst dann – ein Abbruch hinterlässt keinen
  /// halben Stand.
  Future<void> changeMasterPassphrase(
    String currentPassphrase,
    String nextPassphrase,
  ) async {
    final masterIdentities = [
      for (final identity in _identities)
        if (identity.passphrase == IdentityPassphrase.master) identity,
    ];
    if (masterIdentities.isEmpty) {
      throw VaultException('Keine ID verwendet die Master-Passphrase.');
    }
    // Einmal prüfen, bevor irgendetwas gebaut wird – auch wenn die ID schon
    // entsperrt ist, muss die alte Passphrase stimmen.
    final first = masterIdentities.first;
    await openVault(first.vault, currentPassphrase, useIsolate: useIsolate);

    final updated = <_StoredIdentity>[];
    for (final identity in _identities) {
      if (identity.passphrase != IdentityPassphrase.master) {
        updated.add(identity);
        continue;
      }
      final unlocked = identity.unlocked ??
          await openVault(
            identity.vault,
            currentPassphrase,
            useIsolate: useIsolate,
          );
      final sealed = await sealVaultV2(
        identity: unlocked,
        passphrase: nextPassphrase,
        memoryKiB: argonMemoryKiB,
        iterations: argonIterations,
        lanes: argonLanes,
        createdAt: identity.createdAt,
        nickname: identity.nickname,
        useIsolate: useIsolate,
      );
      _keepBackupState(identity, sealed);
      sealed[passphraseKindKey] = IdentityPassphrase.master.name;
      final next = _fromVault(sealed, IdentityPassphrase.master);
      if (next == null) throw VaultException('Der Schlüssel ist unbrauchbar.');
      next.unlocked = unlocked;
      updated.add(next);
    }

    // Erst schreiben, dann den laufenden Stand ersetzen.
    final data = _storeJson(updated);
    await _settings.write(storageKey, jsonEncode(data));
    _identities
      ..clear()
      ..addAll(updated);
    _masterPassphrase = nextPassphrase;
    _ensureActive();
  }

  /// Sicherungsmarke mitnehmen: Die ID ist dieselbe, die alte Datei bleibt
  /// gültig, öffnet aber nur mit der alten Passphrase.
  void _keepBackupState(
    _StoredIdentity identity,
    Map<String, dynamic> sealed,
  ) {
    final backedUpAt = identity.backedUpAt;
    if (backedUpAt != null) {
      sealed['backedUpAt'] = backedUpAt.toIso8601String();
      sealed['backupStale'] = true;
    }
  }

  Future<void> _replace(_StoredIdentity old, _StoredIdentity next) async {
    final index = _identities.indexOf(old);
    if (index < 0) throw VaultException('Unbekannte ID.');
    final updated = [..._identities]..[index] = next;
    final data = _storeJson(updated);
    await _settings.write(storageKey, jsonEncode(data));
    _identities
      ..clear()
      ..addAll(updated);
  }

  /// Eine ID entfernen. Ihre Bewertungen bleiben bei Mangrove, lassen sich
  /// danach aber nicht mehr ändern oder löschen.
  Future<void> remove(String fingerprint) async {
    final identity = _find(fingerprint);
    if (identity == null) return;
    _identities.remove(identity);
    _ownPassphrases.remove(fingerprint);
    if (_active == fingerprint) {
      _activePinned = false;
      _ensureActive();
    }
    await _write();
  }

  /// Ein Schlüssel ohne Sicherungsdatei. Solange die Marke fehlt, verlangt die
  /// App die Sicherung, bevor sie damit veröffentlicht.
  bool get needsBackup => _activeIdentity?.backedUpAt == null &&
      _activeIdentity != null;

  bool needsBackupFor(String? fingerprint) {
    final identity = _find(fingerprint ?? _active);
    return identity != null && identity.backedUpAt == null;
  }

  /// Der Name der Sicherungsdatei, mit Datum und kurzer Kennung.
  static String backupFileName(String fingerprint) {
    final day = DateTime.now().toUtc().toIso8601String().split('T').first;
    final short =
        fingerprint.length <= 8 ? fingerprint : fingerprint.substring(0, 8);
    return 'mangrove-id-$day-$short.mangrove-id';
  }

  /// Schreibt die Sicherung einer ID als Datei und setzt die Marke dazu. Der
  /// einzige Weg, wie eine Sicherung entsteht – so kann keiner die Marke
  /// vergessen. Die Marke fällt nur, wenn der Browser den Download
  /// angenommen hat.
  Future<void> writeBackup(BackupFiles files) =>
      writeBackupFor(_active, files);

  Future<void> writeBackupFor(String? fingerprint, BackupFiles files) async {
    final identity = _find(fingerprint ?? _active);
    if (identity == null) throw VaultException('Kein Schlüssel vorhanden.');
    final text = const JsonEncoder.withIndent('  ').convert(identity.vault);
    if (!files.save(backupFileName(identity.fingerprint), text)) {
      throw VaultException(
        'Der Browser hat den Download nicht angenommen. Es liegt keine '
        'Sicherung vor.',
      );
    }
    identity.vault['backedUpAt'] = DateTime.now().toUtc().toIso8601String();
    identity.vault.remove('backupStale');
    await _write();
  }

  /// Alle IDs als gesichert markieren, nachdem eine gemeinsame Datei
  /// geschrieben wurde.
  Future<void> markAllBackedUp() async {
    final now = DateTime.now().toUtc().toIso8601String();
    for (final identity in _identities) {
      identity.vault['backedUpAt'] = now;
      identity.vault.remove('backupStale');
    }
    await _write();
  }

  /// Den entsperrten Schlüssel wieder vergessen. Auch die gemerkten
  /// Passphrasen fallen.
  void lock() {
    for (final identity in _identities) {
      identity.unlocked = null;
    }
    _masterPassphrase = null;
    _ownPassphrases.clear();
  }

  /// Die Sicherung der Haupt-ID als Text.
  String? exportBackup() {
    final identity = _activeIdentity;
    return identity == null
        ? null
        : const JsonEncoder.withIndent('  ').convert(identity.vault);
  }

  /// Alle umhüllten Schlüssel für den Datenexport.
  List<Map<String, dynamic>> exportVaults() => [
        for (final identity in _identities)
          Map<String, dynamic>.from(identity.vault),
      ];

  /// Übernimmt Umschläge aus einem Import. Vorhandene IDs bleiben
  /// unangetastet; nur neue kommen hinzu. Gibt die Zahl der neuen IDs zurück.
  Future<int> installVaults(
    Iterable<Map<String, dynamic>> vaults, {
    ReviewIdentity? unlocked,
    IdentityPassphrase kind = IdentityPassphrase.master,
  }) async {
    var added = 0;
    var changed = false;
    final now = DateTime.now().toUtc().toIso8601String();
    for (final raw in vaults) {
      if (!IdentityVault.isWellFormed(raw)) continue;
      final vault = Map<String, dynamic>.from(raw);
      final kindFromVault = switch (vault[passphraseKindKey]) {
        'own' => IdentityPassphrase.own,
        'master' => IdentityPassphrase.master,
        _ => kind,
      };
      vault[passphraseKindKey] = kindFromVault.name;
      final identity = _fromVault(vault, kindFromVault);
      if (identity == null) continue;
      final existing = _find(identity.fingerprint);
      if (existing != null) {
        if (unlocked != null && unlocked.fingerprint == identity.fingerprint) {
          existing.unlocked = unlocked;
        }
        // Eine eingelesene Datei ist eine Sicherung, auch wenn die ID schon
        // da war.
        existing.vault['backedUpAt'] = now;
        existing.vault.remove('backupStale');
        existing.passphrase = kindFromVault;
        existing.vault[passphraseKindKey] = kindFromVault.name;
        changed = true;
        continue;
      }
      if (_identities.length >= UserDataDocument.maxIdentities) {
        break;
      }
      // Wer eine Datei einliest, hat eine Sicherung.
      vault['backedUpAt'] = now;
      vault.remove('backupStale');
      final stored = _fromVault(vault, kindFromVault);
      if (stored == null) continue;
      if (unlocked != null && unlocked.fingerprint == stored.fingerprint) {
        stored.unlocked = unlocked;
      }
      _identities.add(stored);
      added++;
    }
    if (added > 0 || changed) {
      _loadFailed = false;
      _ensureActive();
      if (_pendingNickname != null) {
        final active = _activeIdentity;
        if (active != null && active.nickname == null) {
          active.vault['nickname'] = _pendingNickname;
          _pendingNickname = null;
          await _settings.write(nicknameKey, '');
        }
      }
      _recovering = true;
      try {
        await _write();
      } catch (_) {
        _loadFailed = true;
        rethrow;
      } finally {
        _recovering = false;
      }
    }
    return added;
  }

  /// Stellt eine einzelne `.mangrove-id`-Sicherung wieder her. Die ID wird
  /// **ergänzt**, nicht ersetzt.
  Future<void> importBackup(
    String text,
    String passphrase,
  ) async {
    final json = jsonDecode(text);
    if (!IdentityVault.isVault(json)) {
      throw VaultException('Das ist keine Mangrove-Sicherung.');
    }
    final foreign = (json as Map).cast<String, dynamic>();
    final identity = await openVault(
      foreign,
      passphrase,
      useIsolate: useIsolate,
    );
    // Fremde Umschläge (auch alte `v: 1`) werden mit unserem Verfahren neu
    // versiegelt. Die Kennung und das Entstehungsdatum bleiben.
    final Map<String, dynamic> vault;
    try {
      vault = await sealVaultV2(
        identity: identity,
        passphrase: passphrase,
        memoryKiB: argonMemoryKiB,
        iterations: argonIterations,
        lanes: argonLanes,
        createdAt: IdentityVault.createdAtOf(foreign),
        nickname: IdentityVault.nicknameOf(foreign),
        useIsolate: useIsolate,
      );
    } on VaultException {
      throw VaultException(
        'Die Sicherung ist mit einer kürzeren Passphrase geschützt als hier '
        'verlangt (${IdentityVault.minPassphraseLength} Zeichen). Lege sie mit '
        'einer längeren Passphrase neu an.',
      );
    }
    // Eine fremde Datei kann eine andere Passphrase haben. Die Art steht
    // inzwischen im Umschlag; ältere Dateien ohne Feld werden wie bisher
    // gegen die bekannte Master-Passphrase geprüft.
    final foreignKind = foreign[passphraseKindKey];
    final kind = foreignKind == 'own' || foreignKind == 'master'
        ? (foreignKind == 'own'
            ? IdentityPassphrase.own
            : IdentityPassphrase.master)
        : (_masterPassphrase != null && passphrase != _masterPassphrase
            ? IdentityPassphrase.own
            : IdentityPassphrase.master);
    vault[passphraseKindKey] = kind.name;
    await installVaults([vault], unlocked: identity, kind: kind);
    if (kind == IdentityPassphrase.master) {
      _masterPassphrase = passphrase;
    } else {
      _ownPassphrases[identity.fingerprint] = passphrase;
      final existing = _find(identity.fingerprint);
      if (existing != null &&
          existing.passphrase == IdentityPassphrase.master) {
        existing.passphrase = IdentityPassphrase.own;
        await _write();
      }
    }
  }

  Future<void> _write() async {
    if (_loadFailed && !_recovering) {
      throw VaultException(
        'Die gespeicherte Schlüsseldatei enthält unlesbare Einträge. Sie wird '
        'nicht überschrieben; stelle sie aus einer Sicherung wieder her.',
      );
    }
    final data = _storeJson(_identities);
    await _settings.write(storageKey, jsonEncode(data));
  }

  Map<String, dynamic> _storeJson(List<_StoredIdentity> identities) => {
        'active': _active,
        'activePinned': _activePinned,
        'identities': [
          for (final identity in identities)
            {
              'vault': identity.vault,
              'passphrase': identity.passphrase.name,
            },
        ],
      };

  void _ensureActive() {
    if (_identities.isEmpty) {
      _active = null;
      _activePinned = false;
      return;
    }
    final pinned = _activePinned ? _find(_active) : null;
    if (pinned != null) return;
    _activePinned = false;
    final sorted = [..._identities]..sort((a, b) {
        final ac = a.createdAt ?? _epoch;
        final bc = b.createdAt ?? _epoch;
        final byDate = bc.compareTo(ac);
        return byDate != 0 ? byDate : a.fingerprint.compareTo(b.fingerprint);
      });
    _active = sorted.first.fingerprint;
  }

  static _StoredIdentity? _fromVault(
    Map<String, dynamic> vault,
    IdentityPassphrase passphrase,
  ) {
    if (!IdentityVault.isWellFormed(vault)) return null;
    final kid = IdentityVault.kidOf(vault);
    if (kid == null) return null;
    final String fingerprint;
    try {
      fingerprint = ReviewIdentity.fingerprintOfPem(kid);
    } on FormatException {
      return null;
    } on ArgumentError {
      return null;
    }
    final kind = switch (vault[passphraseKindKey]) {
      'own' => IdentityPassphrase.own,
      'master' => IdentityPassphrase.master,
      _ => passphrase,
    };
    final stored = Map<String, dynamic>.from(vault);
    // Die Art reist im Umschlag mit, damit Export und Sync sie behalten.
    stored.putIfAbsent(passphraseKindKey, () => kind.name);
    return _StoredIdentity(
      vault: stored,
      passphrase: kind,
      fingerprint: fingerprint,
      kid: kid,
    );
  }
}

class _StoredIdentity {
  _StoredIdentity({
    required this.vault,
    required this.passphrase,
    required this.fingerprint,
    required this.kid,
  });

  Map<String, dynamic> vault;
  IdentityPassphrase passphrase;
  final String fingerprint;
  final String kid;
  ReviewIdentity? unlocked;

  String? get nickname => IdentityVault.nicknameOf(vault);
  DateTime? get createdAt => IdentityVault.createdAtOf(vault);
  DateTime? get backedUpAt => IdentityVault.backedUpAtOf(vault);
  bool get backupStale => IdentityVault.backupStaleOf(vault);
}

/// Die ID ist gesperrt und ihre Passphrase ist in dieser Sitzung noch nicht
/// bekannt. Die Oberfläche fragt danach und ruft `unlockOne` auf.
class PassphraseRequired implements Exception {
  PassphraseRequired(this.fingerprint, this.passphrase);

  final String fingerprint;
  final IdentityPassphrase passphrase;

  @override
  String toString() => 'Für diese ID wird die Passphrase gebraucht.';
}

final DateTime _epoch = DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
