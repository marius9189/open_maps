/// Dateidialoge gibt es nur im Browser; der Web-Bau ist die einzige Plattform
/// im Repo.
const backupFilesSupported = false;

bool saveBackupFile(String name, String text) =>
    throw UnsupportedError('Sicherungsdateien gibt es nur im Browser.');

Future<String?> pickBackupFile({Future<void>? abort}) async =>
    throw UnsupportedError('Sicherungsdateien gibt es nur im Browser.');
