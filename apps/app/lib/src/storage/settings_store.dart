/// Kleinste Ablage für Einstellungen. Die App hält nur die Sprache darin; der
/// WebDAV-Sync nutzt eigene Schlüssel.
abstract interface class SettingsStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);
}
