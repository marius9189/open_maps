import 'dart:convert';

import 'package:open_maps_core/open_maps_core.dart';

import '../storage/backup_files.dart';
import '../storage/settings_store.dart';

/// Die eigene Bewertungs-Identität: der umhüllte Schlüssel liegt in der
/// Ablage, der entsperrte nur im Arbeitsspeicher. Ein Neustart der App sperrt
/// damit automatisch wieder.
class ReviewIdentityStore {
  ReviewIdentityStore(this._settings, {this.iterations = IdentityVault.defaultIterations});

  /// Auch der Schlüssel der Sicherungsdatei, damit dieselbe Datei hier
  /// wieder hineinpasst.
  static const storageKey = 'mangrove.identity';

  /// Der Nickname gehört zur App, nicht zum Schlüssel: eine Angabe für alle
  /// Bewertungen, egal welcher Schlüssel sie unterschreibt.
  static const nicknameKey = 'mangrove.nickname';

  final SettingsStore _settings;

  /// Runden der Schlüsselableitung. Nur Tests drehen das herunter.
  final int iterations;

  Map<String, dynamic>? _vault;
  ReviewIdentity? _unlocked;
  String? _nickname;
  bool _loadFailed = false;

  bool get hasIdentity => _vault != null;
  bool get isUnlocked => _unlocked != null;

  /// Die gespeicherte Schlüsseldatei war nicht lesbar. Solange das gilt, darf
  /// kein neuer Schlüssel angelegt werden: er überschriebe die einzige Kopie.
  bool get hasUnreadableVault => _loadFailed;

  /// Öffentlicher Schlüssel aus dem Umschlag – ohne Passphrase lesbar.
  String? get kid => _vault == null ? null : IdentityVault.kidOf(_vault!);

  /// Kennung des öffentlichen Schlüssels, ebenfalls ohne Passphrase lesbar.
  /// Damit lässt sich sagen, *welcher* Schlüssel da liegt.
  String? get fingerprint {
    final pem = kid;
    return pem == null ? null : ReviewIdentity.fingerprintOfPem(pem);
  }

  /// Der öffentliche Name an der Bewertung. Gilt für die ganze App; `null`
  /// heißt: kein Name, dann steht dort die Herkunft der App.
  String? get nickname => _nickname;

  Future<void> setNickname(String? value) async {
    final next = value?.trim();
    _nickname = (next == null || next.isEmpty) ? null : next;
    await _settings.write(nicknameKey, _nickname ?? '');
  }

  Future<void> load() async {
    // Ein neu geladener Umschlag kann eine andere Identität sein: der
    // entsperrte Schlüssel im Speicher passt dann nicht mehr dazu.
    _unlocked = null;
    final stored = await _settings.read(nicknameKey);
    _nickname = (stored == null || stored.isEmpty) ? null : stored;

    final raw = await _settings.read(storageKey);
    if (raw == null || raw.isEmpty) {
      _vault = null;
      _loadFailed = false;
      return;
    }
    try {
      final json = jsonDecode(raw);
      if (json is Map && IdentityVault.isVault(json)) {
        _vault = json.cast<String, dynamic>();
        _loadFailed = false;
        return;
      }
    } on FormatException {
      // Fällt in den Fehlerzweig unten.
    }
    _vault = null;
    _loadFailed = true;
  }

  /// Erster Schlüssel. Prüft die Passphrase, bevor irgendetwas geschrieben
  /// wird. Ein zweiter Aufruf würde den bestehenden Schlüssel und damit jede
  /// damit signierte Bewertung unwiederbringlich verlieren – deshalb wird er
  /// verweigert.
  Future<void> create(String passphrase) async {
    if (_loadFailed) {
      throw VaultException(
        'Die gespeicherte Schlüsseldatei ist unlesbar. Lege keinen neuen '
        'Schlüssel an, sondern stelle die vorhandene aus einer Sicherung '
        'wieder her – sonst ist sie unwiederbringlich verloren.',
      );
    }
    if (_vault != null) {
      throw VaultException('Es gibt schon einen Schlüssel.');
    }
    final identity = ReviewIdentity.generate();
    final vault = IdentityVault.seal(
      identity: identity,
      passphrase: passphrase,
      iterations: iterations,
    );
    await _store(vault);
    _unlocked = identity;
  }

  /// Wirft [VaultException] bei falscher Passphrase.
  Future<void> unlock(String passphrase) async {
    final vault = _vault;
    if (vault == null) throw VaultException('Kein Schlüssel vorhanden.');
    _unlocked = IdentityVault.open(vault, passphrase);
  }

  /// Ein Schlüssel ohne Sicherungsdatei. Solange die Marke fehlt, verlangt die
  /// App die Sicherung, bevor sie etwas veröffentlicht.
  bool get needsBackup => _vault != null && _vault!['backedUpAt'] == null;

  /// Merkt, dass eine Sicherungsdatei geschrieben wurde.
  Future<void> markBackedUp() async {
    final vault = _vault;
    if (vault == null) return;
    vault['backedUpAt'] = DateTime.now().toUtc().toIso8601String();
    await _settings.write(storageKey, jsonEncode(vault));
  }

  /// Der Name der Sicherungsdatei, mit Datum.
  static String backupFileName() {
    final day = DateTime.now().toUtc().toIso8601String().split('T').first;
    return 'mangrove-id-$day.mangrove-id';
  }

