/// Dateidialoge gibt es nur im Browser. Die App läuft heute ohnehin nur dort;
/// für Android kommt hier später der Pfad-Freigabedialog dazu.
const backupFilesSupported = false;

bool saveBackupFile(String name, String text) =>
    throw UnsupportedError('Sicherungsdateien gibt es nur im Browser.');

Future<String?> pickBackupFile({Future<void>? abort}) async =>
    throw UnsupportedError('Sicherungsdateien gibt es nur im Browser.');
