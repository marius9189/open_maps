import 'backup_file_stub.dart'
    if (dart.library.js_interop) 'backup_file_web.dart' as platform;

/// Die Sicherungsdatei als Außenwelt. Hinter dieser Naht steht der Browser;
/// Tests setzen eine eigene Umsetzung ein, damit der Ablauf prüfbar bleibt.
abstract interface class BackupFiles {
  /// Ohne Dateidialog gibt es nichts anzubieten.
  bool get supported;

  /// Gibt zurück, ob der Browser den Download angenommen hat. Ob die Datei
  /// danach wirklich auf der Platte liegt, kann diese Schicht nicht wissen –
  /// die Zusage reicht genau bis zum Klick.
  bool save(String name, String text);

  /// Öffnet den Dateidialog. [abort] beendet ihn ohne Auswahl – ohne das
  /// bliebe der `<input>` samt Handler im Dokument hängen, wenn die Oberfläche
  /// ihr eigenes Abbrechen gewinnt.
  Future<String?> pick({Future<void>? abort});
}

/// Der richtige Weg: Download und Dateiauswahl des Browsers.
class BrowserBackupFiles implements BackupFiles {
  const BrowserBackupFiles();

  @override
  bool get supported => platform.backupFilesSupported;

  @override
  bool save(String name, String text) => platform.saveBackupFile(name, text);

  @override
  Future<String?> pick({Future<void>? abort}) =>
      platform.pickBackupFile(abort: abort);
}