  /// Schreibt die Sicherung als Datei und setzt die Marke dazu. Der einzige
  /// Weg, wie eine Sicherung entsteht – so kann keiner die Marke vergessen.
  /// Die Marke fällt nur, wenn der Browser den Download angenommen hat.
  Future<void> writeBackup(BackupFiles files) async {
    final text = exportBackup();
    if (text == null) throw VaultException('Kein Schlüssel vorhanden.');
    if (!files.save(backupFileName(), text)) {
      throw VaultException(
        'Der Browser hat den Download nicht angenommen. Es liegt keine '
        'Sicherung vor.',
      );
    }
    await markBackedUp();
  }

  /// Den entsperrten Schlüssel wieder vergessen.
  void lock() => _unlocked = null;

  /// Nur benutzbar, solange entsperrt wurde.
  ReviewIdentity get identity =>
      _unlocked ?? (throw VaultException('Der Schlüssel ist gesperrt.'));

  /// Die Sicherung als Text. Sie ist die Wahrheit über die Identität; die
  /// Ablage im Browser ist nur die Bequemlichkeit.
  String? exportBackup() => _vault == null
      ? null
      : const JsonEncoder.withIndent('  ').convert(_vault);

  /// Der umhüllte Schlüssel für den Datenexport – als Kopie, damit niemand
  /// versehentlich den laufenden Umschlag verändert.
  Map<String, dynamic>? exportVault() =>
      _vault == null ? null : Map<String, dynamic>.from(_vault!);

  /// Übernimmt einen umhüllten Schlüssel aus einem Datenimport. [unlocked] ist
  /// gesetzt, wenn die Passphrase davor schon geprüft wurde; dann entfällt die
  /// zweite Schlüsselableitung. [replaceExisting] muss ausdrücklich bestätigt
  /// sein, wenn schon ein Schlüssel liegt.
  Future<void> installVault(
    Map<String, dynamic> vault, {
    required bool replaceExisting,
    ReviewIdentity? unlocked,
  }) async {
    if (!IdentityVault.isVault(vault)) {
      throw VaultException(
        'Der Signaturschlüssel in der Datei ist unbrauchbar.',
      );
    }
    if (_vault != null && !replaceExisting) {
      throw VaultException(
        'Es liegt schon ein Schlüssel da. Ihn zu ersetzen muss ausdrücklich '
        'bestätigt werden.',
      );
    }
    await _store(Map<String, dynamic>.from(vault));
    _unlocked = unlocked;
    // Wer eine Datei mit Schlüssel einliest, hat eine Sicherung.
    await markBackedUp();
  }

  /// Übernimmt einen bereits geprüften, entsperrten Schlüssel, wenn der
  /// Umschlag in der Ablage derselbe ist. Das spart die zweite
  /// Schlüsselableitung nach einem Import.
  void adoptUnlocked(ReviewIdentity identity) {
    final vault = _vault;
    if (vault == null) throw VaultException('Kein Schlüssel vorhanden.');
    final kid = IdentityVault.kidOf(vault);
    final stored = kid == null ? null : ReviewIdentity.fingerprintOfPem(kid);
    if (stored != identity.fingerprint) {
      throw VaultException('Der entsperrte Schlüssel passt nicht zur Ablage.');
    }
    _unlocked = identity;
  }

  /// Stellt eine Sicherung wieder her und entsperrt sie gleich.
  ///
  /// Der eingelesene Umschlag wird dabei **neu umschlossen**: mit unserem
  /// Verfahren, frischem Salz und unseren Runden. So schleppt die Identität die
  /// Parameter einer Fremddatei nicht mit, und die Kennung des abgelegten
  /// Umschlags ist wieder durch den GCM-Tag gedeckt.
  ///
  /// [replaceExisting] muss ausdrücklich `true` sein, wenn schon ein Schlüssel
  /// liegt: ein Ersatz macht die mit dem alten Schlüssel signierten
  /// Bewertungen unwiederbringlich unänderbar.
  Future<void> importBackup(
    String text,
    String passphrase, {
    required bool replaceExisting,
  }) async {
    final json = jsonDecode(text);
    if (!IdentityVault.isVault(json)) {
      throw VaultException('Das ist keine Mangrove-Sicherung.');
    }
    if (_vault != null && !replaceExisting) {
      throw VaultException(
        'Es liegt schon ein Schlüssel da. Ihn zu ersetzen muss ausdrücklich '
        'bestätigt werden.',
      );
    }
    final foreign = (json as Map).cast<String, dynamic>();
    final identity = IdentityVault.open(foreign, passphrase);

    final Map<String, dynamic> vault;
    try {
      vault = IdentityVault.seal(
        identity: identity,
        passphrase: passphrase,
        iterations: iterations,
        createdAt: IdentityVault.createdAtOf(foreign),
      );
    } on VaultException {
      throw VaultException(
        'Die Sicherung ist mit einer kürzeren Passphrase geschützt als hier '
        'verlangt (${IdentityVault.minPassphraseLength} Zeichen). Lege sie mit '
        'einer längeren Passphrase neu an.',
      );
    }

    await _store(vault);
    _unlocked = identity;
    // Wer eine Sicherung einliest, hat eine.
    await markBackedUp();
  }

  Future<void> _store(Map<String, dynamic> vault) async {
    _vault = vault;
    _loadFailed = false;
    await _settings.write(storageKey, jsonEncode(vault));
  }
}
